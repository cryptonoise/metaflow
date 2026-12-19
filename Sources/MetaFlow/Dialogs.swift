import SwiftUI
import AppKit

// MARK: - Перетаскиваемое всплывающее окно

/// Затемнение окна и панель, которую можно двигать мышкой за верхнюю полосу.
struct ModalLayer<Content: View>: View {
    let title: String
    let content: Content
    @Environment(\.theme) var theme
    @State private var offset = CGSize.zero
    @State private var base = CGSize.zero

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.25)
                .contentShape(Rectangle())

            VStack(spacing: 0) {
                // Полоса перетаскивания
                HStack(spacing: 8) {
                    Image(systemName: "line.3.horizontal")
                        .foregroundColor(theme.secondary)
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                    Spacer()
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(theme.headerColor)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 2, coordinateSpace: .global)
                        .onChanged { v in
                            offset = CGSize(width: base.width + v.translation.width,
                                            height: base.height + v.translation.height)
                        }
                        .onEnded { _ in base = offset }
                )

                Divider().overlay(theme.border)

                content
            }
            .clipShape(RoundedRectangle(cornerRadius: Metrics.rPanel, style: .continuous))
            .liquidGlass(cornerRadius: Metrics.rPanel, tint: 0.45)
            .fixedSize()          // окно по размеру содержимого, а не во всю ширину
            .offset(offset)
        }
        .foregroundColor(theme.text)
        .tint(theme.accent)
    }
}

// MARK: - Стили полей и кнопок для окон

extension View {
    /// Классический fieldset: заголовок разрывает серую рамку, без фона
    func fieldset(_ title: String, _ theme: Theme) -> some View {
        self
            .padding(.horizontal, 12).padding(.top, 16).padding(.bottom, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.rSmallCard)
                    .stroke(Color.gray.opacity(0.75), lineWidth: 1)
                    .mask {
                        Rectangle().overlay(alignment: .topLeading) {
                            Text(title).font(.system(size: 13, weight: .semibold))
                                .padding(.horizontal, 6).background(Color.black)
                                .offset(x: 10, y: -9)
                                .blendMode(.destinationOut)
                        }
                        .compositingGroup()
                    }
            }
            .overlay(alignment: .topLeading) {
                Text(title).font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 6)
                    .offset(x: 10, y: -9)
            }
            .padding(.top, 8)
    }

    /// Текстовое поле без скруглений
    func flatField(_ theme: Theme) -> some View {
        self
            .textFieldStyle(.plain)
            .font(.system(size: 14))
            .foregroundColor(theme.text)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Metrics.rField).fill(theme.field))
            .overlay(RoundedRectangle(cornerRadius: Metrics.rField).stroke(theme.border, lineWidth: 1))
    }
}

struct DialogButtonStyle: ButtonStyle {
    var primary = false
    var soft = false        // второстепенная кнопка с мягким акцентным фоном (отличается от «Отмены»)
    var compact = false     // узкая кнопка для маленьких окон и поповеров

    func makeBody(configuration: Configuration) -> some View {
        DialogButtonBody(configuration: configuration, primary: primary, soft: soft, compact: compact)
    }
}

private struct DialogButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let primary: Bool
    let soft: Bool
    let compact: Bool
    @Environment(\.theme) var theme
    @Environment(\.isEnabled) var isEnabled
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var hovering = false

    private var fill: Color {
        if primary {
            return theme.accent.opacity(configuration.isPressed ? 0.7 : (hovering ? 0.88 : 1))
        }
        if configuration.isPressed { return theme.accent.opacity(0.35) }
        if soft { return theme.accent.opacity(hovering ? 0.28 : 0.18) }
        return hovering ? theme.accent.opacity(0.16) : theme.field
    }

    var body: some View {
        configuration.label
            .font(.system(size: 14, weight: primary ? .semibold : .medium))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, compact ? 14 : 20)
            .padding(.vertical, 8)
            .frame(minWidth: compact ? 0 : 110)
            .background(fill)
            .foregroundColor(primary ? .white : theme.text)
            .overlay {
                if !primary {
                    RoundedRectangle(cornerRadius: Metrics.rButton)
                        .stroke(hovering && isEnabled ? theme.accent.opacity(0.6) : theme.border, lineWidth: 1)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Metrics.rButton))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(isEnabled ? 1 : 0.4)
            .onHover { hovering = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovering)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

// MARK: - Найти и заменить

