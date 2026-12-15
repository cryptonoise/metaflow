import SwiftUI
import UniformTypeIdentifiers
import AppKit

/// Размеры, по которым выравниваются галочки (панель быстрых инструментов и карточки)
enum Metrics {
    static let listPadding: CGFloat = 12
    static let cardPadding: CGFloat = 14
    static let checkboxFont: CGFloat = 16
    static let checkboxWidth: CGFloat = 18
}

struct ContentView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @AppStorage("sidebarWidth") private var sidebarWidth: Double = 250
    @State private var dropTargeted = false

    var body: some View {
        VStack(spacing: 0) {
            TopBar()
            Divider().overlay(theme.border.opacity(0.5))
            HStack(spacing: 0) {
                SidebarView()
                    .frame(width: sidebarWidth)
                SidebarDivider(width: $sidebarWidth)
                MainArea()
                    .frame(minWidth: 480)
            }
            Divider().overlay(theme.border.opacity(0.5))
            StatusBar()
        }
        .background(theme.window)
        .foregroundColor(theme.text)
        .tint(theme.accent)
        .preferredColorScheme(theme.isDark ? .dark : .light)
        .overlay {
            if dropTargeted {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(theme.accent, style: StrokeStyle(lineWidth: 3, dash: [8, 6]))
                    .padding(6)
                    .allowsHitTesting(false)
            }
        }
        .overlay {
            // Редактор файла: на всё окно, поверх сайдбара и панелей
            if state.editorActive {
                EditorView()
                    .transition(.opacity)
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $dropTargeted) { providers in
            state.handleDrop(providers)
        }
        .overlay {
            // Всплывающие окна: перетаскиваются мышкой за верхнюю полосу
            if state.showFindReplace {
                ModalLayer(title: settings.t("findReplace")) { FindReplaceView() }
            }
            if state.showAppend {
                ModalLayer(title: settings.t("appendToEnd")) { AppendView() }
            }
            if let violations = state.limitAlert {
                ModalLayer(title: settings.t("limitAlertTitle")) { LimitAlertView(entries: violations) }
            }
        }
        .overlay {
            // Долгие действия (дольше 2 секунд): большая анимация
            if let label = state.busyLabel {
                BusyOverlay(label: label, detail: state.busyDetail)
            }
        }
    }
}

// MARK: - Перетаскиваемый разделитель сайдбара

struct SidebarDivider: View {
    @Binding var width: Double
    @Environment(\.theme) var theme
    @State private var startWidth: Double?

    var body: some View {
        ZStack {
            Rectangle().fill(theme.border.opacity(0.7)).frame(width: 1)
            // «Ручка» со стрелками влево-вправо: подсказывает, что ширину можно менять
            Image(systemName: "arrow.left.and.right")
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(theme.secondary)
                .frame(width: 16, height: 38)
                .background(theme.sidebar)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.border, lineWidth: 1))
        }
        .frame(width: 22)
        .frame(maxHeight: .infinity)
        .background(theme.sidebar.opacity(0.01))
        .contentShape(Rectangle())
        .onHover { inside in
            if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
        }
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { v in
                    if startWidth == nil { startWidth = width }
                    width = min(480, max(180, (startWidth ?? width) + Double(v.translation.width)))
                }
                .onEnded { _ in startWidth = nil }
        )
        .help(AppSettings.shared.t("tipResizeSidebar"))
    }
}

// MARK: - Кнопки верхней панели

struct BarButtonStyle: ButtonStyle {
    @Environment(\.theme) var theme
    @Environment(\.isEnabled) var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(configuration.isPressed ? theme.accent.opacity(0.35) : theme.field)
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .opacity(isEnabled ? 1 : 0.4)
    }
}

struct BarIconButton: View {
    let icon: String
    let tip: String
    var disabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .frame(width: 26, height: 24)
        }
        .buttonStyle(BarButtonStyle())
        .disabled(disabled)
        .help(tip)
    }
}

struct TopBar: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        HStack(spacing: 10) {
            BarIconButton(icon: "folder.badge.plus", tip: settings.t("tipOpenFolder")) {
                state.chooseToOpen()
            }
            BarIconButton(icon: "text.magnifyingglass", tip: settings.t("tipFindReplace"),
                          disabled: state.visibleItems.isEmpty) {
                state.showFindReplace = true
            }
            BarIconButton(icon: "text.append", tip: settings.t("tipAppend"),
                          disabled: state.selectedItems.count < 2) {
                state.showAppend = true
            }

            Spacer()

            BarIconButton(icon: "arrow.uturn.backward", tip: settings.t("tipUndo"),
                          disabled: !state.canUndo) { state.undo() }
            BarIconButton(icon: "arrow.uturn.forward", tip: settings.t("tipRedo"),
                          disabled: !state.canRedo) { state.redo() }

