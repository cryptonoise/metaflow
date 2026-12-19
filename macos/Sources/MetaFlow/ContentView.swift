import SwiftUI
import UniformTypeIdentifiers
import AppKit

/// Размеры, по которым выравниваются галочки (панель быстрых инструментов и карточки)
enum Metrics {
    static let listPadding: CGFloat = 12
    static let cardPadding: CGFloat = 14
    static let checkboxFont: CGFloat = 16
    static let checkboxWidth: CGFloat = 18

    // Радиусы скруглений (design.md): однотипные элементы используют одно значение
    static let rButtonCompact: CGFloat = 6
    static let rButton: CGFloat = 8
    static let rField: CGFloat = 7
    static let rSmallCard: CGFloat = 10
    static let rCard: CGFloat = 12
    static let rPanel: CGFloat = 14
}

struct ContentView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @AppStorage("sidebarWidth") private var sidebarWidth: Double = 250
    @AppStorage("sidebarHidden") private var sidebarHidden = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dropTargeted = false

    var body: some View {
        VStack(spacing: 0) {
            TopBar()
                .zIndex(1)   // тень панели инструментов ложится поверх рабочей области целиком
            // Редактор панелей: выезжающая полоса под панелью инструментов (не отдельное окно)
            if state.showToolbarEditor {
                ToolbarEditorStrip()
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            HStack(spacing: 0) {
                if !sidebarHidden {
                    // Сайдбар — скруглённая панель с теми же отступами, что у панели инструментов
                    SidebarView()
                        .frame(width: sidebarWidth)
                        .background(theme.sidebar)
                        .clipShape(RoundedRectangle(cornerRadius: Metrics.rCard, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: Metrics.rCard, style: .continuous)
                            .stroke(theme.border.opacity(0.35), lineWidth: 1))
                        .padding(.leading, Metrics.listPadding)
                        .padding(.top, 2)
                        .padding(.bottom, 10)
                }
                SidebarDivider(width: $sidebarWidth)
                    .zIndex(1)   // капсула чуть шире полосы и должна лежать поверх соседних панелей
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
            if let rows = state.csvPreview {
                ModalLayer(title: settings.t("csvPreviewTitle")) { CSVPreviewView(rows: rows) }
            }
            if state.showFindReplace {
                ModalLayer(title: settings.t("findReplace")) { FindReplaceView() }
            }
            if state.showAppend {
                ModalLayer(title: settings.t("appendToEnd")) { AppendView() }
            }
            if let violations = state.limitAlert {
                ModalLayer(title: settings.t("limitAlertTitle")) { LimitAlertView(entries: violations) }
            }
            if let item = state.metadataItem {
                ModalLayer(title: settings.t("mdTitle", item.url.lastPathComponent)) { MetadataWindowView(item: item) }
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: state.showToolbarEditor)
        .background(WindowSizeTracker())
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
    @AppStorage("sidebarHidden") private var hidden = false
    @State private var hovering = false

    var body: some View {
        ZStack {
            // Стеклянная капсула на стыке панелей: ‹ › — ширину можно менять; у свёрнутого сайдбара один ›
            HStack(spacing: 0) {
                if !hidden { Image(systemName: "chevron.left") }
                Image(systemName: "chevron.right")
            }
            .font(.system(size: 9, weight: .bold))
            .foregroundColor(hovering || startWidth != nil ? theme.accent : theme.secondary)
            .frame(width: hidden ? 22 : 26, height: 46)
            .liquidGlass(cornerRadius: 13, tint: 0.2)
            .animation(.easeOut(duration: 0.12), value: hovering)
        }
        .frame(width: 20)
        .frame(maxHeight: .infinity)
        .background(theme.sidebar.opacity(0.01))
        .contentShape(Rectangle())
        .onHover { inside in
            hovering = inside
            if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
        }
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { v in
                    if hidden { return }
                    if startWidth == nil { startWidth = width }
                    width = min(480, max(180, (startWidth ?? width) + Double(v.translation.width)))
                }
                .onEnded { _ in startWidth = nil }
        )
        // двойной клик скрывает панель, у скрытой хватает одного
        .onTapGesture(count: hidden ? 1 : 2) { hidden.toggle() }
        .help(AppSettings.shared.t(hidden ? "tipShowSidebar" : "tipResizeSidebar"))
    }
}

// MARK: - Размер окна (запоминается и восстанавливается)

struct WindowSizeTracker: NSViewRepresentable {
    final class TrackerView: NSView {
        var observer: NSObjectProtocol?
        var applied = false

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let o = observer { NotificationCenter.default.removeObserver(o); observer = nil }
            guard let w = window else { return }
            if !applied {
                applied = true
                if let size = AppSettings.savedWindowSize() {
                    let screen = w.screen?.visibleFrame.size ?? CGSize(width: 3000, height: 2000)
                    w.setContentSize(CGSize(width: min(max(size.width, 900), screen.width),
                                            height: min(max(size.height, 560), screen.height)))
                }
            }
            observer = NotificationCenter.default.addObserver(
                forName: NSWindow.didResizeNotification, object: w, queue: .main) { [weak w] _ in
                guard let w else { return }
                MainActor.assumeIsolated {
                    if let size = w.contentView?.frame.size { AppSettings.saveWindowSize(size) }
                }
            }
        }

        deinit {
            if let o = observer { NotificationCenter.default.removeObserver(o) }
        }
    }

    func makeNSView(context: Context) -> TrackerView { TrackerView() }
    func updateNSView(_ v: TrackerView, context: Context) {}
}

// MARK: - Панель инструментов (верхняя)

struct TopBar: View {
    @Environment(\.theme) var theme

    var body: some View {
        ToolbarBarView(bar: .toolbar)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .liquidGlass(cornerRadius: 16, tint: 0.28)
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 8)
    }
}

