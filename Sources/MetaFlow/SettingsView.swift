import SwiftUI
import AppKit

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings

    var body: some View {
        // Окно настроек (системная сцена Settings): высота подстраивается под каждую вкладку
        TabView {
            AppearanceTab()
                .frame(minHeight: 550)
                .fixedSize(horizontal: false, vertical: true)
                .tabItem { Label(settings.t("tabAppearance"), systemImage: "paintbrush") }
            CopyrightTab()
                .frame(minHeight: 190)
                .fixedSize(horizontal: false, vertical: true)
                .tabItem { Label(settings.t("tabCopyright"), systemImage: "c.circle") }
            MenuTab()
                .fixedSize(horizontal: false, vertical: true)
                .tabItem { Label(settings.t("tabMenu"), systemImage: "contextualmenu.and.cursorarrow") }
            LimitsTab()
                .frame(height: 300)
                .tabItem { Label(settings.t("tabLimits"), systemImage: "textformat.123") }
        }
        .frame(width: 600)
    }
}

// MARK: - Оформление

struct AppearanceTab: View {
    @AppStorage("showKeywordNumbers") private var numbers = true
    @AppStorage("spellCheck") private var spell = true
    @AppStorage("highlightTop10") private var top10 = true
    @AppStorage("highlightDups") private var dups = true
    @EnvironmentObject var settings: AppSettings
    private let columns = [GridItem(.adaptive(minimum: 130), spacing: 12)]

