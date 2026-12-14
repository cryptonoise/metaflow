import SwiftUI
import AppKit

// MARK: - Найти и заменить

struct FindReplaceView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @Environment(\.dismiss) var dismiss

    @State private var find = ""
    @State private var replacement = ""
    @State private var inTitles = true
    @State private var inDescriptions = true
    @State private var inKeywords = true
    @State private var matchCase = true
    @State private var wholeWords = true

    private var canRun: Bool {
        !find.isEmpty && (inTitles || inDescriptions || inKeywords)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(settings.t("findReplace"))
                .font(.system(size: 17, weight: .semibold))

            VStack(alignment: .leading, spacing: 4) {
                Text(settings.t("findLabel")).font(.system(size: 12, weight: .medium))
                TextField("", text: $find).textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(settings.t("replaceLabel")).font(.system(size: 12, weight: .medium))
                TextField("", text: $replacement).textFieldStyle(.roundedBorder)
            }

            GroupBox(label: Text(settings.t("searchScope")).font(.system(size: 12, weight: .medium))) {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle(settings.t("scopeTitles"), isOn: $inTitles)
                    Toggle(settings.t("scopeDescriptions"), isOn: $inDescriptions)
                    Toggle(settings.t("scopeKeywords"), isOn: $inKeywords)
                }
                .toggleStyle(.checkbox)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
            }

            VStack(alignment: .leading, spacing: 6) {
                Toggle(settings.t("matchCase"), isOn: $matchCase)
                Toggle(settings.t("wholeWords"), isOn: $wholeWords)
            }
            .toggleStyle(.checkbox)

            Text(settings.t("replaceTarget", state.findReplaceTargetCount))
                .font(.system(size: 12))
                .foregroundColor(theme.secondary)

            HStack {
                Spacer()
                Button(settings.t("cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(settings.t("findReplace")) { run() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canRun)
            }
        }
        .padding(20)
        .frame(width: 420)
        .background(theme.window)
        .foregroundColor(theme.text)
        .tint(theme.accent)
        .preferredColorScheme(theme.isDark ? .dark : .light)
    }

    private func run() {
        let r = state.findReplace(find: find, replaceWith: replacement,
                                  inTitles: inTitles, inDescriptions: inDescriptions, inKeywords: inKeywords,
                                  matchCase: matchCase, wholeWords: wholeWords)
        state.flash(r.occurrences == 0
                    ? settings.t("nothingFound")
                    : settings.t("replaceResult", r.occurrences, r.files))
        dismiss()
    }
}

// MARK: - Добавить в конец

struct AppendView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @Environment(\.dismiss) var dismiss

    @State private var title = ""
    @State private var description = ""
    @State private var keywords = ""
    @State private var usePosition = false
    @State private var position = 1

    private var canRun: Bool {
        !title.isEmpty || !description.isEmpty || !parsedKeywords.isEmpty
    }

    private var parsedKeywords: [String] {
        cleanKeywords(keywords.split(whereSeparator: { ",;\n".contains($0) }).map(String.init))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(settings.t("appendToEnd"))
                .font(.system(size: 17, weight: .semibold))

            // «Стопка» превью выбранных файлов
            HStack {
                Spacer()
                VStack(spacing: 6) {
                    PhotoStack(items: Array(state.selectedItems.prefix(6)))
                    Text(settings.t("appendSelected", state.selectedItems.count))
                        .font(.system(size: 12))
                        .foregroundColor(theme.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 4)

            Text(settings.t("appendHint"))
                .font(.system(size: 12))
                .foregroundColor(theme.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 4) {
                Text(settings.t("title")).font(.system(size: 12, weight: .semibold))
                TextField("", text: $title).textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(settings.t("description")).font(.system(size: 12, weight: .semibold))
                TextField("", text: $description, axis: .vertical)
                    .lineLimit(1...3)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(settings.t("keywords")).font(.system(size: 12, weight: .semibold))
                    Spacer()
                    Toggle(settings.t("position"), isOn: $usePosition)
                        .toggleStyle(.checkbox)
                    TextField("", value: $position, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 56)
                        .disabled(!usePosition)
                }
                TextField("", text: $keywords).textFieldStyle(.roundedBorder)
            }

            HStack {
                Spacer()
                Button(settings.t("cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(settings.t("apply")) { run() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canRun)
            }
        }
        .padding(20)
        .frame(width: 460)
        .background(theme.window)
        .foregroundColor(theme.text)
        .tint(theme.accent)
        .preferredColorScheme(theme.isDark ? .dark : .light)
    }

    private func run() {
        let n = state.appendToSelected(title: title, description: description,
                                       keywords: parsedKeywords,
                                       position: usePosition ? max(1, position) : nil)
        state.flash(settings.t("appendResult", n))
        dismiss()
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
                    .offset(x: (t - 0.5) * 34, y: abs(t - 0.5) * 8)
            }
        }
        .frame(width: 240, height: 160)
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
        .frame(width: 132, height: 99)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(0.9), lineWidth: 3))
        .shadow(color: .black.opacity(0.35), radius: 3, x: 0, y: 1)
        .task { image = await ThumbnailLoader.shared.load(item.url, width: 160) }
    }
}
