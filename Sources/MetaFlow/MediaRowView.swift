import SwiftUI
import UniformTypeIdentifiers
import AppKit

// MARK: - Карточка файла

struct MediaRowView: View {
    @ObservedObject var item: MediaItem
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Карточка сначала рисуется облегчённой (простой текст и блоки без перетаскивания), и только через
    /// мгновение после остановки на экране в неё подставляются настоящие поля ввода. Так при быстрой прокрутке
    /// не создаются тяжёлые элементы для карточек, которые тут же уезжают за край.
    @State private var interactive = false

    private var isSelected: Bool { state.selectedIDs.contains(item.id) }
    private var titleColor: Color { item.values.title.count > settings.limitTitle ? Theme.bad : Theme.good }
    private var descColor: Color { item.values.description.count > settings.limitDescription ? Theme.bad : Theme.good }
    private var kwCount: Int { item.values.keywords.count }
    /// Ключевые слова: зелёный до лимита, красный выше лимита
    private var kwColor: Color { kwCount > settings.limitKeywords ? Theme.bad : Theme.good }


    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            VStack(alignment: .leading, spacing: 10) {
                // Превью слева, заголовок и описание справа; пропорции превью учитываются
                HStack(alignment: .center, spacing: 16) {
                    ThumbnailView(item: item)

                    VStack(alignment: .leading, spacing: 10) {
                        FieldHeader(title: settings.t("title"), count: item.values.title.count,
                                    limit: settings.limitTitle, color: titleColor,
                                    hasValue: !item.values.title.isEmpty, copyText: item.values.title) {
                            state.clearField(.title, of: item)
                        }
                        if interactive {
                            SyncedTextField(item: item, keyPath: \.title, multiline: false) {
                                state.setTitle($0, for: item)
                            }
                        } else {
                            StaticField(text: item.values.title, multiline: false) { interactive = true }
                        }

                        FieldHeader(title: settings.t("description"), count: item.values.description.count,
                                    limit: settings.limitDescription, color: descColor,
                                    hasValue: !item.values.description.isEmpty, copyText: item.values.description) {
                            state.clearField(.description, of: item)
                        }
                        if interactive {
                            SyncedTextField(item: item, keyPath: \.description, multiline: true) {
                                state.setDescription($0, for: item)
                            }
                        } else {
                            StaticField(text: item.values.description, multiline: true) { interactive = true }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }

                // Ключевые слова — во всю ширину карточки
                FieldHeader(title: settings.t("keywords"), count: kwCount,
                            limit: settings.limitKeywords, color: kwColor,
                            hasValue: kwCount > 0, copyText: item.values.keywords.joined(separator: ", "), presetsFor: item) {
                    state.clearField(.keywords, of: item)
                }
                if interactive {
                    KeywordsEditor(item: item)
                } else {
                    StaticKeywords(item: item) { interactive = true }
                }

                if item.changedOnDisk {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                        Text(settings.t("diskChanged")).font(.system(size: 12))
                        Spacer()
                        Button(settings.t("reread")) { Task { await state.rereadFromDisk(item) } }
                    }
                    .foregroundColor(Theme.warn)
                }
                if let e = item.saveError {
                    Text(e).font(.system(size: 12)).foregroundColor(Theme.bad)
                }
            }
            .padding(Metrics.cardPadding)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Подсветка левой зоны карточки — только если у файла есть несохранённые изменения
        .background(alignment: .leading) {
            if item.isModified {
                UnevenRoundedRectangle(topLeadingRadius: Metrics.rCard, bottomLeadingRadius: Metrics.rCard,
                                       bottomTrailingRadius: 0, topTrailingRadius: 0)
                    .fill(LinearGradient(colors: [Theme.warn.opacity(0.20), Theme.warn.opacity(0)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: 240)
            }
        }
        // Фон без обрезки содержимого (обрезка по маске тормозит прокрутку)
        .background(RoundedRectangle(cornerRadius: Metrics.rCard).fill(theme.card))
        .overlay(RoundedRectangle(cornerRadius: Metrics.rCard).stroke(theme.border.opacity(0.55), lineWidth: 1))
        .overlay(alignment: .leading) {
            if item.isModified {
                RoundedRectangle(cornerRadius: Metrics.rCard)
                    .fill(Theme.warn)
                    .mask(alignment: .leading) { Rectangle().frame(width: 5) }
                    .allowsHitTesting(false)
            }
        }
        .contentShape(Rectangle())
        .task {
            guard !interactive else { return }
            try? await Task.sleep(nanoseconds: 160_000_000)
            while !Task.isCancelled && !ScrollClock.idle { try? await Task.sleep(nanoseconds: 120_000_000) }
            if !Task.isCancelled { interactive = true }
        }
        .onContinuousHover { _ in if !interactive && ScrollClock.idle { interactive = true } }
        .appContextMenu(active: !state.menusBlocked) { cardMenu }
    }

    /// Меню карточки: поля, редактор, все метаданные, проводник
    private var cardMenu: [MenuEntry] {
        let d = UserDefaults.standard
        func put(_ text: String) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        }
        let tiles: [String: (String, () -> Void)] = [
            "title": ("textformat", { put(item.values.title) }),
            "description": ("text.alignleft", { put(item.values.description) }),
            "keywords": ("tag", { put(item.values.keywords.joined(separator: ", ")) }),
            "name": ("doc", { put(item.url.lastPathComponent) })]
        var e: [MenuEntry] = (d.string(forKey: "cardMenuItems") ?? CardMenu.items).components(separatedBy: ",").map { id in
            let title = settings.t(CardMenu.names[id] ?? id)
            switch id {
            case "edit": return .item(title, icon: "square.and.pencil") { state.openEditor(item) }
            case "copyAll": return .item(title, icon: "doc.on.doc") { state.copyMetadata(item) }
            case "pasteAll": return .item(title, icon: "doc.on.clipboard", enabled: state.metaClipboard != nil) { state.pasteMetadata(onto: item) }
            case "meta": return .item(title, icon: "list.bullet.rectangle") { state.metadataItem = item }
            case "finder": return .item(title, icon: "folder") { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
            case "group":
                var g = MenuEntry(title: title)
                g.group = (d.string(forKey: "cardMenuTiles") ?? CardMenu.tiles).components(separatedBy: ",").compactMap { key in
                    tiles[key].map { t in .item(settings.t(CardMenu.names[key] ?? key), icon: t.0, action: t.1) }
                }
                return g
            default: return .separator
            }
        }
        if state.selected?.isLooseFiles == true {
            e.append(.separator)
            e.append(.item(settings.t("removeFromList"), icon: "minus.circle") { state.removeFromList(item) })
        }
        return e
    }

    /// Полоса с именем файла на всю ширину карточки: галочка, имя | папка, кнопка перезаписи
    private var header: some View {
        HStack(spacing: 8) {
            Button { state.toggleSelection(item) } label: {
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .font(.system(size: Metrics.checkboxFont))
                    .foregroundColor(isSelected ? theme.accent : theme.secondary)
                    .frame(width: Metrics.checkboxWidth)
            }
            .buttonStyle(SoftButtonStyle())
            .help(settings.t("tipSelectFile"))

            Image(systemName: item.kind == .video ? "video" : "photo")
                .font(.system(size: 14))
                .foregroundColor(theme.secondary)
                .help(item.kind == .video ? settings.t("kindVideo") : settings.t("kindPhoto"))

            LabelMenu(item: item)

            Text(item.url.lastPathComponent)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(isSelected ? theme.accent : theme.text)
                .lineLimit(1)
                .truncationMode(.middle)

            // В режиме «Все» после разделителя показываем, из какой папки файл
            if state.viewAll && !item.folderName.isEmpty {
                Text("|")
                    .font(.system(size: 13))
                    .foregroundColor(theme.secondary.opacity(0.7))
                Text(item.folderName)
                    .font(.system(size: 12))
                    .foregroundColor(theme.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            if item.isModified {
                Circle().fill(Theme.warn).frame(width: 8, height: 8)
                    .help(settings.t("modifiedDot"))
            }

            Spacer(minLength: 8)

            Button { state.rewrite(item) } label: {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(theme.accent)
            }
            .buttonStyle(SoftButtonStyle())
            .disabled(state.isSaving)
            .help(settings.t("rewrite"))
        }
        .padding(.horizontal, Metrics.cardPadding)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { state.toggleSelection(item) }
        .background(isSelected ? theme.accent.opacity(theme.isDark ? 0.34 : 0.26) : Color.clear, in: headerShape)
        .background(theme.headerColor, in: headerShape)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: isSelected)
    }

    private var headerShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: Metrics.rCard, bottomLeadingRadius: 0,
                               bottomTrailingRadius: 0, topTrailingRadius: Metrics.rCard)
    }
}

struct FieldHeader: View {
    let title: String
    let count: Int
    let limit: Int
    let color: Color
    let hasValue: Bool
    let copyText: String
    var presetsFor: MediaItem? = nil
    let onClear: () -> Void
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    private func icon(_ name: String, _ tip: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name)
                .font(.system(size: 11, weight: .bold))
                .frame(width: 22, height: 18)
                .background(RoundedRectangle(cornerRadius: Metrics.rButtonCompact).fill(theme.chip))
        }
        .buttonStyle(SoftButtonStyle())
        .foregroundColor(theme.accent)
        .disabled(!hasValue)
        .opacity(hasValue ? 1 : 0.35)
        .help(tip)
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 12, weight: .semibold))
            icon("doc.on.doc", settings.t("copyField")) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(copyText, forType: .string)
            }
            if let p = presetsFor { PresetsMenu(item: p) }
            Spacer()
            icon("xmark", settings.t("clearField"), onClear)
            Text("|").foregroundColor(theme.border)
            HStack(spacing: 6) {
                Text("\(count)")
                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                    .foregroundColor(color)
                Text("/ \(limit)")
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundColor(theme.secondary)
            }
            .help(settings.t("tipCounter"))
        }
    }
}