    /// Строка: иконка, подпись, ползунок на всё оставшееся место, значение
    private func sliderRow<S: View, V: View>(icon: String, title: String,
                                             @ViewBuilder slider: () -> S,
                                             @ViewBuilder value: () -> V) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .frame(width: 20)
            Text(title)
                .lineLimit(1)
                .fixedSize()
            Spacer(minLength: 0)
            slider()
                .frame(width: 206)   // одна длина на любом языке
            value()
                .monospacedDigit()
                .frame(minWidth: 54, alignment: .trailing)
        }
    }

    var body: some View {
        Form {
            Section {
                Picker(settings.t("settingsLanguage"), selection: $settings.language) {
                    ForEach(AppLanguage.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }

            Section(settings.t("settingsTheme")) {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(Theme.all) { t in
                        ThemeSwatch(theme: t, selected: t.id == settings.themeID,
                                    name: t.name(settings.language)) {
                            settings.themeID = t.id
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            Section {
                // Подпись занимает ровно столько места, сколько нужно; всё остальное — ползунок
                VStack(spacing: 12) {
                    sliderRow(icon: "photo", title: settings.t("settingsThumb")) {
                        TickSlider(value: $settings.thumbSize, range: 100...320, step: 20)
                    } value: {
                        Text("\(Int(settings.thumbSize)) px")
                    }
                    sliderRow(icon: "textformat.size", title: settings.t("settingsKeywordSize")) {
                        TickSlider(value: $settings.keywordScale, range: 0.8...1.6, step: 0.1)
                    } value: {
                        Text("\(Int((settings.keywordScale * 100).rounded()))%")
                    }
                }
                .padding(.vertical, 2)
            }
            Toggle(settings.t("kwNumbers"), isOn: $numbers)
            Toggle(isOn: $top10) {
                HStack(spacing: 10) {
                    ColorSwatchButton(title: settings.t("kwTop10"), key: "colorTop10", fallback: KWColors.top10)
                    Text(settings.t("kwTop10"))
                }
            }
            Toggle(isOn: $spell) {
                HStack(spacing: 10) {
                    ColorSwatchButton(title: settings.t("spellCheck"), key: "colorSpell", fallback: KWColors.spell)
                    Text(settings.t("spellCheck"))
                }
            }
            Toggle(isOn: $dups) {
                HStack(spacing: 10) {
                    ColorSwatchButton(title: settings.t("kwDups"), key: "colorDup", fallback: KWColors.dup)
                    Text(settings.t("kwDups"))
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
    }
}

struct TickSlider: NSViewRepresentable {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double

    func makeNSView(context: Context) -> NSSlider {
        let s = NSSlider(value: value, minValue: range.lowerBound, maxValue: range.upperBound,
                         target: context.coordinator, action: #selector(Coordinator.changed(_:)))
        s.numberOfTickMarks = Int(((range.upperBound - range.lowerBound) / step).rounded()) + 1
        s.allowsTickMarkValuesOnly = true
        s.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return s
    }
    func updateNSView(_ s: NSSlider, context: Context) {
        context.coordinator.parent = self
        s.doubleValue = value
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject {
        var parent: TickSlider
        init(_ p: TickSlider) { parent = p }
        @MainActor @objc func changed(_ s: NSSlider) { parent.value = s.doubleValue }
    }
}

// MARK: - Copyright

struct CopyrightTab: View {
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @State private var draft = ""
    @State private var showHint = false
    @State private var hintID = 0
    @FocusState private var focused: Bool

    /// Пробел первым символом не вводится: сразу удаляется (в том числе при вставке), показывается подсказка
    private func sanitize(_ new: String) {
        let stripped = String(new.drop(while: { $0.isWhitespace }))
        if stripped != new {
            draft = stripped
            flashHint()
        }
        if settings.copyrightText != stripped { settings.copyrightText = stripped }   // сохраняется сразу, без Enter
    }

    private func flashHint() {
        hintID += 1
        showHint = true
        let id = hintID
        Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if hintID == id { showHint = false }
        }
    }

    private var trimmed: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        Form {
            Section {
                Toggle(settings.t("settingsCopyrightToggle"), isOn: $settings.copyrightEnabled)
                    .toggleStyle(.switch)
                VStack(alignment: .leading, spacing: 8) {
                    // Поле на всю ширину группы; рамка рисуется на самом поле и повторяет его скругление
                    TextField("", text: $draft, prompt: Text(settings.t("settingsCopyrightPlaceholder")))
                        .labelsHidden()
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .focused($focused)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: Metrics.rField, style: .continuous).fill(theme.field))
                        .overlay(
                            RoundedRectangle(cornerRadius: Metrics.rField, style: .continuous)
                                .stroke(showHint ? Theme.bad : (focused ? theme.accent : theme.border),
                                        lineWidth: showHint || focused ? 1.5 : 1)
                        )
                        .disabled(!settings.copyrightEnabled)
                        .opacity(settings.copyrightEnabled ? 1 : 0.5)
                    if settings.copyrightEnabled {
                        // Итог: что именно будет записано в файлы
                        if showHint {
                            Label(settings.t("copyrightLeadingSpace"), systemImage: "exclamationmark.triangle.fill")
                                .foregroundColor(Theme.bad)
                        } else if trimmed.isEmpty {
                            Label(settings.t("copyrightEmpty"), systemImage: "exclamationmark.triangle.fill")
                                .foregroundColor(Theme.warn)
                        } else {
                            Label(settings.t("copyrightSet") + " " + trimmed, systemImage: "checkmark.circle.fill")
                                .foregroundColor(Theme.good)
                        }
                    }
                }
                .font(.system(size: 12))
                .animation(.easeOut(duration: 0.15), value: showHint)
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .onAppear { draft = String(settings.copyrightText.drop(while: { $0.isWhitespace })) }
        .onChange(of: draft) { _, new in sanitize(new) }
        .onChange(of: settings.copyrightText) { _, new in if new != draft { draft = new } }
    }
}

// MARK: - Лимиты

struct LimitsTab: View {
    @EnvironmentObject var settings: AppSettings

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    limitRow(settings.t("title"), $settings.limitTitle, "tipLimitTitle")
                    limitRow(settings.t("description"), $settings.limitDescription, "tipLimitDescription")
                    limitRow(settings.t("keywords"), $settings.limitKeywords, "tipLimitKeywords")
                    limitRow(settings.t("duplicates"), $settings.limitDuplicates, "tipLimitDuplicates")
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)

            HStack {
                Spacer()
                Button(settings.t("resetLimits")) { settings.resetLimits(); settings.limitDuplicates = 4 }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 14)
        }
    }

    private func limitRow(_ label: String, _ value: Binding<Int>, _ tip: String) -> some View {
        LabeledContent(label) {
            HStack(spacing: 8) {
                TextField("", value: value, format: .number)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 64)
                Stepper("", value: value, in: 1...9999)
                    .labelsHidden()
            }
        }
        .help(settings.t(tip))
    }
}

// MARK: - Образец темы

struct ThemeSwatch: View {
    let theme: Theme
    let selected: Bool
    let name: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6).fill(theme.window)
                    HStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 3).fill(theme.sidebar).frame(width: 22)
                        VStack(spacing: 3) {
                            RoundedRectangle(cornerRadius: 3).fill(theme.card)
                            RoundedRectangle(cornerRadius: 3).fill(theme.card)
                        }
                        .overlay(alignment: .topLeading) {
                            Capsule().fill(theme.accent).frame(width: 18, height: 4).padding(5)
                        }
                    }
                    .padding(5)
                }
                .frame(height: 54)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(selected ? Color.accentColor : Color.gray.opacity(0.35),
                                lineWidth: selected ? 2.5 : 1)
                )
                Text(name).font(.caption)
            }
        }
        .buttonStyle(.plain)
        .help(name)
    }
}
