import SwiftUI
import AppKit
import UniformTypeIdentifiers

// Выделение, перезапись, очистка, CSV
extension AppState {

    // MARK: - Выделение

    var selectedItems: [MediaItem] { visibleItems.filter { selectedIDs.contains($0.id) } }

    var allSelected: Bool {
        let items = visibleItems
        return !items.isEmpty && items.allSatisfy { selectedIDs.contains($0.id) }
    }

    func toggleSelection(_ item: MediaItem) {
        if selectedIDs.contains(item.id) { selectedIDs.remove(item.id) } else { selectedIDs.insert(item.id) }
    }

    func toggleSelectAll() {
        if allSelected { selectedIDs.removeAll() } else { selectedIDs = Set(visibleItems.map { $0.id }) }
    }

    // MARK: - Очистка отдельных полей

    func clearField(_ field: Field, of item: MediaItem) {
        switch field {
        case .title: setTitle("", for: item)
        case .description: setDescription("", for: item)
        case .keywords: change(item, .keywords) { $0.keywords = [] }
        }
    }

    // MARK: - Копирование / вставка метаданных

    func copyMetadata(_ item: MediaItem) {
        metaClipboard = item.values
    }

    /// Вставляет в карточку; если карточка входит в выделение из нескольких файлов — во все выбранные.
    func pasteMetadata(onto item: MediaItem) {
        guard let clip = metaClipboard else { return }
        let targets = (selectedIDs.contains(item.id) && selectedIDs.count > 1) ? selectedItems : [item]
        grouped {
            for t in targets {
                setTitle(clip.title, for: t)
                setDescription(clip.description, for: t)
                change(t, .keywords) { $0.keywords = clip.keywords }
            }
        }
    }

    // MARK: - Принудительная запись одного файла

    func rewrite(_ item: MediaItem) {
        guard !isSaving else { return }
        NSApp.keyWindow?.makeFirstResponder(nil)
        let violations = limitViolations(in: [item])
        if !violations.isEmpty {
            presentLimitAlert(violations) { [weak self] in self?.rewriteForced(item) }
            return
        }
        rewriteForced(item)
    }

    private func rewriteForced(_ item: MediaItem) {
        guard !isSaving else { return }
        Task {
            let r = await writeItems([item])
            flash(r.failed == 0
                  ? settings.t("rewritten", item.url.lastPathComponent)
                  : settings.t("saveFailed", r.failed))
        }
    }

    /// Кнопка «Перезаписать» на панели: записывает метаданные всех выбранных файлов, даже если они не менялись
    func rewriteSelected() {
        let items = selectedItems
        guard !items.isEmpty, !isSaving else { return }
        NSApp.keyWindow?.makeFirstResponder(nil)
        let violations = limitViolations(in: items)
        if !violations.isEmpty {
            presentLimitAlert(violations) { [weak self] in self?.rewriteItemsForced(items) }
            return
        }
        rewriteItemsForced(items)
    }

    private func rewriteItemsForced(_ items: [MediaItem]) {
        guard !isSaving else { return }
        Task {
            let r = await writeItems(items)
            flash(r.failed == 0 ? settings.t("rewrittenMany", r.ok) : settings.t("saveFailed", r.failed))
        }
    }

    // MARK: - Очистка метаданных выбранных файлов (применяется при сохранении)

    func clearSelectedMetadata() {
        let items = selectedItems
        guard !items.isEmpty, !isSaving else { return }

        let a = NSAlert()
        a.alertStyle = .warning
        a.messageText = settings.t("clearConfirmTitle")
        a.informativeText = settings.t("clearConfirmText", items.count)
        a.addButton(withTitle: settings.t("clearAction"))
        a.addButton(withTitle: settings.t("cancel"))
        guard a.runModal() == .alertFirstButtonReturn else { return }

        NSApp.keyWindow?.makeFirstResponder(nil)
        grouped {
            for item in items {
                clearField(.title, of: item)
                clearField(.description, of: item)
                clearField(.keywords, of: item)
            }
        }
        for item in items {
            item.pendingClear = true      // в файле очистится при нажатии «Сохранить»
            item.saveError = nil
        }
        recount()
        flash(settings.t("cleared", items.count))
    }