// MARK: - Статус-бар

struct StatusBar: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        HStack {
            if let n = state.closedNotice {
                // «Папка (имя) закрыта | Отменить (1с)»
                HStack(spacing: 8) {
                    (Text(settings.t("folderClosed").components(separatedBy: "%@").first ?? "")
                        + Text(n.name).bold()
                        + Text(settings.t("folderClosed").components(separatedBy: "%@").last ?? ""))
                        .foregroundColor(theme.text)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text("|").foregroundColor(theme.secondary.opacity(0.6))
                    Button { state.undoCloseFolder() } label: {
                        Text("\(settings.t("undoClose")) (\(n.seconds)\(settings.language == .ru ? "с" : "s"))")
                            .fontWeight(.semibold)
                            .monospacedDigit()
                    }
                    .buttonStyle(SoftButtonStyle())
                    .foregroundColor(theme.accent)
                }
            }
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
    @AppStorage("favoritesPinned") private var pinned = true
    @State private var favHeight: CGFloat = 0

    private var favorites: some View {
        VStack(alignment: .leading, spacing: 6) {
            header(settings.t("favorites"), tip: settings.t("tipAddFavorite"), pin: true) { state.chooseFavoriteFolders() }
            ForEach(settings.favorites, id: \.self) { path in
                FolderTree(ref: FolderRef(path: path), isFavorite: true)
            }
        }
    }