// MARK: - Миниатюра

struct ThumbnailView: View {
    let item: MediaItem
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @State private var image: NSImage?
    @State private var aspect: CGFloat

    init(item: MediaItem) {
        self.item = item
        // Если миниатюра уже в кэше, показываем её сразу, без мигания
        _image = State(initialValue: ThumbnailLoader.shared.cached(item.url, width: Int(AppSettings.shared.thumbSize)))
        _aspect = State(initialValue: item.aspect ?? 4.0 / 3.0)
    }

    private var bucket: Int { Int(settings.thumbSize) }

    /// Размер подстраивается под пропорции превью, а площадь остаётся примерно одинаковой
    private var boxSize: CGSize {
        let w0 = CGFloat(bucket)
        let area = w0 * w0 * 0.75
        let a = min(max(aspect, 0.4), 2.5)
        return CGSize(width: (area * a).squareRoot().rounded(), height: (area / a).squareRoot().rounded())
    }

    var body: some View {
        let size = boxSize
        ZStack {
            RoundedRectangle(cornerRadius: Metrics.rButton).fill(theme.field)
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size.width, height: size.height)
                    .clipShape(RoundedRectangle(cornerRadius: Metrics.rButton))
            } else {
                // Тихая заглушка вместо крутящегося индикатора: он перерисовывался бы при каждой прокрутке
                Image(systemName: item.kind == .video ? "film" : "photo")
                    .font(.system(size: 22))
                    .foregroundColor(theme.secondary.opacity(0.45))
            }
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { state.openEditor(item) }   // двойной клик: редактор на всё окно
        .help(settings.t("tipOpenEditor"))
        .onAppear {
            if image == nil, let c = ThumbnailLoader.shared.cached(item.url, width: bucket) { apply(c) }
        }
        // Загрузка стартует, когда карточка появилась на экране, и отменяется при прокрутке мимо
        .task(id: bucket) {
            if let c = ThumbnailLoader.shared.cached(item.url, width: bucket) {
                apply(c)
            } else {
                try? await Task.sleep(nanoseconds: 30_000_000)   // небольшая задержка при быстрой прокрутке
                if Task.isCancelled { return }
                if let img = await ThumbnailLoader.shared.load(item.url, width: bucket, fitting: true) {
                    apply(img)
                }
            }
            if Task.isCancelled { return }
            prefetchNext()
        }
        .onDisappear { image = nil }   // экономим память: картинка остаётся только в NSCache
    }

    private func apply(_ img: NSImage) {
        image = img
        let a = img.size.width / max(img.size.height, 1)
        if a > 0 {
            item.aspect = a
            if abs(a - aspect) > 0.001 { aspect = a }
        }
    }

    /// Заранее готовим превью следующих файлов, чтобы прокрутка не ждала загрузку
    private func prefetchNext() {
        let list = state.visibleItems
        guard let idx = list.firstIndex(where: { $0 === item }) else { return }
        let next = list.dropFirst(idx + 1).prefix(6).map { $0.url }
        ThumbnailLoader.shared.prefetch(Array(next), width: bucket)
    }
}