struct FindReplaceView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    @State private var find = ""
    @State private var replacement = ""
    @State private var inTitles = true
    @State private var inDescriptions = true
    @State private var inKeywords = true
    @State private var matchCase = false
    @State private var wholeWords = true

    private var canRun: Bool {
        !find.isEmpty && (inTitles || inDescriptions || inKeywords)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(settings.t("findLabel")).font(.system(size: 14, weight: .semibold))
                TextField("", text: $find)
                    .flatField(theme)
                    .onSubmit { if canRun { run() } }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(settings.t("replaceLabel")).font(.system(size: 14, weight: .semibold))
                TextField("", text: $replacement)
                    .flatField(theme)
                    .onSubmit { if canRun { run() } }
            }

            VStack(alignment: .leading, spacing: 0) {
                checkRow(
                    (settings.t("scopeTitles"), $inTitles),
                    (settings.t("scopeDescriptions"), $inDescriptions),
                    (settings.t("scopeKeywords"), $inKeywords))
            }
            .fieldset(settings.t("searchScope"), theme)

            VStack(alignment: .leading, spacing: 0) {
                checkRow(
                    (settings.t("matchCase"), $matchCase),
                    (settings.t("wholeWords"), $wholeWords))
            }
            .fieldset(settings.t("options"), theme)

            Text(settings.t("replaceTarget", state.findReplaceTargetCount))
                .font(.system(size: 13))
                .foregroundColor(theme.secondary)

            HStack(spacing: 12) {
                Spacer()
                Button { state.showFindReplace = false } label: { Text(settings.t("cancel")) }
                    .buttonStyle(DialogButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Button { run() } label: { Text(settings.t("findReplace")) }
                    .buttonStyle(DialogButtonStyle(primary: true))
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(!canRun)
            }
        }
        .toggleStyle(SquareCheckToggleStyle())
        .font(.system(size: 14))
        .padding(22)
        .frame(width: 580)   // шире, чтобы подписи галочек («Ключевые слова») не обрезались
    }

    /// Ряд галочек: всегда три равные колонки, чтобы галочки ровно стояли друг под другом
    private func checkRow(_ items: (String, Binding<Bool>)...) -> some View {
        HStack(alignment: .center, spacing: 12) {
            ForEach(0..<3, id: \.self) { i in
                Group {
                    if i < items.count {
                        Toggle(items[i].0, isOn: items[i].1)
                    } else {
                        Color.clear.frame(height: 1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minHeight: 24)
    }

    private func run() {
        let r = state.findReplace(find: find, replaceWith: replacement,
                                  inTitles: inTitles, inDescriptions: inDescriptions, inKeywords: inKeywords,
                                  matchCase: matchCase, wholeWords: wholeWords)
        state.flash(r.occurrences == 0
                    ? settings.t("nothingFound")
                    : settings.t("replaceResult", r.occurrences, r.files))
        state.showFindReplace = false
    }
}

// MARK: - Добавить в конец

struct AppendView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    @State private var title = ""
    @State private var description = ""
    @State private var keywords: [String] = []
    @State private var usePosition = false
    @State private var position = 1

    private var canRun: Bool {
        !title.isEmpty || !description.isEmpty || !keywords.isEmpty
    }

    /// Общее значение поля у всех выбранных файлов (nil — значения разные)
    private func common(_ keyPath: KeyPath<MetaValues, String>) -> String? {
        let values = state.selectedItems.map { $0.values[keyPath: keyPath] }
        guard let first = values.first, values.allSatisfy({ $0 == first }) else { return nil }
        return first
    }

    private var titlePlaceholder: String { common(\.title) ?? settings.t("mixedContent") }
    private var descriptionPlaceholder: String { common(\.description) ?? settings.t("mixedContent") }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // «Стопка» превью выбранных файлов
            HStack {
                Spacer()
                VStack(spacing: 8) {
                    PhotoStack(items: Array(state.selectedItems.prefix(6)))
                    Text(settings.t("appendSelected", state.selectedItems.count))
                        .font(.system(size: 14))
                        .foregroundColor(theme.secondary)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(settings.t("title")).font(.system(size: 14, weight: .semibold))
                TextField("", text: $title, prompt: Text(titlePlaceholder))
                    .flatField(theme)
                    .onSubmit { if canRun { run() } }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(settings.t("description")).font(.system(size: 14, weight: .semibold))
                TextField("", text: $description, prompt: Text(descriptionPlaceholder), axis: .vertical)
                    .lineLimit(1...3)
                    .flatField(theme)
                    .onSubmit { if canRun { run() } }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Text(settings.t("keywords")).font(.system(size: 14, weight: .semibold))
                    Spacer()
                    Toggle(settings.t("position"), isOn: $usePosition)
                        .toggleStyle(SquareCheckToggleStyle())
                    TextField("", value: $position, format: .number)
                        .multilineTextAlignment(.trailing)
                        .flatField(theme)
                        .frame(width: 64)
                        .disabled(!usePosition)
                        .opacity(usePosition ? 1 : 0.5)
                }
                AppendKeywordsField(keywords: $keywords) {
                    if canRun { run() }
                }
            }

            HStack(spacing: 12) {
                Spacer()
                Button { state.showAppend = false } label: { Text(settings.t("cancel")) }
                    .buttonStyle(DialogButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Button { run() } label: { Text(settings.t("apply")) }
                    .buttonStyle(DialogButtonStyle(primary: true))
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(!canRun)
            }
        }
        .font(.system(size: 14))
        .padding(22)
        .frame(width: 540)
    }

    private func run() {
        let n = state.appendToSelected(title: title, description: description,
                                       keywords: keywords,
                                       position: usePosition ? max(1, position) : nil)
        state.flash(settings.t("appendResult", n))
        state.showAppend = false
    }
}

/// Ключевые слова блоками, как в основном окне: слово + Enter или запятая — появляется блок.
/// Enter в пустом поле применяет изменения.
struct AppendKeywordsField: View {
    @Binding var keywords: [String]
    let onApply: () -> Void
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        FlowLayout(spacing: 7) {
            ForEach(keywords, id: \.self) { kw in
                HStack(spacing: 6) {
                    Text(kw).font(.system(size: 14))
                    Button {
                        keywords.removeAll { $0 == kw }
                    } label: {
                        Image(systemName: "xmark").font(.system(size: 10, weight: .heavy))
                    }
                    .buttonStyle(SoftButtonStyle())
                    .foregroundColor(theme.secondary)
                    .help(settings.t("tipRemoveKeyword"))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(theme.chip)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.rButtonCompact))
            }
            KeywordInput(placeholder: settings.t("addKeyword"),
                         textColor: theme.text,
                         placeholderColor: theme.secondary,
                         fontSize: 14,
                         onAdd: { add($0) },
                         onEmptyReturn: { onApply() })
                .frame(width: 190, height: 28)
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Metrics.rField).fill(theme.field))
        .overlay(RoundedRectangle(cornerRadius: Metrics.rField).stroke(theme.border, lineWidth: 1))
    }

    private func add(_ text: String) {
        let parts = text.split(whereSeparator: { ",;\n".contains($0) }).map(String.init)
        keywords = cleanKeywords(keywords + parts)
    }
}