    private var opened: some View {
        VStack(alignment: .leading, spacing: 6) {
            header(settings.t("opened"), tip: settings.t("tipAddFolder")) { state.chooseToOpen() }
            ForEach(state.openFolders) { ref in
                FolderTree(ref: ref, isFavorite: false)
            }
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(theme.border.opacity(0.8))
            .frame(height: 1)
            .padding(.vertical, 8)
            .padding(.horizontal, 4)
    }

    var body: some View {
        VStack(spacing: 0) {
            if pinned {
                // «Избранное» закреплено сверху и не уезжает при прокрутке папок
                ScrollView {
                    favorites
                        .padding(10)
                        .background(GeometryReader { g in
                            Color.clear
                                .onAppear { favHeight = g.size.height }
                                .onChange(of: g.size.height) { favHeight = $0 }
                        })
                }
                .frame(height: min(max(favHeight, 44), 230))
                divider.padding(.horizontal, 6).padding(.vertical, 0)
                ScrollView { opened.padding(10) }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        favorites
                        divider
                        opened
                    }
                    .padding(10)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.sidebar)
    }

    private func header(_ title: String, tip: String, pin: Bool = false, add: @escaping () -> Void) -> some View {
        HStack {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(theme.secondary)
            Spacer()
            if pin {
                Button { pinned.toggle() } label: {
                    Image(systemName: pinned ? "pin.fill" : "pin")
                        .font(.system(size: 11, weight: .bold))
                        .rotationEffect(.degrees(pinned ? 0 : 45))
                        .frame(width: 14)
                }
                .buttonStyle(SoftButtonStyle())
                .foregroundColor(pinned ? theme.accent : theme.secondary)
                .help(settings.t(pinned ? "tipUnpinFavorites" : "tipPinFavorites"))
            }
            Button(action: add) {
                Image(systemName: "plus").font(.system(size: 11, weight: .bold))
                    .frame(width: 14)   // та же ширина и тот же правый край, что у крестика в строке папки
            }
            .buttonStyle(SoftButtonStyle())
            .foregroundColor(theme.accent)
            .help(tip)
        }
        .padding(.leading, 4)
        .padding(.trailing, 10)   // как внутренний отступ строки папки: «+» и «×» стоят друг под другом
    }
}

/// Корневая папка и её вложенные папки (два уровня) в виде дерева
struct FolderTree: View {
    let ref: FolderRef
    let isFavorite: Bool
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            FolderRow(ref: ref, isFavorite: isFavorite, depth: 0)
            if !state.collapsedFolders.contains(ref.path) {
                ForEach(state.children(of: ref)) { child in
                    FolderRow(ref: child, isFavorite: false, depth: 1)
                    if !state.collapsedFolders.contains(child.path) {
                        ForEach(state.children(of: child)) { grand in
                            FolderRow(ref: grand, isFavorite: false, depth: 2)
                        }
                    }
                }
            }
        }
        // дерево находится у папок и до их выбора (чтобы была видна стрелка раскрытия)
        .onAppear { state.scanTree(ref, loadFiles: false) }
    }
}

struct FolderRow: View {
    let ref: FolderRef
    let isFavorite: Bool
    var depth: Int = 0
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    private var hasChildren: Bool { depth < 2 && !state.children(of: ref).isEmpty }
    private var expanded: Bool { !state.collapsedFolders.contains(ref.path) }
    /// У корневой папки считаются файлы всего дерева
    private var count: Int? {
        guard state.itemsByFolder[ref.path] != nil else { return nil }
        return depth == 0 ? state.treeItems(ref).count : state.itemsByFolder[ref.path]?.count
    }
    private var hasChanges: Bool {
        (depth == 0 ? state.treeItems(ref) : (state.itemsByFolder[ref.path] ?? [])).contains { $0.isModified }
    }
    private var isSelected: Bool { state.selected == ref }
    /// Иконка зависит от содержимого: у видео свои значки
    private var icon: String {
        let items = state.itemsByFolder[ref.path] ?? []
        let videos = items.filter { $0.kind == .video }.count
        if depth == 0 && isFavorite && !ref.isLooseFiles { return "star.fill" }
        // папка с подпапками — обычная папка; иначе значок по содержимому
        if (ref.isLooseFiles || state.children(of: ref).isEmpty) && !items.isEmpty {
            if videos == items.count { return "film" }
            return videos == 0 ? "camera" : "photo.on.rectangle"
        }
        return depth == 0 ? "folder.fill" : "folder"
    }

    /// Разрешаем перенос строки после «_», «-», «.», чтобы длинные имена переносились аккуратно
    private func wrappable(_ s: String) -> String {
        var r = s
        for ch in ["_", "-", ".", "–"] { r = r.replacingOccurrences(of: ch, with: ch + "\u{200B}") }
        return r
    }

