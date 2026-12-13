import SwiftUI
import UniformTypeIdentifiers
import AppKit

// MARK: - Карточка файла

struct MediaRowView: View {
    @ObservedObject var item: MediaItem
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    private var isSelected: Bool { state.selectedIDs.contains(item.id) }
    private var titleColor: Color { item.values.title.count > Limits.title ? Theme.bad : Theme.good }
    private var descColor: Color { item.values.description.count > Limits.description ? Theme.bad : Theme.good }
    private var kwCount: Int { item.values.keywords.count }
    private var kwColor: Color {
        kwCount > Limits.keywords ? Theme.bad : (kwCount == Limits.keywords ? Theme.warn : theme.secondary)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Заголовок карточки: галочка, имя файла, кнопка перезаписи
            HStack(spacing: 8) {
                Button { state.toggleSelection(item) } label: {
                    Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                        .font(.system(size: 16))
                        .foregroundColor(isSelected ? theme.accent : theme.secondary)
                }
                .buttonStyle(.plain)

                Text(item.url.lastPathComponent)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: 8)

                Button { state.rewrite(item) } label: {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 14))
                        .foregroundColor(theme.accent)
                }
                .buttonStyle(.plain)
                .disabled(state.isSaving)
                .help(settings.t("rewrite"))
            }

            HStack(alignment: .top, spacing: 16) {
                ThumbnailView(item: item)

                VStack(alignment: .leading, spacing: 10) {
                    FieldHeader(title: settings.t("title"), count: item.values.title.count,
                                limit: Limits.title, color: titleColor,
                                hasValue: !item.values.title.isEmpty) {
                        state.clearField(.title, of: item)
                    }
                    SyncedTextField(item: item, keyPath: \.title, multiline: false) {
                        state.setTitle($0, for: item)
                    }

                    FieldHeader(title: settings.t("description"), count: item.values.description.count,
                                limit: Limits.description, color: descColor,
                                hasValue: !item.values.description.isEmpty) {
                        state.clearField(.description, of: item)
                    }
                    SyncedTextField(item: item, keyPath: \.description, multiline: true) {
                        state.setDescription($0, for: item)
                    }

                    FieldHeader(title: settings.t("keywords"), count: kwCount,
                                limit: Limits.keywords, color: kwColor,
                                hasValue: kwCount > 0) {
                        state.clearField(.keywords, of: item)
                    }
                    KeywordsEditor(item: item)

                    if let e = item.saveError {
                        Text(e).font(.system(size: 12)).foregroundColor(Theme.bad)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.card)
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(item.isModified ? Theme.warn : theme.border)
                .frame(width: 4)
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .contentShape(Rectangle())
        .contextMenu {
            Button(settings.t("showInFinderMenu")) {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
            }
            Divider()
            Button(settings.t("copyMeta")) { state.copyMetadata(item) }
            Button(settings.t("pasteMeta")) { state.pasteMetadata(onto: item) }
                .disabled(state.metaClipboard == nil)
        }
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

// MARK: - Миниатюра

struct ThumbnailView: View {
    let item: MediaItem
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @State private var image: NSImage?

    private var bucket: Int { Int(settings.thumbSize) }

    var body: some View {
        let w = CGFloat(bucket)
        let h = w * 0.75
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 4).fill(theme.field)
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: w, height: h)
            } else {
                ProgressView().controlSize(.small)
                    .frame(width: w, height: h)
            }
            if item.kind == .video {
                Image(systemName: "video.fill")
                    .font(.system(size: 11))
                    .padding(5)
                    .background(.black.opacity(0.6))
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .padding(6)
            }
        }
        .frame(width: w, height: h)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        // Загрузка стартует, когда карточка появилась на экране, и отменяется при прокрутке мимо
        .task(id: bucket) {
            if let c = ThumbnailLoader.shared.cached(item.url, width: bucket) {
                image = c
                return
            }
            try? await Task.sleep(nanoseconds: 80_000_000)   // небольшая задержка при быстрой прокрутке
            if Task.isCancelled { return }
            image = await ThumbnailLoader.shared.load(item.url, width: bucket)
        }
        .onDisappear { image = nil }   // экономим память: картинка остаётся только в NSCache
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
        .background(theme.field)
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .onChange(of: text) { _, new in commit(new) }
        .onChange(of: item.values[keyPath: keyPath]) { _, new in
            if new != text { text = new }
        }
    }
}