// MARK: - Облегчённые версии полей (для прокрутки)

/// Внешне и по размеру совпадает с SyncedTextField, но это простой текст
struct StaticField: View {
    let text: String
    let multiline: Bool
    let activate: () -> Void
    @Environment(\.theme) var theme

    var body: some View {
        Text(text.isEmpty ? " " : text)
            .font(.system(size: 14))
            .foregroundColor(theme.text)
            .lineLimit(multiline ? 4 : 1)
            .multilineTextAlignment(.leading)
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Metrics.rField).fill(theme.field))
            .contentShape(Rectangle())
            .onTapGesture(perform: activate)
    }
}

/// Блок ключевых слов без кнопок и перетаскивания: те же размеры, что у KeywordsEditor
struct StaticKeywords: View {
    @ObservedObject var item: MediaItem
    let activate: () -> Void
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        let k = CGFloat(settings.keywordScale)
        FlowLayout(spacing: 6 * k) {
            ForEach(Array(item.values.keywords.enumerated()), id: \.element) { index, kw in
                ChipBody(keyword: kw, index: index,
                         duplicate: Duplicates.flagged(item.values.keywords, limit: settings.limitDuplicates).contains(kw))
                    .allowsHitTesting(false)
            }
            Text(settings.t("addKeyword"))
                .font(.system(size: 13 * k))
                .foregroundColor(theme.secondary)
                .padding(.leading, 2)
                .frame(width: 160 * k, height: 24 * k, alignment: .leading)
        }
        .padding(8)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Metrics.rField).fill(theme.field))
        .contentShape(Rectangle())
        .onTapGesture(perform: activate)
    }
}

