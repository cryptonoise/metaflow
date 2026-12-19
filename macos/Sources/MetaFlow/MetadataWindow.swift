import SwiftUI

/// Окно «Показать все метаданные»: полный список полей файла, как у команды `exiftool файл`,
/// но в виде таблицы. Слева от названия каждого поля — значок «?» с подробной подсказкой.
struct MetadataWindowView: View {
    let item: MediaItem
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @State private var rows: [MetaRow] = []
    @State private var loading = true
    @State private var error: String?
    @State private var copied = false

    /// Ширина первого столбца по самому длинному названию поля
    private var nameWidth: CGFloat {
        let w = rows.map { max(textWidth($0.name, weight: .medium), textWidth($0.group, size: 10)) }.max() ?? 140
        return min(380, max(110, w + 6))
    }

    /// Копирует все метаданные в буфер обмена: по строке на поле, в виде «[Группа] Поле : Значение»
    private func copyAll() {
        let text = rows.map { "[\($0.group)] \($0.name) : \($0.value)" }.joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copied = true
        Task {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            copied = false
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Заголовки столбцов (у столбца со значком «?» заголовка нет)
            HStack(spacing: 10) {
                Color.clear.frame(width: 18, height: 1)
                Text(settings.t("mdFieldName"))
                    .frame(width: nameWidth, alignment: .leading)
                Text(settings.t("mdValue"))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(theme.secondary)
            .padding(.horizontal, 12)

            ZStack {
                if loading {
                    VStack(spacing: 10) {
                        ProgressView()
                        Text(settings.t("mdLoading")).foregroundColor(theme.secondary)
                    }
                } else if let error {
                    Text(error).foregroundColor(Theme.warn).padding()
                } else if rows.isEmpty {
                    Text(settings.t("mdEmpty")).foregroundColor(theme.secondary)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                                MetadataRowView(row: row, nameWidth: nameWidth)
                                    .background(index % 2 == 0 ? Color.clear : theme.field.opacity(0.35))
                            }
                        }
                    }
                }
            }
            .frame(width: 860, height: 470)
            .background(RoundedRectangle(cornerRadius: Metrics.rSmallCard).fill(theme.field.opacity(0.5)))
            .clipShape(RoundedRectangle(cornerRadius: Metrics.rSmallCard))
            .overlay(RoundedRectangle(cornerRadius: Metrics.rSmallCard).stroke(theme.border, lineWidth: 1))

            HStack {
                Button { copyAll() } label: {
                    Label(copied ? settings.t("mdCopied") : settings.t("mdCopyAll"),
                          systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(DialogButtonStyle())
                .disabled(rows.isEmpty)
                Spacer()
                Button { state.metadataItem = nil } label: { Text(settings.t("mdClose")) }
                    .buttonStyle(DialogButtonStyle(primary: true))
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(18)
        .task(id: item.id) {
            loading = true
            error = nil
            do { rows = try await ExifToolService.readAll(url: item.url) }
            catch let e { error = e.localizedDescription }
            loading = false
        }
    }
}

private struct MetadataRowView: View {
    let row: MetaRow
    let nameWidth: CGFloat
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            MetaHelpButton(row: row)

            VStack(alignment: .leading, spacing: 1) {
                Text(row.name)
                    .font(.system(size: 13, weight: .medium))
                    .fixedSize(horizontal: false, vertical: true)
                Text(row.group)
                    .font(.system(size: 10))
                    .foregroundColor(theme.secondary)
            }
            .frame(width: nameWidth, alignment: .leading)

            Text(row.value)
                .font(.system(size: 13))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
    }
}

/// Значок «?» с подробной подсказкой о поле: в окне «Показать все метаданные» и в таблице редактора
struct MetaHelpButton: View {
    let row: MetaRow
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @State private var showHelp = false

    var body: some View {
        Button { showHelp.toggle() } label: {
            Image(systemName: "questionmark.circle")
                .font(.system(size: 14))
                .frame(width: 18, height: 18)
        }
        .buttonStyle(SoftButtonStyle())
        .foregroundColor(theme.accent)
        .popover(isPresented: $showHelp, arrowEdge: .trailing) { help }
    }

    /// Подсказка: узкая колонка, чтобы текст читался удобно и подсказка не была слишком широкой или высокой
    private var help: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(row.name)
                .font(.system(size: 13, weight: .semibold))
            Text(MetadataInfo.describe(name: row.name, group: row.group))
                .font(.system(size: 12))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            Divider()
            Text("\(settings.t("mdGroup")) \(row.group): \(MetadataInfo.describeGroup(row.group))")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .lineSpacing(1)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(width: 300, alignment: .leading)
    }
}