    var body: some View {
        HStack(spacing: 8) {
            // стрелка раскрытия вложенных папок
            if depth < 2 && hasChildren {
                Button {
                    if expanded { state.collapsedFolders.insert(ref.path) } else { state.collapsedFolders.remove(ref.path) }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                        .frame(width: 10)
                        .opacity(hasChildren ? 1 : 0)
                }
                .buttonStyle(SoftButtonStyle())
                .foregroundColor(theme.secondary)
                .disabled(!hasChildren)
            }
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
            if depth == 0 {
                Button {
                    if isFavorite { state.removeFavorite(ref) } else { state.closeFolder(ref) }
                } label: {
                    Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
                        .frame(width: 14)
                }
                .buttonStyle(SoftButtonStyle())
                .foregroundColor(theme.secondary)
                .help(isFavorite ? settings.t("removeFromFavorites") : settings.t("closeFolder"))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, depth == 0 ? 9 : 7)
        .background(isSelected ? theme.accent.opacity(0.28) : theme.field.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.rButton))
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.rButton)
                .stroke(isSelected ? theme.accent : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture { state.select(ref) }
        .help(ref.isLooseFiles ? ref.realPath + " · " + settings.t("looseFilesTip") : ref.path)
        .padding(.leading, CGFloat(depth) * 18)
        .appContextMenu(active: !state.menusBlocked) { folderMenu }
    }

    private var folderMenu: [MenuEntry] {
        var e: [MenuEntry] = []
        if depth == 0 {
            if isFavorite {
                e.append(.item(settings.t("removeFromFavorites"), icon: "star.slash") { state.removeFavorite(ref) })
            } else {
                if !ref.isLooseFiles {
                    e.append(.item(settings.t("addToFavorites"), icon: "star") { state.addFavorite(ref.url) })
                }
                e.append(.item(settings.t("closeFolder"), icon: "xmark.circle") { state.closeFolder(ref) })
            }
            e.append(.separator)
        }
        e.append(.item(settings.t("showInFinder"), icon: "folder") {
            NSWorkspace.shared.activateFileViewerSelecting([ref.url])
        })
        return e
    }
}

// MARK: - Рабочая область