// MARK: - Текстовое поле, синхронизированное с моделью

struct SyncedTextField: View {
    @ObservedObject var item: MediaItem
    let keyPath: KeyPath<MetaValues, String>
    let multiline: Bool
    let commit: (String) -> Void
    @Environment(\.theme) var theme
    @State private var text: String

    init(item: MediaItem, keyPath: KeyPath<MetaValues, String>, multiline: Bool,
         commit: @escaping (String) -> Void) {
        self.item = item
        self.keyPath = keyPath
        self.multiline = multiline
        self.commit = commit
        _text = State(initialValue: item.values[keyPath: keyPath])
    }

    var body: some View {
        Group {
            if multiline {
                TextField("", text: $text, axis: .vertical).lineLimit(1...4)
            } else {
                TextField("", text: $text)
            }
        }
        .textFieldStyle(.plain)
        .font(.system(size: 14))
        .foregroundColor(theme.text)
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Metrics.rField).fill(theme.field))
        .onChange(of: text) { _, new in commit(new) }
        .onChange(of: item.values[keyPath: keyPath]) { _, new in
            if new != text { text = new }
        }
    }
}

// MARK: - Поле ввода нового ключевого слова (AppKit, чтобы Enter работал надёжно)

/// Поле само добавляет слова в карточку: Enter, Tab, запятая или «;» создают блок.
struct KeywordInput: NSViewRepresentable {
    let placeholder: String
    let textColor: Color
    let placeholderColor: Color
    var fontSize: CGFloat = 13
    /// Слово готово (Enter, Tab, запятая, «;»)
    let onAdd: (String) -> Void
    /// Enter в пустом поле
    var onEmptyReturn: (() -> Void)? = nil