    // MARK: - Найти и заменить

    /// Заменяет текст в метаданных выбранных файлов (если ничего не выбрано — всех файлов папки).
    /// Изменения только в программе, в файлы пишутся по кнопке «Сохранить».
    func findReplace(find: String, replaceWith: String,
                     inTitles: Bool, inDescriptions: Bool, inKeywords: Bool,
                     matchCase: Bool, wholeWords: Bool) -> (occurrences: Int, files: Int) {
        guard !find.isEmpty else { return (0, 0) }
        NSApp.keyWindow?.makeFirstResponder(nil)

        var pattern = NSRegularExpression.escapedPattern(for: find)
        if wholeWords {
            // «cat» найдёт cat, но не catalog и concatenate
            pattern = "(?<![\\p{L}\\p{N}_])" + pattern + "(?![\\p{L}\\p{N}_])"
        }
        guard let regex = try? NSRegularExpression(pattern: pattern,
                                                    options: matchCase ? [] : [.caseInsensitive]) else { return (0, 0) }
        let template = NSRegularExpression.escapedTemplate(for: replaceWith)

        func apply(_ text: String) -> (String, Int) {
            let range = NSRange(text.startIndex..., in: text)
            let n = regex.numberOfMatches(in: text, options: [], range: range)
            guard n > 0 else { return (text, 0) }
            return (regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: template), n)
        }

