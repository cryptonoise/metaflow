import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    private let columns = [GridItem(.adaptive(minimum: 130), spacing: 12)]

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

            Section(settings.t("settingsThumb")) {
                HStack {
                    Image(systemName: "photo").font(.system(size: 10))
                    Slider(value: $settings.thumbSize, in: 100...320, step: 20)
                    Image(systemName: "photo").font(.system(size: 18))
                    Text("\(Int(settings.thumbSize)) px")
                        .monospacedDigit()
                        .frame(width: 60, alignment: .trailing)
                }
                Text(settings.t("settingsThumbHint"))
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            Section {
                Toggle(settings.t("settingsCopyrightToggle"), isOn: $settings.copyrightEnabled)
                    .toggleStyle(.switch)
                TextField("", text: $settings.copyrightText,
                          prompt: Text(settings.t("settingsCopyrightPlaceholder")))
                    .disabled(!settings.copyrightEnabled)
            }
        }
        .formStyle(.grouped)
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
    }
}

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