    func makeNSView(context: Context) -> NSTextField {
        let f = NSTextField()
        f.isBordered = false
        f.drawsBackground = false
        f.focusRingType = .none
        f.isEditable = true
        f.isSelectable = true
        f.font = .systemFont(ofSize: fontSize)
        f.lineBreakMode = .byClipping
        (f.cell as? NSTextFieldCell)?.isScrollable = true
        f.delegate = context.coordinator
        return f
    }

    func updateNSView(_ f: NSTextField, context: Context) {
        context.coordinator.parent = self
        f.textColor = NSColor(textColor)
        f.placeholderAttributedString = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: NSColor(placeholderColor), .font: NSFont.systemFont(ofSize: fontSize)])
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: KeywordInput
        init(_ p: KeywordInput) { parent = p }

        private func add(_ text: String) {
            let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { return }
            parent.onAdd(t)
        }

        /// Добавляет текст из поля и очищает его
        private func commit(_ field: NSTextField) {
            add(field.stringValue)
            field.stringValue = ""
            if let editor = field.currentEditor() { editor.string = "" }
        }

        func controlTextDidBeginEditing(_ obj: Notification) {
            guard let f = obj.object as? NSTextField else { return }
            (f.currentEditor() as? NSTextView)?.isContinuousSpellCheckingEnabled =
                UserDefaults.standard.object(forKey: "spellCheck") as? Bool ?? true
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let f = obj.object as? NSTextField else { return }
            let s = f.stringValue
            guard s.contains(",") || s.contains(";") else { return }
            let endsWithSeparator = s.last.map { ",;".contains($0) } ?? false
            var parts = s.split(whereSeparator: { ",;".contains($0) }).map(String.init)
            let rest = endsWithSeparator ? "" : (parts.popLast() ?? "")
            add(parts.joined(separator: ","))
            f.stringValue = rest
            if let editor = f.currentEditor() {
                editor.string = rest
                editor.selectedRange = NSRange(location: (rest as NSString).length, length: 0)
            }
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
            guard let f = control as? NSTextField else { return false }
            switch sel {
            case #selector(NSResponder.insertNewline(_:)),
                 #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)),
                 #selector(NSResponder.insertLineBreak(_:)):
                if f.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    parent.onEmptyReturn?()
                } else {
                    commit(f)
                }
                return true
            case #selector(NSResponder.insertTab(_:)):
                commit(f)          // Tab тоже добавляет слово и переводит фокус дальше
                return false
            default:
                return false
            }
        }
    }
}

// MARK: - Ключевые слова

struct KeywordsEditor: View {
    @ObservedObject var item: MediaItem
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        let k = CGFloat(settings.keywordScale)
        FlowLayout(spacing: 6 * k) {
            ForEach(Array(item.values.keywords.enumerated()), id: \.element) { index, kw in
                KeywordChip(keyword: kw, index: index, item: item)
            }
            KeywordInput(placeholder: settings.t("addKeyword"),
                         textColor: theme.text,
                         placeholderColor: theme.secondary,
                         fontSize: 13 * k,
                         onAdd: { word in state.addKeywords(word, to: item) })
                .frame(width: 160 * k, height: 24 * k)
        }
        .padding(8)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Metrics.rField).fill(theme.field))
        .onDrop(of: [.plainText], delegate: EndDropDelegate(item: item, state: state))
    }
}