            Button { Task { await state.saveAll() } } label: {
                HStack(spacing: 8) {
                    FloppyShape()
                        .stroke(style: StrokeStyle(lineWidth: 1.7, lineJoin: .round))
                        .frame(width: 22, height: 22)
                    Text(settings.t("save")).font(.system(size: 14, weight: .medium))
                    if state.dirtyCount > 0 {
                        Text("\(state.dirtyCount)")
                            .font(.system(size: 11, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Theme.warn)
                            .foregroundColor(.black)
                            .clipShape(Capsule())
                    }
                }
                .frame(height: 24)
                .foregroundColor(state.dirtyCount > 0 ? theme.accent : theme.text)
            }
            .buttonStyle(BarButtonStyle())
            .disabled(state.dirtyCount == 0 || state.isSaving)
            .help(settings.t("tipSave"))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(theme.window)
    }
}

// MARK: - Статус-бар

struct StatusBar: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        HStack {
            if let s = state.status {
                Text(s).foregroundColor(theme.accent)
            }
            Spacer()
            Text(settings.t("itemsCount", state.visibleItems.count))
                .foregroundColor(theme.secondary)
            Text("|").foregroundColor(theme.secondary.opacity(0.6))
            if state.dirtyCount > 0 {
                Text(settings.t("modifiedCount", state.dirtyCount)).foregroundColor(Theme.warn)
            } else {
                Text(settings.t("noChanges")).foregroundColor(theme.secondary)
            }
        }
        .font(.system(size: 12))
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(theme.sidebar)
    }
}

// MARK: - Сайдбар

struct SidebarView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        VStack(spacing: 0) {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                header(settings.t("favorites"), tip: settings.t("tipAddFavorite")) { state.chooseFavoriteFolders() }
                ForEach(settings.favorites, id: \.self) { path in
                    FolderRow(ref: FolderRef(path: path), isFavorite: true)
                }

                // Разделитель между «Избранным» и «Папками»
                Rectangle()
                    .fill(theme.border.opacity(0.8))
                    .frame(height: 1)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 4)

                header(settings.t("opened"), tip: settings.t("tipAddFolder")) { state.chooseToOpen() }
                ForEach(state.openFolders) { ref in
                    FolderRow(ref: ref, isFavorite: false)
                }
            }
            .padding(10)
        }

            // Переключатель вида: все файлы из всех папок или только файлы активной папки
            Rectangle().fill(theme.border.opacity(0.8)).frame(height: 1)
            Picker("", selection: $state.viewAll) {
                Text(settings.t("viewAll")).tag(true)
                Text(settings.t("viewNested")).tag(false)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .help(settings.t("tipViewMode"))
            .padding(10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.sidebar)
    }

    private func header(_ title: String, tip: String, add: @escaping () -> Void) -> some View {
        HStack {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(theme.secondary)
            Spacer()
            Button(action: add) {
                Image(systemName: "plus").font(.system(size: 11, weight: .bold))
            }
            .buttonStyle(.plain)
            .foregroundColor(theme.accent)
            .help(tip)
        }
        .padding(.horizontal, 4)
    }
}

struct FolderRow: View {
    let ref: FolderRef
    let isFavorite: Bool
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    private var count: Int? { state.itemsByFolder[ref.path]?.count }
    private var hasChanges: Bool { state.itemsByFolder[ref.path]?.contains { $0.isModified } ?? false }
    private var isSelected: Bool { state.selected == ref }
    private var icon: String {
        if ref.isLooseFiles { return "photo.on.rectangle" }
        return isFavorite ? "star.fill" : "folder.fill"
    }