        let targets = selectedItems.isEmpty ? visibleItems : selectedItems
        var occurrences = 0
        var files = 0
        grouped {
        for item in targets {
            var changed = false
            if inTitles {
                let (t, n) = apply(item.values.title)
                if n > 0 { setTitle(t, for: item); occurrences += n; changed = true }
            }
            if inDescriptions {
                let (d, n) = apply(item.values.description)
                if n > 0 { setDescription(d, for: item); occurrences += n; changed = true }
            }
            if inKeywords {
                var total = 0
                let replaced = item.values.keywords.map { kw -> String in
                    let (r, n) = apply(kw)
                    total += n
                    return r
                }
                if total > 0 {
                    let cleaned = cleanKeywords(replaced)
                    change(item, .keywords) { $0.keywords = cleaned }
                    occurrences += total
                    changed = true
                }
            }
            if changed { files += 1 }
        }
        }
        return (occurrences, files)
    }

    /// Сколько файлов затронет «Найти и заменить»
    var findReplaceTargetCount: Int { selectedItems.isEmpty ? visibleItems.count : selectedItems.count }

    // MARK: - Добавить в конец (для нескольких выбранных файлов)

    /// Дописывает текст в конец заголовков и описаний и добавляет ключевые слова.
    /// Если `position` задана (с 1), новые слова вставляются на это место, остальные сдвигаются дальше.
    func appendToSelected(title: String, description: String, keywords: [String], position: Int?) -> Int {
        NSApp.keyWindow?.makeFirstResponder(nil)
        let targets = selectedItems
        let newWords = cleanKeywords(keywords)

        grouped {
        for item in targets {
            if !title.isEmpty { setTitle(item.values.title + title, for: item) }
            if !description.isEmpty { setDescription(item.values.description + description, for: item) }
            if !newWords.isEmpty {
                var list = item.values.keywords
                let existing = Set(list.map { $0.lowercased() })
                let fresh = newWords.filter { !existing.contains($0.lowercased()) }
                guard !fresh.isEmpty else { continue }
                if let p = position {
                    list.insert(contentsOf: fresh, at: min(max(p - 1, 0), list.count))
                } else {
                    list += fresh
                }
                change(item, .keywords) { $0.keywords = list }
            }
        }
        }
        return targets.count
    }

    // MARK: - CSV: импорт

    /// CSV, брошенный на окно вместе с папками: файлы из папок загружаются не сразу, поэтому ждём, пока их число перестанет расти
    func importCSVWhenReady(_ url: URL, afterOpening: Bool) async {
        if afterOpening {
            var last = -1, stable = 0
            for _ in 0..<60 {
                try? await Task.sleep(nanoseconds: 250_000_000)
                let n = allLoadedItems.count
                if n > 0 && n == last { stable += 1; if stable >= 3 { break } } else { stable = 0 }
                last = n
            }
        }
        importCSV(from: url)
    }

    func importCSV() {
        // Применяется ко всем загруженным файлам из всех открытых папок, а не только к активной
        guard !allLoadedItems.isEmpty else { return }

        let p = NSOpenPanel()
        p.allowedContentTypes = [.commaSeparatedText, .plainText]
        p.canChooseDirectories = false
        p.allowsMultipleSelection = false
        p.prompt = settings.t("choose")
        guard p.runModal() == .OK, let url = p.url else { return }
        importCSV(from: url)
    }

    /// Импорт из CSV-файла: общий для кнопки «Импорт из CSV» и перетаскивания CSV на окно
    func importCSV(from url: URL) {
        let items = allLoadedItems
        guard !items.isEmpty else { flash(settings.t("csvNoItems")); return }

        let text: String
        do { text = try CSV.readFile(url) } catch {
            flash(settings.t("csvReadError"))
            return
        }
        let rows = CSV.parse(text, delimiter: CSV.detectDelimiter(text))
        guard let header = rows.first,
              let fIdx = CSVColumns.index(of: CSVColumns.filename, in: header) else {
            flash(settings.t("csvNoFilename"))
            return
        }
        let tIdx = CSVColumns.index(of: CSVColumns.title, in: header)
        let dIdx = CSVColumns.index(of: CSVColumns.description, in: header)
        let kIdx = CSVColumns.index(of: CSVColumns.keywords, in: header)

        // Сопоставление по имени файла (если в разных папках есть файлы с одним именем, обновляются все).
        // Если по полному имени ничего нет, пробуем имя без расширения (если оно однозначно).
        var byName: [String: [MediaItem]] = [:]
        var byBase: [String: [MediaItem]] = [:]
        for it in items {
            byName[it.url.lastPathComponent.lowercased(), default: []].append(it)
            byBase[it.url.deletingPathExtension().lastPathComponent.lowercased(), default: []].append(it)
        }

        func cell(_ row: [String], _ idx: Int?) -> String? {
            guard let i = idx, i < row.count else { return nil }
            let v = row[i].trimmingCharacters(in: .whitespacesAndNewlines)
            return v.isEmpty ? nil : v
        }

        var imported = 0, missing = 0
        grouped {
            for row in rows.dropFirst() {
                guard let name = cell(row, fIdx)?.lowercased() else { continue }
                var matches = byName[name] ?? []
                if matches.isEmpty, let list = byBase[name], list.count == 1 { matches = list }
                guard !matches.isEmpty else { missing += 1; continue }

                for item in matches {
                    if let t = cell(row, tIdx) { setTitle(t, for: item) }
                    if let d = cell(row, dIdx) { setDescription(d, for: item) }
                    if let k = cell(row, kIdx) {
                        let list = k.split(whereSeparator: { ",;|\n".contains($0) }).map(String.init)
                        let cleaned = cleanKeywords(list)
                        change(item, .keywords) { $0.keywords = cleaned }
                    }
                    imported += 1
                }
            }
        }
        flash(settings.t("csvImported", imported, missing))
    }

    // MARK: - CSV: экспорт

    func exportCSV() {
        let items = selectedItems.isEmpty ? visibleItems : selectedItems
        guard !items.isEmpty else { return }
        var rows: [[String]] = [["Filename", "Title", "Description", "Keywords"]]
        for it in items {
            rows.append([it.url.lastPathComponent, it.values.title, it.values.description,
                         it.values.keywords.joined(separator: ", ")])
        }
        csvPreview = rows   // сначала предпросмотр, файл пишется кнопкой «Экспорт»
    }

    func commitCSVExport(_ rows: [[String]]) {
        let p = NSSavePanel()
        p.allowedContentTypes = [.commaSeparatedText]
        p.nameFieldStringValue = (selected?.name ?? "metadata") + ".csv"
        p.canCreateDirectories = true
        guard p.runModal() == .OK, let url = p.url else { return }
        // Формат как в примере: разделитель «;», строки CRLF, UTF-8 без BOM
        do {
            try CSV.encode(rows, delimiter: ";").write(to: url, atomically: true, encoding: .utf8)
            csvPreview = nil
            flash(settings.t("csvExported", rows.count - 1))
        } catch {
            flash(error.localizedDescription)
        }
    }

    /// Убирает файлы из списка (на диске они остаются)
    func removeItemsFromList(_ items: [MediaItem]) {
        for (key, list) in itemsByFolder where list.contains(where: { x in items.contains { $0 === x } }) {
            itemsByFolder[key] = list.filter { x in !items.contains { $0 === x } }
        }
        items.forEach { selectedIDs.remove($0.id) }
        purgeUndo(for: items)
        recount()
        refreshVisible()
    }

    // MARK: - Редактор файла (на всё окно)

    var editorItem: MediaItem? {
        editorActive && editorItems.indices.contains(editorIndex) ? editorItems[editorIndex] : nil
    }

    /// Сколько изменённых файлов запишет кнопка «Сохранить» в редакторе
    var editorDirtyCount: Int { editorTouched.filter { $0.isModified }.count }

    func openEditor(_ item: MediaItem) {
        let list = visibleItems
        guard let idx = list.firstIndex(where: { $0 === item }) else { return }
        NSApp.keyWindow?.makeFirstResponder(nil)
        editorItems = list
        editorIndex = idx
        editorSnapshots = [:]
        editorTouched = []
        editorActive = true
        registerEditorVisit(item)
    }

    private func registerEditorVisit(_ item: MediaItem) {
        if editorSnapshots[item.id] == nil {
            editorSnapshots[item.id] = item.values
            editorTouched.append(item)
        }
    }

    /// Следующий / предыдущий файл по кругу
    func editorStep(_ delta: Int) {
        let n = editorItems.count
        guard n > 0 else { return }
        NSApp.keyWindow?.makeFirstResponder(nil)
        editorIndex = ((editorIndex + delta) % n + n) % n
        registerEditorVisit(editorItems[editorIndex])
    }

    private func closeEditor() {
        editorActive = false
        editorItems = []
        editorSnapshots = [:]
        editorTouched = []
    }

    /// «Отмена»: возвращает значения всех файлов, которые открывались в редакторе, и закрывает его
    func editorCancel() {
        NSApp.keyWindow?.makeFirstResponder(nil)
        for item in editorTouched {
            if let snap = editorSnapshots[item.id] {
                item.values = snap
                item.saveError = nil
            }
        }
        purgeUndo(for: editorTouched)
        closeEditor()
        recount()
    }

    /// «Сохранить»: записывает в файлы все изменённые файлы, которые открывались в редакторе
    func editorSave(force: Bool = false) {
        NSApp.keyWindow?.makeFirstResponder(nil)
        let dirty = editorTouched.filter { $0.isModified }
        if !force {
            let violations = limitViolations(in: dirty)
            if !violations.isEmpty {
                presentLimitAlert(violations) { [weak self] in self?.editorSave(force: true) }
                return
            }
        }
        closeEditor()
        guard !dirty.isEmpty, !isSaving else { return }
        Task {
            let r = await writeItems(dirty)
            flash(r.failed == 0 ? settings.t("saved", r.ok) : settings.t("saveFailed", r.failed))
        }
    }

    // MARK: - Импорт / экспорт настроек программы (JSON)

    func exportSettings() {
        let p = NSSavePanel()
        p.allowedContentTypes = [.json]
        p.nameFieldStringValue = "MetaFlow-settings.json"
        p.canCreateDirectories = true
        guard p.runModal() == .OK, let url = p.url else { return }
        do {
            try settings.exportJSON().write(to: url, options: .atomic)
            flash(settings.t("settingsExported"))
        } catch {
            flash(error.localizedDescription)
        }
    }

    func importSettings() {
        let p = NSOpenPanel()
        p.allowedContentTypes = [.json]
        p.canChooseDirectories = false
        p.allowsMultipleSelection = false
        p.prompt = settings.t("choose")
        guard p.runModal() == .OK, let url = p.url else { return }
        do {
            try settings.importJSON(Data(contentsOf: url))
            flash(settings.t("settingsImported"))
        } catch {
            flash(settings.t("settingsImportError"))
        }
    }
}