struct MainArea: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        Group {
            if state.baseItems.isEmpty && !state.showToolbarEditor {
                emptyState
            } else {
                VStack(spacing: 0) {
                    QuickToolbar()
                    if state.baseItems.isEmpty {
                        emptyState
                    } else if state.visibleItems.isEmpty {
                        placeholder(icon: "magnifyingglass", title: settings.t("nothingFound"), text: "")
                    } else {
                        ScrollViewReader { proxy in
                            ScrollView {
                                LazyVStack(spacing: 12) {
                                    ForEach(state.visibleItems) { item in
                                        MediaRowView(item: item)
                                    }
                                }
                                .padding(.horizontal, Metrics.listPadding)
                                .padding(.top, 2)
                                .padding(.bottom, Metrics.listPadding + 4)
                                .background(SmoothScrollEnabler())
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
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Без своего фона: фон окна уже тот же, а непрозрачный прямоугольник обрезал тень панели инструментов и давал видимый «уголок»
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
            Image(systemName: icon).font(.system(size: 72)).foregroundColor(theme.accent.opacity(0.7))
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

struct QuickToolbar: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    /// Если полоса прокрутки постоянная (не накладывается на список), она занимает место справа от карточек;
    /// строка поиска должна заканчиваться там же, где карточки
    private var scrollerInset: CGFloat {
        NSScroller.preferredScrollerStyle == .legacy
            ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0
    }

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
            .buttonStyle(SoftButtonStyle())
            .help(settings.t("tipSelectAll"))

            Text(settings.t("selectedCount", state.selectedItems.count))
                .font(.system(size: 12))
                .foregroundColor(theme.secondary)
                .fixedSize()

            Divider().frame(height: 20)
            FilterChips()
            Divider().frame(height: 20)

            // Остальное содержимое панели настраивается (правый клик → «Настроить…»)
            ToolbarBarView(bar: .quick)
        }
        .padding(.horizontal, Metrics.cardPadding)
        .padding(.vertical, 8)
        // Без собственного фона и рамки: фон тот же, что у всей рабочей области; по краям совпадает с карточками
        .padding(.leading, Metrics.listPadding)
        .padding(.trailing, Metrics.listPadding + scrollerInset)
        .padding(.top, 2)
        .padding(.bottom, 12)
    }
}

/// Предпросмотр CSV перед записью файла (в стиле окна «Все метаданные»)
struct CSVPreviewView: View {
    let rows: [[String]]
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    @State private var custom: [Int: CGFloat] = TableWidths.savedCSV()   // ширины, подвинутые вручную, помним между запусками
    @State private var dragStart: [Int: CGFloat] = [:]

    /// Начальная ширина столбцов по содержимому (с ограничением, чтобы длинные тексты не раздували окно)
    private func defaultWidth(_ i: Int) -> CGFloat {
        let w = (rows.map { textWidth($0[i], weight: .regular) }.max() ?? 100) + 14
        return min([300, 280, 300, 380][min(i, 3)], max(90, w))
    }
    private func width(_ i: Int) -> CGFloat { custom[i] ?? defaultWidth(i) }

    private var columns: Int { rows[0].count }
    private var contentWidth: CGFloat { (0..<columns).map(width).reduce(0, +) + CGFloat(columns - 1) * 11 + 24 }

    private func handle(_ i: Int, header: Bool) -> some View {
        Group {
            if header {
                Rectangle().fill(theme.border).frame(width: 1, height: 14)
                    .padding(.horizontal, 5)
                    .contentShape(Rectangle().inset(by: -4))
                    .onHover { if $0 { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() } }
                    .gesture(DragGesture(minimumDistance: 1)
                        .onChanged { v in
                            if dragStart[i] == nil { dragStart[i] = width(i) }
                            custom[i] = min(600, max(60, (dragStart[i] ?? width(i)) + v.translation.width))
                        }
                        .onEnded { _ in dragStart[i] = nil; TableWidths.saveCSV(custom) })
            } else {
                Color.clear.frame(width: 11, height: 1)
            }
        }
    }

    private func line(_ c: [String], header: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(c.enumerated()), id: \.offset) { i, v in
                Text(v).lineLimit(1).truncationMode(.tail).frame(width: width(i), alignment: .leading)
                if i < c.count - 1 { handle(i, header: header) }
            }
        }
        .font(.system(size: header ? 12 : 13, weight: header ? .semibold : .regular))
        .foregroundColor(header ? theme.secondary : theme.text)
    }

    var body: some View {
        // окно подстраивается под таблицу: по ширине столбцов и по числу строк, с прокруткой за пределами
        let screen = (NSScreen.main?.visibleFrame.width ?? 1300) - 160
        let w = min(max(contentWidth, 520), min(1100, screen))
        let h = min(max(CGFloat(rows.count - 1) * 33 + 48, 130), 470)
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal) {
                VStack(spacing: 0) {
                    line(rows[0], header: true).padding(.horizontal, 12).padding(.vertical, 9)
                    Divider()
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(rows.dropFirst().enumerated()), id: \.offset) { i, r in
                                line(r, header: false)
                                    .padding(.horizontal, 12).padding(.vertical, 7)
                                    .background(i % 2 == 0 ? Color.clear : theme.field.opacity(0.35))
                            }
                        }
                    }
                }
                .frame(width: max(contentWidth, w), alignment: .leading)
            }
            .frame(width: w, height: h)
            .background(RoundedRectangle(cornerRadius: Metrics.rSmallCard).fill(theme.field.opacity(0.5)))
            .clipShape(RoundedRectangle(cornerRadius: Metrics.rSmallCard))
            .overlay(RoundedRectangle(cornerRadius: Metrics.rSmallCard).stroke(theme.border, lineWidth: 1))

            HStack {
                Spacer()
                Button { state.csvPreview = nil } label: { Text(settings.t("cancel")) }
                    .buttonStyle(DialogButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Button { state.commitCSVExport(rows) } label: { Text(settings.t("csvExportBtn")) }
                    .buttonStyle(DialogButtonStyle(primary: true))
                    .keyboardShortcut(.defaultAction)
            }
            .frame(width: w)
        }
        .padding(18)
    }
}