// MARK: - Стопка фотографий (как колода карт)

struct PhotoStack: View {
    let items: [MediaItem]

    var body: some View {
        let n = items.count
        ZStack {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                let t = n > 1 ? Double(i) / Double(n - 1) : 0.5
                StackThumb(item: item)
                    .rotationEffect(.degrees(-12 + 24 * t))
                    .offset(x: (t - 0.5) * 40, y: abs(t - 0.5) * 10)
            }
        }
        .frame(width: 280, height: 170)
    }
}

struct StackThumb: View {
    let item: MediaItem
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6).fill(Color.gray.opacity(0.35))
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
            }
        }
        .frame(width: 144, height: 108)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(0.9), lineWidth: 3))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.black.opacity(0.18), lineWidth: 1))
        .task { image = await ThumbnailLoader.shared.load(item.url, width: 200) }
    }
}

// MARK: - Предупреждение о превышении лимитов при сохранении

struct LimitAlertView: View {
    let entries: [LimitViolation]
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(settings.t("limitAlertText", entries.count))
                .font(.system(size: 15))
                .fixedSize(horizontal: false, vertical: true)

            // Прокручиваемый список файлов с превышенными лимитами
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(entries) { e in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(e.name)
                                .font(.system(size: 14, weight: .semibold))
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer(minLength: 8)
                            Text(e.details)
                                .font(.system(size: 13))
                                .foregroundColor(Theme.bad)
                                .multilineTextAlignment(.trailing)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        Divider().overlay(theme.border.opacity(0.5))
                    }
                }
            }
            .frame(height: 260)
            .background(RoundedRectangle(cornerRadius: Metrics.rSmallCard).fill(theme.field))
            .clipShape(RoundedRectangle(cornerRadius: Metrics.rSmallCard))
            .overlay(RoundedRectangle(cornerRadius: Metrics.rSmallCard).stroke(theme.border, lineWidth: 1))

            HStack(spacing: 12) {
                Spacer()
                Button { state.dismissLimitAlert() } label: { Text(settings.t("cancel")) }
                    .buttonStyle(DialogButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Button { state.confirmLimitAlert() } label: { Text(settings.t("saveAnyway")) }
                    .buttonStyle(DialogButtonStyle(primary: true))
            }
        }
        .padding(22)
        .frame(width: 560)
    }
}
