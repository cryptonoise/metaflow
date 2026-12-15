import SwiftUI
import AppKit
import Combine
import UniformTypeIdentifiers

struct UndoEntry {
    let item: MediaItem
    let field: Field
    var before: MetaValues
    var after: MetaValues
    var time: Date
}

/// Одно действие пользователя: одна или несколько правок (например, массовая замена во всех файлах)
struct UndoBatch {
    var entries: [UndoEntry]
}

enum UnsavedChoice { case save, discard, cancel }

/// Файл, у которого превышен лимит заголовка, описания или ключевых слов
struct LimitViolation: Identifiable {
    let id = UUID()
    let name: String
    let details: String
}

/// Сообщение о закрытой папке (с обратным отсчётом)
struct ClosedFolderNotice {
    let name: String
    var seconds: Int
}

struct ClosedFolderSnapshot {
    let ref: FolderRef
    let wasFavorite: Bool
    let index: Int
    let items: [MediaItem]?
    let loadError: String?
}

struct ScrollRequest: Equatable {
    let id: UUID
    let nonce = UUID()
}

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()
    let settings = AppSettings.shared

    @Published var openFolders: [FolderRef] = [] { didSet { refreshVisible() } }
    @Published var selected: FolderRef? { didSet { refreshVisible() } }
    @Published private(set) var itemsByFolder: [String: [MediaItem]] = [:] { didSet { refreshVisible() } }
    @Published private(set) var loading: Set<String> = []
    @Published private(set) var loadErrors: [String: String] = [:]
    @Published private(set) var dirtyCount = 0
    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false
    @Published var status: String?
    @Published var isSaving = false
    @Published var selectedIDs: Set<UUID> = [] {
        didSet {
            // фильтр «Выбранные» зависит от галочек
            if searchScope == .selected && !searchTerms.isEmpty { refreshVisible() }
        }
    }

    /// Строка поиска и область поиска (меню у значка лупы)
    @Published var searchText = "" { didSet { refreshVisible() } }
    @Published var searchScope: SearchScope = .all { didSet { refreshVisible() } }
    /// Файлы, показанные в рабочей области: по режиму «Вид», поиску, отсортированные по имени
    @Published private(set) var visibleItems: [MediaItem] = []

    /// Окно настройки панелей открыто
    @Published var showToolbarEditor = false

    /// Сообщение «папка закрыта | Отменить [10]» в строке состояния
    @Published var closedNotice: ClosedFolderNotice?
    private var closedSnapshot: ClosedFolderSnapshot?
    private var closedTimer: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
    /// Внутренний буфер обмена метаданных (заголовок, описание, ключевые слова)
    @Published var metaClipboard: MetaValues?
    @Published var showFindReplace = false
    @Published var showAppend = false

    /// Режим просмотра: все файлы из всех папок или только файлы активной папки
    @Published var viewAll: Bool = (UserDefaults.standard.object(forKey: "viewAllFiles") as? Bool) ?? true {
        didSet {
            UserDefaults.standard.set(viewAll, forKey: "viewAllFiles")
            selectedIDs.removeAll()
            refreshVisible()
        }
    }
    @Published var scrollRequest: ScrollRequest?

    // Предупреждение о превышении лимитов при сохранении
    @Published var limitAlert: [LimitViolation]?
    private var limitAlertProceed: (() -> Void)?

    // Окно с анимацией для долгих действий (появляется, если действие идёт дольше 2 секунд)
    @Published var busyLabel: String?
    @Published var busyDetail: String?
    private var busyTokens: [UUID: String] = [:]
    private var busyShown: Set<UUID> = []

    // Редактор файла на всё окно
    @Published var editorActive = false
    @Published var editorItems: [MediaItem] = []
    @Published var editorIndex = 0
    /// Значения файлов на момент первого показа в редакторе (для «Отмены»)
    var editorSnapshots: [UUID: MetaValues] = [:]
    var editorTouched: [MediaItem] = []

    /// Перетаскиваемое сейчас ключевое слово (для изменения порядка)
    var draggingKeyword: (item: MediaItem, keyword: String)?
    /// Перетаскиваемая кнопка панели (в редакторе панелей)
    var draggingToolbar: ToolbarDrag?

    init() {
        // Избранное меняется в настройках (в том числе при импорте): пересобираем список файлов
        settings.$favorites
            .sink { [weak self] _ in
                Task { @MainActor in self?.refreshVisible() }
            }
            .store(in: &cancellables)
    }

    private var undoStack: [UndoBatch] = []
    private var redoStack: [UndoBatch] = []
    /// Пока не nil, правки собираются в одно действие отмены
    private var groupEntries: [UndoEntry]?

    var currentItems: [MediaItem] {
        guard let s = selected else { return [] }
        return itemsByFolder[s.path] ?? []
    }

    /// Все загруженные файлы в порядке сайдбара: избранные папки, затем остальные
    var allLoadedItems: [MediaItem] {
        var seen = Set<String>()
        let keys = (settings.favorites + openFolders.map { $0.path }).filter { seen.insert($0).inserted }
        return keys.flatMap { itemsByFolder[$0] ?? [] }
    }

    /// Файлы выбранного режима «Вид» до поиска
    var baseItems: [MediaItem] { viewAll ? allLoadedItems : currentItems }

    var searchTerms: [String] {
        searchText.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    /// Пересобирает список показанных файлов. Вызывается при смене папок, режима, поиска и т.п.
    /// (а не при каждой правке текста, чтобы карточка не исчезала, пока в ней печатают).
    func refreshVisible() {
        var list = baseItems
        switch searchScope {
        case .empty:
            list = list.filter { $0.values.title.isEmpty && $0.values.description.isEmpty && $0.values.keywords.isEmpty }
        case .photo:
            list = list.filter { $0.kind == .photo }
        case .video:
            list = list.filter { $0.kind == .video }
        case .all, .selected:
            break
        }
        let terms = searchTerms
        if searchScope != .empty && !terms.isEmpty {
            if searchScope == .selected { list = list.filter { selectedIDs.contains($0.id) } }
            list = list.filter { item in
                let hay = item.values.title + " " + item.values.description + " " + item.values.keywords.joined(separator: " ")
                return terms.allSatisfy {
                    hay.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil
                }
            }
        }
        // Всегда по имени файла
        list.sort {
            let c = $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent)
            if c != .orderedSame { return c == .orderedAscending }
            return $0.url.path < $1.url.path
        }
        if list.map({ $0.id }) != visibleItems.map({ $0.id }) { visibleItems = list }
    }

    // MARK: - Окно ожидания для долгих действий

    func beginBusy(_ label: String) -> UUID {
        let id = UUID()
        busyTokens[id] = label
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if busyTokens[id] != nil {
                busyShown.insert(id)
                refreshBusy()
            }
        }
        return id
    }

    func endBusy(_ id: UUID) {
        busyTokens[id] = nil
        busyShown.remove(id)
        refreshBusy()
    }

    func setBusyDetail(_ detail: String?) {
        busyDetail = detail
    }

    private func refreshBusy() {
        busyLabel = busyTokens.filter { busyShown.contains($0.key) }.values.first
        if busyLabel == nil { busyDetail = nil }
    }

    // MARK: - Лимиты при сохранении

    func limitViolations(in items: [MediaItem]) -> [LimitViolation] {
        var result: [LimitViolation] = []
        for item in items {
            var parts: [String] = []
            let v = item.values
            if v.title.count > settings.limitTitle {
                parts.append(settings.t("limTitle", v.title.count, settings.limitTitle))
            }
            if v.description.count > settings.limitDescription {
                parts.append(settings.t("limDescription", v.description.count, settings.limitDescription))
            }
            if v.keywords.count > settings.limitKeywords {
                parts.append(settings.t("limKeywords", v.keywords.count, settings.limitKeywords))
            }
            if !parts.isEmpty {
                result.append(LimitViolation(name: item.url.lastPathComponent,
                                             details: parts.joined(separator: " · ")))
            }
        }
        return result
    }

    func presentLimitAlert(_ violations: [LimitViolation], proceed: @escaping () -> Void) {
        limitAlert = violations
        limitAlertProceed = proceed
    }

    func confirmLimitAlert() {
        let proceed = limitAlertProceed
        limitAlert = nil
        limitAlertProceed = nil
        proceed?()
    }

    func dismissLimitAlert() {
        limitAlert = nil
        limitAlertProceed = nil
    }

    // MARK: - Папки

    /// Открывает папки и/или отдельные файлы (JPG, JPEG, MOV, MP4).
    /// Папка появляется в списке «Папки», отдельные файлы собираются в коллекцию «Файлы».
    func openURLs(_ urls: [URL]) {
        var files: [URL] = []
        for url in urls {
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                openFolder(url)
            } else if Limits.supportedExtensions.contains(url.pathExtension.lowercased()) {
                files.append(url)
            }
        }
        if !files.isEmpty { addFiles(files) }
    }

    func openFolder(_ url: URL) {
        let ref = FolderRef(url: url)
        if !openFolders.contains(ref) && !settings.favorites.contains(ref.path) {
            openFolders.append(ref)
        }
        select(ref)
    }

    /// Добавляет отдельные файлы. В сайдбаре появляется папка, где они лежат (только добавленные файлы).
    func addFiles(_ urls: [URL]) {
        var groups: [URL: [URL]] = [:]
        var order: [URL] = []
        for u in urls.map({ $0.standardizedFileURL }) {
            let parent = u.deletingLastPathComponent()
            if groups[parent] == nil { order.append(parent) }
            groups[parent, default: []].append(u)
        }
        for parent in order { addFiles(groups[parent] ?? [], parent: parent) }
    }

    private func addFiles(_ urls: [URL], parent: URL) {
        let ref = FolderRef.looseFiles(parent: parent)
        var seen = Set((itemsByFolder[ref.path] ?? []).map { $0.url.standardizedFileURL.path })
        let fresh = urls.map { $0.standardizedFileURL }.filter { seen.insert($0.path).inserted }

        if !openFolders.contains(ref) { openFolders.append(ref) }
        if itemsByFolder[ref.path] == nil { itemsByFolder[ref.path] = [] }
        select(ref)
        guard !fresh.isEmpty else { return }

        loading.insert(ref.path)
        let busy = beginBusy(settings.t("loading"))
        Task {
            do {
                let meta = try await ExifToolService.read(urls: fresh)
                var current = itemsByFolder[ref.path] ?? []
                let known = Set(current.map { $0.url.standardizedFileURL.path })
                for url in fresh where !known.contains(url.path) {
                    let item = MediaItem(url: url)
                    item.folderName = ref.name
                    if let v = meta[ExifToolService.normalize(url.path)] {
                        item.values = v
                        item.saved = v
                    }
                    current.append(item)
                }
                itemsByFolder[ref.path] = current
            } catch {
                flash(error.localizedDescription)
            }
            loading.remove(ref.path)
            endBusy(busy)
            recount()
        }
    }

    /// Убирает файл из списка отдельно добавленных файлов (сам файл на диске не трогается)
    func removeFromList(_ item: MediaItem) {
        guard let sel = selected, sel.isLooseFiles, var list = itemsByFolder[sel.path] else { return }
        list.removeAll { $0 === item }
        itemsByFolder[sel.path] = list
        selectedIDs.remove(item.id)
        purgeUndo(for: [item])
        recount()
    }

    func select(_ ref: FolderRef) {
        if selected != ref && !viewAll { selectedIDs.removeAll() }
        selected = ref
        if itemsByFolder[ref.path] == nil && !loading.contains(ref.path) {
            load(ref)
        } else if viewAll, let first = itemsByFolder[ref.path]?.first {
            scrollRequest = ScrollRequest(id: first.id)   // в режиме «Все файлы» прокручиваем к файлам этой папки
        }
    }

    func reload(_ ref: FolderRef) {
        loadErrors[ref.path] = nil
        if !loading.contains(ref.path) { load(ref) }
    }

    private func load(_ ref: FolderRef) {
        guard !ref.isLooseFiles else { return }
        loading.insert(ref.path)
        loadErrors[ref.path] = nil
        let busy = beginBusy(settings.t("loading"))
        Task {
            let urls = Self.listMedia(in: ref.url)
            let items = urls.map { MediaItem(url: $0) }
            let name = ref.name
            do {
                let meta = try await ExifToolService.read(urls: urls)
                for item in items {
                    item.folderName = name
                    if let v = meta[ExifToolService.normalize(item.url.path)] {
                        item.values = v
                        item.saved = v
                    }
                }
                itemsByFolder[ref.path] = items
                if viewAll, selected == ref, let first = items.first {
                    scrollRequest = ScrollRequest(id: first.id)
                }
            } catch {
                // Не показываем файлы с пустыми полями — иначе их можно случайно затереть при сохранении
                loadErrors[ref.path] = error.localizedDescription
            }
            loading.remove(ref.path)
            endBusy(busy)
            recount()
        }
    }

    nonisolated static func listMedia(in folder: URL) -> [URL] {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
        return urls
            .filter { Limits.supportedExtensions.contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    func closeFolder(_ ref: FolderRef) {
        let dirty = (itemsByFolder[ref.path] ?? []).filter { $0.isModified }
        if !dirty.isEmpty {
            switch askUnsaved(count: dirty.count) {
            case .cancel: return
            case .save:
                Task {
                    await saveAll()
                    // если сохранение не прошло (например, превышены лимиты), папку не закрываем
                    if (itemsByFolder[ref.path] ?? []).allSatisfy({ !$0.isModified }) { finishClose(ref) }
                }
                return
            case .discard: break
            }
        }
        finishClose(ref)
    }

    private func finishClose(_ ref: FolderRef) {
        registerClosed(ref, wasFavorite: false)
        openFolders.removeAll { $0 == ref }
        let ids = Set((itemsByFolder[ref.path] ?? []).map { $0.id })
        purgeUndo(ids: ids)
        itemsByFolder[ref.path] = nil
        loadErrors[ref.path] = nil
        if selected == ref {
            selected = openFolders.last
            selectedIDs.removeAll()
        }
        recount()
    }

    func addFavorite(_ url: URL) {
        settings.addFavorite(url)
        // Если папка была в «Открытых» — переносим в «Избранное»
        let ref = FolderRef(url: url)
        openFolders.removeAll { $0 == ref }
    }

    func removeFavorite(_ ref: FolderRef) {
        registerClosed(ref, wasFavorite: true)
        settings.removeFavorite(ref.path)
        if selected == ref { selected = nil }
        refreshVisible()
    }

    // MARK: - Отмена закрытия папки (10 секунд)

    private func registerClosed(_ ref: FolderRef, wasFavorite: Bool) {
        closedTimer?.cancel()
        let index = wasFavorite
            ? (settings.favorites.firstIndex(of: ref.path) ?? settings.favorites.count)
            : (openFolders.firstIndex(of: ref) ?? openFolders.count)
        closedSnapshot = ClosedFolderSnapshot(ref: ref, wasFavorite: wasFavorite, index: index,
                                              items: itemsByFolder[ref.path],
                                              loadError: loadErrors[ref.path])
        closedNotice = ClosedFolderNotice(name: ref.name, seconds: 10)
        closedTimer = Task { [weak self] in
            for _ in 0..<10 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                guard let self else { return }
                if var n = self.closedNotice {
                    n.seconds -= 1
                    self.closedNotice = n
                }
            }
            if Task.isCancelled { return }
            self?.closedNotice = nil
            self?.closedSnapshot = nil
        }
    }

    /// «Отменить» в строке состояния: папка возвращается в сайдбар
    func undoCloseFolder() {
        guard let snap = closedSnapshot else { return }
        closedTimer?.cancel()
        closedTimer = nil
        closedSnapshot = nil
        closedNotice = nil

        if snap.wasFavorite {
            if !settings.favorites.contains(snap.ref.path) {
                var list = settings.favorites
                list.insert(snap.ref.path, at: min(snap.index, list.count))
                settings.favorites = list
            }
        } else {
            if !openFolders.contains(snap.ref) {
                openFolders.insert(snap.ref, at: min(snap.index, openFolders.count))
            }
            if let items = snap.items {
                itemsByFolder[snap.ref.path] = items
            } else if snap.ref.isLooseFiles {
                itemsByFolder[snap.ref.path] = []
            }
            if let e = snap.loadError { loadErrors[snap.ref.path] = e }
        }
        select(snap.ref)
        recount()
    }

    /// «Открыть…»: можно выбрать и папки, и отдельные файлы
    func chooseToOpen() {
        let p = NSOpenPanel()
        p.canChooseDirectories = true
        p.canChooseFiles = true
        p.allowsMultipleSelection = true
        p.allowedContentTypes = [.jpeg, .quickTimeMovie, .mpeg4Movie]
        p.prompt = settings.t("choose")
        p.message = settings.t("chooseFilesOrFolders")
        if p.runModal() == .OK { openURLs(p.urls) }
    }

    func chooseFavoriteFolders() {
        let urls = pickFolders()
        urls.forEach { settings.addFavorite($0) }
        if let first = urls.first { select(FolderRef(url: first)) }
    }

    private func pickFolders() -> [URL] {
        let p = NSOpenPanel()
        p.canChooseDirectories = true
        p.canChooseFiles = false
        p.allowsMultipleSelection = true
        p.prompt = settings.t("choose")
        p.message = settings.t("chooseFolder")
        return p.runModal() == .OK ? p.urls : []
    }

    // MARK: - Drag & drop папок на окно

    private final class URLBox {
        var urls: [URL] = []
        let lock = NSLock()
    }

    func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        let fileProviders = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !fileProviders.isEmpty else { return false }
        let box = URLBox()
        let group = DispatchGroup()
        for p in fileProviders {
            group.enter()
            p.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { data, _ in
                var url: URL?
                if let d = data as? Data { url = URL(dataRepresentation: d, relativeTo: nil) }
                else if let u = data as? URL { url = u }
                if let u = url {
                    box.lock.lock()
                    box.urls.append(u)
                    box.lock.unlock()
                }
                group.leave()
            }
        }
        group.notify(queue: .main) {
            let urls = box.urls
            Task { @MainActor in AppState.shared.openURLs(urls) }
        }
        return true
    }

    // MARK: - Редактирование

    func setTitle(_ s: String, for item: MediaItem) {
        let v = s.replacingOccurrences(of: "\n", with: " ")
        change(item, .title) { $0.title = v }
    }

    func setDescription(_ s: String, for item: MediaItem) {
        let v = s.replacingOccurrences(of: "\n", with: " ")
        change(item, .description) { $0.description = v }
    }

    func setKeywords(_ list: [String], for item: MediaItem, coalesce: Bool = false) {
        change(item, .keywords, coalesce: coalesce) { $0.keywords = list }
    }

    func addKeywords(_ raw: String, to item: MediaItem) {
        let parts = raw.split(whereSeparator: { ",;\n\r".contains($0) }).map(String.init)
        var list = item.values.keywords
        var existing = Set(list.map { $0.lowercased() })
        var duplicates = 0
        var added = 0
        for p in parts {
            let k = p.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !k.isEmpty else { continue }
            if existing.contains(k.lowercased()) { duplicates += 1; continue }
            list.append(k)
            existing.insert(k.lowercased())
            added += 1
        }
        if added == 0 && duplicates > 0 { flash(settings.t("keywordExists")) }
        setKeywords(list, for: item)
    }

    func removeKeyword(_ k: String, from item: MediaItem) {
        setKeywords(item.values.keywords.filter { $0 != k }, for: item)
    }

    /// Ставит слово `k` на место слова `target`
    func moveKeyword(_ k: String, onto target: String, in item: MediaItem) {
        var list = item.values.keywords
        guard let from = list.firstIndex(of: k), let to = list.firstIndex(of: target), from != to else { return }
        let moved = list.remove(at: from)
        list.insert(moved, at: to)
        setKeywords(list, for: item, coalesce: true)
    }

    func moveKeywordToEnd(_ k: String, in item: MediaItem) {
        var list = item.values.keywords
        guard let from = list.firstIndex(of: k), from != list.count - 1 else { return }
        list.append(list.remove(at: from))
        setKeywords(list, for: item, coalesce: true)
    }

    func change(_ item: MediaItem, _ field: Field, coalesce: Bool = false,
                        _ mutate: (inout MetaValues) -> Void) {
        let before = item.values
        var after = before
        mutate(&after)
        guard after != before else { return }
        item.values = after
        item.saveError = nil
        redoStack.removeAll()

        let now = Date()
        let entry = UndoEntry(item: item, field: field, before: before, after: after, time: now)
        if groupEntries != nil {
            // массовое действие: все правки отменяются одним нажатием
            groupEntries?.append(entry)
        } else if (coalesce || field != .keywords),
                  var lastBatch = undoStack.last, lastBatch.entries.count == 1,
                  var last = lastBatch.entries.first, last.item === item, last.field == field,
                  now.timeIntervalSince(last.time) < 1.0 {
            last.after = after
            last.time = now
            lastBatch.entries = [last]
            undoStack[undoStack.count - 1] = lastBatch
        } else {
            undoStack.append(UndoBatch(entries: [entry]))
            if undoStack.count > 500 { undoStack.removeFirst() }
        }
        recount()
    }

    /// Выполняет несколько правок как одно действие: «Отменить» откатит их все сразу
    func grouped(_ body: () -> Void) {
        groupEntries = []
        body()
        let entries = groupEntries ?? []
        groupEntries = nil
        guard !entries.isEmpty else { return }
        undoStack.append(UndoBatch(entries: entries))
        if undoStack.count > 500 { undoStack.removeFirst() }
        recount()
    }

    /// Убирает записи отмены/повтора для файлов (после принудительного восстановления значений)
    func purgeUndo(for items: [MediaItem]) {
        purgeUndo(ids: Set(items.map { $0.id }))
    }

    func purgeUndo(ids: Set<UUID>) {
        func clean(_ stack: [UndoBatch]) -> [UndoBatch] {
            stack.compactMap { batch in
                var b = batch
                b.entries.removeAll { ids.contains($0.item.id) }
                return b.entries.isEmpty ? nil : b
            }
        }
        undoStack = clean(undoStack)
        redoStack = clean(redoStack)
    }

    // MARK: - Отмена / повтор

    func undo() {
        NSApp.keyWindow?.makeFirstResponder(nil)
        guard let batch = undoStack.popLast() else { return }
        for e in batch.entries.reversed() { restore(e.item, e.field, from: e.before) }
        redoStack.append(batch)
        recount()
    }

    func redo() {
        NSApp.keyWindow?.makeFirstResponder(nil)
        guard let batch = redoStack.popLast() else { return }
        for e in batch.entries { restore(e.item, e.field, from: e.after) }
        undoStack.append(batch)
        recount()
    }

    private func restore(_ item: MediaItem, _ field: Field, from v: MetaValues) {
        switch field {
        case .title: item.values.title = v.title
        case .description: item.values.description = v.description
        case .keywords: item.values.keywords = v.keywords
        }
        item.saveError = nil
    }

    func recount() {
        dirtyCount = itemsByFolder.values.reduce(0) { $0 + $1.filter { $0.isModified }.count }
        canUndo = !undoStack.isEmpty
        canRedo = !redoStack.isEmpty
    }

    // MARK: - Сохранение

    func saveAll(force: Bool = false) async {
        guard !isSaving else { return }
        NSApp.keyWindow?.makeFirstResponder(nil)
        let dirty = itemsByFolder.values.flatMap { $0 }.filter { $0.isModified }
        guard !dirty.isEmpty else { return }
        if !force {
            let violations = limitViolations(in: dirty)
            if !violations.isEmpty {
                presentLimitAlert(violations) { Task { await self.saveAll(force: true) } }
                return
            }
        }
        let r = await writeItems(dirty)
        flash(r.failed == 0 ? settings.t("saved", r.ok) : settings.t("saveFailed", r.failed))
    }

    /// Записывает значения в файлы (независимо от того, менялись они или нет).
    func writeItems(_ items: [MediaItem]) async -> (ok: Int, failed: Int) {
        isSaving = true
        let busy = beginBusy(settings.t("busyWriting"))
        defer { endBusy(busy) }
        let copyright = settings.activeCopyright
        var ok = 0, failed = 0, processed = 0

        for chunk in items.chunked(into: 8) {
            if items.count > 1 {
                status = settings.t("saving", processed, items.count)
                setBusyDetail(settings.t("saving", processed, items.count))
            }
            let jobs = chunk.map {
                WriteJob(id: $0.id, url: $0.url, kind: $0.kind, values: $0.values, clearFirst: $0.pendingClear)
            }
            let errors = await ExifToolService.write(jobs: jobs, copyright: copyright)
            for (item, job) in zip(chunk, jobs) {
                if let e = errors[job.id] {
                    item.saveError = e
                    failed += 1
                } else {
                    item.saved = job.values
                    item.pendingClear = false
                    item.saveError = nil
                    ok += 1
                }
            }
            processed += chunk.count
            recount()
        }
        isSaving = false
        recount()
        return (ok, failed)
    }

    func askUnsaved(count: Int) -> UnsavedChoice {
        let a = NSAlert()
        a.messageText = settings.t("unsavedTitle")
        a.informativeText = settings.t("unsavedMessage", count)
        a.addButton(withTitle: settings.t("save"))
        a.addButton(withTitle: settings.t("dontSave"))
        a.addButton(withTitle: settings.t("cancel"))
        switch a.runModal() {
        case .alertFirstButtonReturn: return .save
        case .alertSecondButtonReturn: return .discard
        default: return .cancel
        }
    }

    func flash(_ msg: String) {
        status = msg
        Task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if status == msg { status = nil }
        }
    }
}