// MARK: - Поле ввода нового ключевого слова (AppKit, чтобы Enter работал надёжно)

struct KeywordInput: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let textColor: Color
    let placeholderColor: Color
    let onSubmit: () -> Void

    func makeNSView(context: Context) -> NSTextField {
        let f = NSTextField()
        f.isBordered = false
        f.drawsBackground = false
        f.focusRingType = .none
        f.font = .systemFont(ofSize: 13)
        f.lineBreakMode = .byClipping
        (f.cell as? NSTextFieldCell)?.isScrollable = true
        f.delegate = context.coordinator
        return f
    }

    func updateNSView(_ f: NSTextField, context: Context) {
        context.coordinator.parent = self
        if f.stringValue != text { f.stringValue = text }
        f.textColor = NSColor(textColor)
        f.placeholderAttributedString = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: NSColor(placeholderColor), .font: NSFont.systemFont(ofSize: 13)])
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: KeywordInput
        init(_ p: KeywordInput) { parent = p }

        func controlTextDidChange(_ obj: Notification) {
            guard let f = obj.object as? NSTextField else { return }
            parent.text = f.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
            if sel == #selector(NSResponder.insertNewline(_:)) {
                parent.onSubmit()
                return true
            }
            return false
        }
    }
}

// MARK: - Ключевые слова

struct KeywordsEditor: View {
    @ObservedObject var item: MediaItem
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @State private var draft = ""

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(Array(item.values.keywords.enumerated()), id: \.element) { index, kw in
                KeywordChip(keyword: kw, index: index, item: item)
            }
            KeywordInput(text: $draft,
                         placeholder: settings.t("addKeyword"),
                         textColor: theme.text,
                         placeholderColor: theme.secondary) {
                commitDraft()
            }
            .frame(width: 160, height: 24)
            .onChange(of: draft) { _, new in
                // запятая / точка с запятой сразу создают блок(и)
                guard new.contains(",") || new.contains(";") else { return }
                let endsWithSeparator = new.last.map { ",;".contains($0) } ?? false
                if endsWithSeparator {
                    state.addKeywords(new, to: item)
                    draft = ""
                } else {
                    // вставили список «a, b, c» — последнее слово остаётся в поле
                    var parts = new.split(whereSeparator: { ",;".contains($0) }).map(String.init)
                    let last = parts.popLast() ?? ""
                    state.addKeywords(parts.joined(separator: ","), to: item)
                    draft = last
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(theme.field)
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .onDrop(of: [.plainText], delegate: EndDropDelegate(item: item, state: state))
    }

    private func commitDraft() {
        let t = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        state.addKeywords(t, to: item)
        draft = ""
    }
}

struct KeywordChip: View {
    let keyword: String
    let index: Int
    @ObservedObject var item: MediaItem
    @EnvironmentObject var state: AppState
    @Environment(\.theme) var theme

    private var background: Color {
        index < 10 ? Theme.coral.opacity(theme.isDark ? 0.32 : 0.45) : theme.chip   // первые 10 — коралловые
    }

    var body: some View {
        HStack(spacing: 5) {
            Text(keyword)
                .font(.system(size: 13))
                .foregroundColor(theme.text)
            Button {
                state.removeKeyword(keyword, from: item)
            } label: {
                Image(systemName: "xmark").font(.system(size: 9, weight: .heavy))
            }
            .buttonStyle(.plain)
            .foregroundColor(theme.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(background)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .onDrag {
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
