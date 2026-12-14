import SwiftUI
import AppKit

/// Редактор файла на всё окно: большое превью, три поля и кнопки навигации.
/// Это не отдельное окно, а слой поверх содержимого окна программы (перекрывает сайдбар и панели).
struct EditorView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @State private var image: NSImage?

    var body: some View {
        Group {
            if let item = state.editorItem {
                content(item)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.window)
        .contentShape(Rectangle())
        .foregroundColor(theme.text)
    }

    @ViewBuilder
    private func content(_ item: MediaItem) -> some View {
        VStack(spacing: 0) {
            // Имя файла и позиция в папке
            HStack {
                Text(item.url.lastPathComponent)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Text("\(state.editorIndex + 1) / \(state.editorItems.count)")
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundColor(theme.accent)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(theme.accent.opacity(theme.isDark ? 0.20 : 0.16))

            // Большое превью
            ZStack {
                theme.card
                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                        .padding(12)
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .frame(minHeight: 160)

            Divider().overlay(theme.border.opacity(0.6))

            // Поля метаданных
            EditorFields(item: item)
                .id(item.id)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .frame(maxWidth: 980)
                .frame(maxWidth: .infinity)

            Divider().overlay(theme.border.opacity(0.6))

            // Кнопки: стрелка влево, по центру «Сохранить» и «Отмена», стрелка вправо
            ZStack {
                HStack(spacing: 12) {
                    Button { state.editorSave() } label: {
                        HStack(spacing: 8) {
                            Text(settings.t("save")).font(.system(size: 14, weight: .semibold))
                            // Индикатор несохранённых изменений, как в обычном режиме
                            if state.editorDirtyCount > 0 {
                                Text("\(state.editorDirtyCount)")
                                    .font(.system(size: 11, weight: .bold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(Theme.warn)
                                    .foregroundColor(.black)
                                    .clipShape(Capsule())
                            }
                        }
                        .frame(minWidth: 90)
                    }
                    .buttonStyle(AccentButtonStyle())
                    .keyboardShortcut(.return, modifiers: .command)
                    .help(settings.t("tipEditorSave"))

                    Button { state.editorCancel() } label: {
                        Text(settings.t("cancel")).font(.system(size: 14, weight: .medium))
                            .frame(minWidth: 90)
                    }
                    .buttonStyle(BarButtonStyle())
                    .keyboardShortcut(.cancelAction)
                    .help(settings.t("tipEditorCancel"))
                }

                HStack {
                    Button { state.editorStep(-1) } label: {
                        Image(systemName: "chevron.left").font(.system(size: 20, weight: .semibold))
                            .frame(width: 30, height: 24)
                    }
                    .buttonStyle(BarButtonStyle())
                    .keyboardShortcut(.leftArrow, modifiers: .command)
                    .help(settings.t("tipPrev"))

                    Spacer()

                    Button { state.editorStep(1) } label: {
                        Image(systemName: "chevron.right").font(.system(size: 20, weight: .semibold))
                            .frame(width: 30, height: 24)
                    }
                    .buttonStyle(BarButtonStyle())
                    .keyboardShortcut(.rightArrow, modifiers: .command)
                    .help(settings.t("tipNext"))
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .task(id: item.id) { await loadPreview(item) }
    }

    private func loadPreview(_ item: MediaItem) async {
        let big = 1600
        // Пока грузится большое превью, показываем то, что уже есть в кэше
        image = ThumbnailLoader.shared.cached(item.url, width: big)
            ?? ThumbnailLoader.shared.cached(item.url, width: Int(settings.thumbSize))
        let loaded = await ThumbnailLoader.shared.load(item.url, width: big)
        if Task.isCancelled { return }
        if let loaded { image = loaded }

        // Заранее грузим соседние фото, чтобы листание было быстрым
        let n = state.editorItems.count
        if n > 1 {
            for delta in [1, -1] {
                let neighbor = state.editorItems[(state.editorIndex + delta + n) % n]
                _ = await ThumbnailLoader.shared.load(neighbor.url, width: big)
                if Task.isCancelled { return }
            }
        }
    }
}

struct EditorFields: View {
    @ObservedObject var item: MediaItem
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    private var titleColor: Color { item.values.title.count > settings.limitTitle ? Theme.bad : Theme.good }
    private var descColor: Color { item.values.description.count > settings.limitDescription ? Theme.bad : Theme.good }
    private var kwCount: Int { item.values.keywords.count }
    private var kwColor: Color { kwCount > settings.limitKeywords ? Theme.bad : theme.secondary }

    var body: some View {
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

            FieldHeader(title: settings.t("keywords"), count: kwCount,
                        limit: settings.limitKeywords, color: kwColor,
                        hasValue: kwCount > 0) {
                state.clearField(.keywords, of: item)
            }
            KeywordsEditor(item: item)
        }
    }
}

struct AccentButtonStyle: ButtonStyle {
    @Environment(\.theme) var theme
    @Environment(\.isEnabled) var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(theme.accent.opacity(configuration.isPressed ? 0.7 : 1))
            .foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .opacity(isEnabled ? 1 : 0.4)
    }
}