struct KeywordChip: View {
    let keyword: String
    let index: Int
    @ObservedObject var item: MediaItem
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        ChipBody(keyword: keyword, index: index,
                 duplicate: Duplicates.flagged(item.values.keywords, limit: settings.limitDuplicates).contains(keyword)) { state.removeKeyword(keyword, from: item) }
        .onDrag {
            state.draggingToolbar = nil
            state.draggingKeyword = (item, keyword)
            return NSItemProvider(object: keyword as NSString)
        }
        .onDrop(of: [.plainText], delegate: ChipDropDelegate(keyword: keyword, item: item, state: state))
    }
}

// MARK: - Перетаскивание блоков

struct ChipDropDelegate: DropDelegate {
    let keyword: String
    let item: MediaItem
    let state: AppState

    func validateDrop(info: DropInfo) -> Bool {
        MainActor.assumeIsolated { state.draggingKeyword?.item === item }
    }

    func dropEntered(info: DropInfo) {
        MainActor.assumeIsolated {
            guard let d = state.draggingKeyword, d.item === item, d.keyword != keyword else { return }
            withAnimation(.easeInOut(duration: 0.15)) {
                state.moveKeyword(d.keyword, onto: keyword, in: item)
            }
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        MainActor.assumeIsolated {
            state.draggingKeyword = nil
            return true
        }
    }
}

/// Бросили на пустое место поля — слово уходит в конец.
struct EndDropDelegate: DropDelegate {
    let item: MediaItem
    let state: AppState

    func validateDrop(info: DropInfo) -> Bool {
        MainActor.assumeIsolated { state.draggingKeyword?.item === item }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        MainActor.assumeIsolated {
            if let d = state.draggingKeyword, d.item === item {
                withAnimation(.easeInOut(duration: 0.15)) { state.moveKeywordToEnd(d.keyword, in: item) }
            }
            state.draggingKeyword = nil
            return true
        }
    }
}

/// Блок слова: номер (по настройке) | слово | крестик
struct ChipBody: View {
    let keyword: String
    let index: Int
    var duplicate = false
    var onRemove: (() -> Void)? = nil
    @AppStorage("showKeywordNumbers") private var numbers = true
    @AppStorage("spellCheck") private var spell = true
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        let k = CGFloat(settings.keywordScale)
        HStack(spacing: 0) {
            if numbers {
                Text("\(index + 1)")
                    .font(.system(size: 10 * k, weight: .semibold).monospacedDigit())
                    .padding(.horizontal, 5 * k)
                    .frame(maxHeight: .infinity)
                    .background(Color.black.opacity(theme.isDark ? 0.3 : 0.12))
            }
            Text(keyword)
                .font(.system(size: 13 * k))
                .underline(spell && Spell.wrong(keyword), pattern: .dot, color: .red)
                .padding(.horizontal, 7 * k)
            Button { onRemove?() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9 * k, weight: .heavy))
                    .frame(width: 19 * k)
                    .frame(maxHeight: .infinity)
                    .background(theme.isDark ? Color.white.opacity(0.16) : Color.gray.opacity(0.35))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(settings.t("tipRemoveKeyword"))
        }
        .foregroundColor(theme.text)
        .frame(height: 26 * k)
        .overlay(RoundedRectangle(cornerRadius: Metrics.rButtonCompact).stroke(Theme.bad, lineWidth: duplicate ? 2 : 0))
        .background(duplicate ? Theme.bad.opacity(0.45) : index < 10 ? Theme.coral.opacity(theme.isDark ? 0.45 : 0.45) : (theme.isDark ? Color.white.opacity(0.12) : theme.chip))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.rButtonCompact))
    }
}
