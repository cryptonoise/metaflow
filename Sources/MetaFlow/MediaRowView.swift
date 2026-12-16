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
                                    hasValue: !item.values.title.isEmpty) {
                            state.clearField(.title, of: item)
                        }
                        SyncedTextField(item: item, keyPath: \.title, multiline: false) {
                            state.setTitle($0, for: item)
                        }

                        FieldHeader(title: settings.t("description"), count: item.values.description.count,
                                    limit: settings.limitDescription, color: descColor,
                                    hasValue: !item.values.description.isEmpty) {
                            state.clearField(.description, of: item)
                        }
                        SyncedTextField(item: item, keyPath: \.description, multiline: true) {
                            state.setDescription($0, for: item)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }

                // Ключевые слова — во всю ширину карточки; подпись стоит слева вертикально (снизу вверх)
                HStack(alignment: .top, spacing: 8) {
                    VerticalFieldHeader(title: settings.t("keywords"), count: kwCount,
                                        limit: settings.limitKeywords, color: kwColor,
                                        hasValue: kwCount > 0) {
                        state.clearField(.keywords, of: item)
                    }
                    KeywordsEditor(item: item)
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
                Capsule()
                    .fill(Theme.warn)
                    .frame(width: 3)
                    .padding(.vertical, 12)
                    .padding(.leading, 4)
            }
        }
        .contentShape(Rectangle())
        .contextMenu {
            Button { state.openEditor(item) } label: {
                Label(settings.t("openEditor"), systemImage: "arrow.up.left.and.arrow.down.right")
            }
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
            } label: {
                Label(settings.t("showInFinderMenu"), systemImage: "folder")
            }
            Divider()
            Button { state.copyMetadata(item) } label: {
                Label(settings.t("copyMeta"), systemImage: "doc.on.doc")
            }
            Button { state.pasteMetadata(onto: item) } label: {
                Label(settings.t("pasteMeta"), systemImage: "doc.on.clipboard")
            }
            .disabled(state.metaClipboard == nil)
            if state.selected?.isLooseFiles == true {
                Divider()
                Button { state.removeFromList(item) } label: {
                    Label(settings.t("removeFromList"), systemImage: "minus.circle")
                }
            }
        }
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
            .buttonStyle(.plain)
            .help(settings.t("tipSelectFile"))

            Image(systemName: item.kind == .video ? "video" : "photo")
                .font(.system(size: 14))
                .foregroundColor(theme.secondary)
                .help(item.kind == .video ? settings.t("kindVideo") : settings.t("kindPhoto"))

            Text(item.url.lastPathComponent)
                .font(.system(size: 13, weight: .semibold))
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
            .buttonStyle(.plain)
            .disabled(state.isSaving)
            .help(settings.t("rewrite"))
        }
        .padding(.horizontal, Metrics.cardPadding)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.headerColor, in: headerShape)
        .background(isSelected ? theme.accent.opacity(theme.isDark ? 0.20 : 0.16) : Color.clear, in: headerShape)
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
    let onClear: () -> Void
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 12, weight: .semibold))
            if hasValue {
                Button(action: onClear) {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .foregroundColor(theme.secondary)
                .help(settings.t("clearField"))
            }
            Spacer()
            Text("\(count)")
                .font(.system(size: 12, weight: .bold).monospacedDigit())
                .foregroundColor(color)
            Text("/ \(limit)")
                .font(.system(size: 12).monospacedDigit())
                .foregroundColor(theme.secondary)
        }
    }
}

/// Размер подписи до поворота (нужен, чтобы повёрнутая подпись занимала правильное место)
struct VerticalLabelSizeKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) { value = nextValue() }
}

/// Подпись поля, повёрнутая на 90° (читается снизу вверх): название, кнопка очистки и счётчик
struct VerticalFieldHeader: View {
    let title: String
    let count: Int
    let limit: Int
    let color: Color
    let hasValue: Bool
    let onClear: () -> Void
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @State private var natural: CGSize = .zero

    var body: some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 12, weight: .semibold))
            if hasValue {
                Button(action: onClear) {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .foregroundColor(theme.secondary)
                .help(settings.t("clearField"))
            }
            Text("\(count)")
                .font(.system(size: 12, weight: .bold).monospacedDigit())
                .foregroundColor(color)
                .padding(.leading, 8)
            Text("/ \(limit)")
                .font(.system(size: 12).monospacedDigit())
                .foregroundColor(theme.secondary)
        }
        .fixedSize()
        .background(
            GeometryReader { g in
                Color.clear.preference(key: VerticalLabelSizeKey.self, value: g.size)
            }
        )
        .onPreferenceChange(VerticalLabelSizeKey.self) { natural = $0 }
        .rotationEffect(.degrees(-90))
        .frame(width: natural.height, height: natural.width)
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
                ProgressView().controlSize(.small)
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
        .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity, alignment: .topLeading)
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

    private var background: Color {
        index < 10 ? Theme.coral.opacity(theme.isDark ? 0.32 : 0.45) : theme.chip   // первые 10 — коралловые
    }

    var body: some View {
        let k = CGFloat(settings.keywordScale)
        HStack(spacing: 5 * k) {
            Text(keyword)
                .font(.system(size: 13 * k))
                .foregroundColor(theme.text)
            Button {
                state.removeKeyword(keyword, from: item)
            } label: {
                Image(systemName: "xmark").font(.system(size: 9 * k, weight: .heavy))
            }
            .buttonStyle(.plain)
            .foregroundColor(theme.secondary)
            .help(settings.t("tipRemoveKeyword"))
        }
        .padding(.horizontal, 8 * k)
        .padding(.vertical, 5 * k)
        .background(RoundedRectangle(cornerRadius: Metrics.rButtonCompact).fill(background))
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