    /// Разрешаем перенос строки после «_», «-», «.», чтобы длинные имена переносились аккуратно
    private func wrappable(_ s: String) -> String {
        var r = s
        for ch in ["_", "-", ".", "–"] { r = r.replacingOccurrences(of: ch, with: ch + "\u{200B}") }
        return r
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(theme.accent)
                .frame(width: 18)
            Text(wrappable(ref.name))
                .font(.system(size: 13, weight: .medium))
                .lineLimit(2)
                .truncationMode(.middle)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if hasChanges {
                Circle().fill(Theme.warn).frame(width: 7, height: 7)
            }
            if let c = count {
                Text("\(c)").font(.system(size: 12)).foregroundColor(theme.secondary)
            }
            Button {
                if isFavorite { state.removeFavorite(ref) } else { state.closeFolder(ref) }
            } label: {
                Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
            }
            .buttonStyle(.plain)
            .foregroundColor(theme.secondary)
            .help(isFavorite ? settings.t("removeFromFavorites") : settings.t("closeFolder"))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(isSelected ? theme.accent.opacity(0.28) : theme.field.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .stroke(isSelected ? theme.accent : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture { state.select(ref) }
        .help(ref.isLooseFiles ? ref.realPath + " · " + settings.t("looseFilesTip") : ref.path)
        .contextMenu {
            if isFavorite {
                Button { state.removeFavorite(ref) } label: {
                    Label(settings.t("removeFromFavorites"), systemImage: "star.slash")
                }
            } else {
                if !ref.isLooseFiles {
                    Button { state.addFavorite(ref.url) } label: {
                        Label(settings.t("addToFavorites"), systemImage: "star")
                    }
                }
                Button { state.closeFolder(ref) } label: {
                    Label(settings.t("closeFolder"), systemImage: "xmark.circle")
                }
            }
            Divider()
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([ref.url])
            } label: {
                Label(settings.t("showInFinder"), systemImage: "folder")
            }
        }
    }
}

// MARK: - Рабочая область

struct MainArea: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        Group {
            if state.visibleItems.isEmpty {
                emptyState
            } else {
                VStack(spacing: 0) {
                    QuickToolbar()
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 10) {
                                ForEach(state.visibleItems) { item in
                                    MediaRowView(item: item)
                                }
                            }
                            .padding(Metrics.listPadding)
                        }
                        .onChange(of: state.scrollRequest) { _, request in
                            if let r = request {
                                withAnimation(.easeInOut(duration: 0.25)) { proxy.scrollTo(r.id, anchor: .top) }
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.window)
    }

    @ViewBuilder
    private var emptyState: some View {
        if let sel = state.selected, state.loading.contains(sel.path) {
            progress
        } else if let sel = state.selected, let err = state.loadErrors[sel.path] {
            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 34)).foregroundColor(Theme.bad)
                Text(err).foregroundColor(theme.secondary).multilineTextAlignment(.center)
                Button("Retry") { state.reload(sel) }
            }
            .padding(30)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if state.viewAll && !state.loading.isEmpty {
            progress
        } else if state.selected != nil {
            placeholder(icon: "photo.on.rectangle", title: settings.t("emptyFolder"), text: "")
        } else {
            placeholder(icon: "tray.and.arrow.down",
                        title: settings.t("placeholderTitle"),
                        text: settings.t("placeholderText"))
        }
    }

    private var progress: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text(settings.t("loading")).foregroundColor(theme.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func placeholder(icon: String, title: String, text: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 46)).foregroundColor(theme.accent.opacity(0.7))
            Text(title).font(.system(size: 17, weight: .semibold))
            if !text.isEmpty {
                Text(text).foregroundColor(theme.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Панель быстрых инструментов (над списком файлов)

struct QuickButtonStyle: ButtonStyle {
    @Environment(\.theme) var theme
    @Environment(\.isEnabled) var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(configuration.isPressed ? theme.accent.opacity(0.35) : theme.field)
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .opacity(isEnabled ? 1 : 0.35)
    }
}

struct QuickToolbar: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    private var selectAllIcon: String {
        if state.allSelected { return "checkmark.square.fill" }
        return state.selectedItems.isEmpty ? "square" : "minus.square.fill"
    }

    var body: some View {
        HStack(spacing: 10) {
            // Галочка стоит строго над галочками карточек
            Button { state.toggleSelectAll() } label: {
                Image(systemName: selectAllIcon)
                    .font(.system(size: Metrics.checkboxFont))
                    .foregroundColor(state.selectedItems.isEmpty ? theme.secondary : theme.accent)
                    .frame(width: Metrics.checkboxWidth)
            }
            .buttonStyle(.plain)
            .help(settings.t("tipSelectAll"))

            Text(settings.t("selectedCount", state.selectedItems.count))
                .font(.system(size: 12))
                .foregroundColor(theme.secondary)

            Spacer()

            Button { state.importCSV() } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.down.doc")
                    Text(settings.t("importCSV")).font(.system(size: 12, weight: .medium))
                }
            }
            .buttonStyle(QuickButtonStyle())
            .disabled(state.isSaving)
            .help(settings.t("importCSVTip"))

            Button { state.exportCSV() } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.up.doc")
                    Text(settings.t("exportCSV")).font(.system(size: 12, weight: .medium))
                }
            }
            .buttonStyle(QuickButtonStyle())
            .help(settings.t("exportCSVTip"))

            Button { state.clearSelectedMetadata() } label: {
                Image(systemName: "eraser")
            }
            .buttonStyle(QuickButtonStyle())
            .disabled(state.selectedItems.isEmpty || state.isSaving)
            .help(settings.t("clearSelected"))
        }
        .padding(.horizontal, Metrics.cardPadding)
        .padding(.vertical, 8)
        // Панель по краям совпадает с карточками и так же закруглена
        .background(theme.sidebar.opacity(0.75))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.border.opacity(0.6), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .padding(.horizontal, Metrics.listPadding)
        .padding(.top, 10)
        .padding(.bottom, 2)
    }
}
