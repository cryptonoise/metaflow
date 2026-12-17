import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - Модель панелей

/// Панель инструментов (верхняя) и панель быстрого доступа (над списком файлов, рядом с галочкой «выбрать все»)
enum BarID: String, Codable, CaseIterable {
    case toolbar, quick
}

/// Где показывать подпись кнопок
enum LabelPosition: String, Codable, CaseIterable {
    case left, right, bottom
}

/// Всё, что можно поставить на панель
enum ToolbarKind: String, Codable, CaseIterable, Identifiable {
    case openFolder, findReplace, append, importCSV, exportCSV, clearMeta
    case undo, redo, save, view, search
    case separator, space, flexibleSpace

    var id: String { rawValue }

    /// Разделитель и интервалы можно ставить на панели сколько угодно раз
    var isSpacer: Bool { self == .separator || self == .space || self == .flexibleSpace }

    /// Для этих элементов доступен пункт «Показать подпись»
    var supportsLabel: Bool { !isSpacer && self != .search }

    var icon: String {
        switch self {
        case .openFolder: return "folder.badge.plus"
        case .findReplace: return "text.magnifyingglass"
        case .append: return "text.append"
        case .importCSV: return "arrow.down.doc"
        case .exportCSV: return "arrow.up.doc"
        case .clearMeta: return "eraser"
        case .undo: return "arrow.uturn.backward"
        case .redo: return "arrow.uturn.forward"
        case .save: return "square.and.arrow.down"   // на панели вместо неё рисуется дискета
        case .view: return "eye"
        case .search: return "magnifyingglass"
        case .separator: return "line.diagonal"      // на панели рисуется вертикальная черта
        case .space: return "space"
        case .flexibleSpace: return "arrow.left.and.right"
        }
    }

    var titleKey: String {
        switch self {
        case .openFolder: return "tbOpenFolder"
        case .findReplace: return "tbFindReplace"
        case .append: return "tbAppend"
        case .importCSV: return "tbImportCSV"
        case .exportCSV: return "tbExportCSV"
        case .clearMeta: return "tbClearMeta"
        case .undo: return "tbUndo"
        case .redo: return "tbRedo"
        case .save: return "tbSave"
        case .view: return "tbView"
        case .search: return "tbSearch"
        case .separator: return "tbSeparator"
        case .space: return "tbSpace"
        case .flexibleSpace: return "tbFlexible"
        }
    }

    var tipKey: String? {
        switch self {
        case .openFolder: return "tipOpenFolder"
        case .findReplace: return "tipFindReplace"
        case .append: return "tipAppend"
        case .importCSV: return "importCSVTip"
        case .exportCSV: return "exportCSVTip"
        case .clearMeta: return "clearSelected"
        case .undo: return "tipUndo"
        case .redo: return "tipRedo"
        case .save: return "tipSave"
        case .view: return "tipViewMode"
        default: return nil
        }
    }
}

/// Один элемент на панели. Кнопки уникальны, разделители и интервалы можно повторять, поэтому у каждого свой id.
struct ToolbarEntry: Identifiable, Codable, Equatable {
    var id = UUID()
    var kind: ToolbarKind
    var showLabel = false

    static func defaultToolbar() -> [ToolbarEntry] {
        // Порядок и подписи по умолчанию: подписи у всех кнопок, положение — снизу
        [ToolbarEntry(kind: .openFolder, showLabel: true),
         ToolbarEntry(kind: .findReplace, showLabel: true),
         ToolbarEntry(kind: .append, showLabel: true),
         ToolbarEntry(kind: .separator),
         ToolbarEntry(kind: .view, showLabel: true),
         ToolbarEntry(kind: .flexibleSpace),
         ToolbarEntry(kind: .clearMeta, showLabel: true),
         ToolbarEntry(kind: .separator),
         ToolbarEntry(kind: .importCSV, showLabel: true),
         ToolbarEntry(kind: .exportCSV, showLabel: true),
         ToolbarEntry(kind: .separator),
         ToolbarEntry(kind: .undo, showLabel: true),
         ToolbarEntry(kind: .redo, showLabel: true),
         ToolbarEntry(kind: .save, showLabel: true)]
    }

    static func defaultQuick() -> [ToolbarEntry] {
        [ToolbarEntry(kind: .search)]
    }
}

/// Перетаскиваемый элемент панели: новый из редактора (entryID == nil) или уже стоящий на панели
struct ToolbarDrag {
    let kind: ToolbarKind
    let entryID: UUID?
}

// MARK: - Иконка и подпись кнопки

struct ToolbarGlyph: View {
    let kind: ToolbarKind
    var size: CGFloat = 18

    var body: some View {
        switch kind {
        case .save:
            FloppyShape()
                .stroke(style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
                .frame(width: size, height: size)
                .frame(width: size + 6, height: size + 4)
        case .separator:
            Rectangle()
                .frame(width: 1.5, height: size)
                .frame(width: size + 6, height: size + 4)
        default:
            Image(systemName: kind.icon)
                .font(.system(size: size))
                .frame(width: size + 6, height: size + 4)
        }
    }
}

struct ToolbarLabel: View {
    let kind: ToolbarKind
    let title: String
    let show: Bool
    let position: LabelPosition
    var badge: Int = 0

    var body: some View {
        HStack(spacing: 6) {
            layout
            if badge > 0 {
                Text("\(badge)")
                    .font(.system(size: 11, weight: .bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Theme.warn)
                    .foregroundColor(.black)
                    .clipShape(Capsule())
            }
        }
    }

    @ViewBuilder
    private var layout: some View {
        if !show {
            ToolbarGlyph(kind: kind)
        } else {
            switch position {
            case .left:
                HStack(spacing: 6) {
                    Text(title).font(.system(size: 12, weight: .medium)).lineLimit(1)
                    ToolbarGlyph(kind: kind)
                }
            case .right:
                HStack(spacing: 6) {
                    ToolbarGlyph(kind: kind)
                    Text(title).font(.system(size: 12, weight: .medium)).lineLimit(1)
                }
            case .bottom:
                VStack(spacing: 2) {
                    ToolbarGlyph(kind: kind)
                    Text(title).font(.system(size: 11, weight: .medium)).lineLimit(1)
                }
            }
        }
    }
}

// MARK: - Внешний вид кнопок: рамка, фон, подсветка при наведении

struct BarButtonLook: ViewModifier {
    var compact = false
    var pressed = false
    @Environment(\.theme) var theme
    @Environment(\.isEnabled) var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    func body(content: Content) -> some View {
        let radius = compact ? Metrics.rButtonCompact + 1 : Metrics.rButton
        content
            .padding(.horizontal, compact ? 9 : 11)
            .padding(.vertical, compact ? 5 : 7)
            .foregroundColor(theme.text)
            .background(pressed ? theme.accent.opacity(0.40)
                        : (hovering && isEnabled ? theme.accent.opacity(0.22) : theme.chip))
            .overlay(
                RoundedRectangle(cornerRadius: radius)
                    .stroke(hovering && isEnabled ? theme.accent : theme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .opacity(isEnabled ? 1 : 0.4)
            .onHover { hovering = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovering)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: pressed)
    }
}

struct BarButtonStyle: ButtonStyle {
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(BarButtonLook(compact: compact, pressed: configuration.isPressed))
    }
}

// MARK: - Положения элементов (для вставки при перетаскивании)

struct ToolbarFramesKey: PreferenceKey {
    static var defaultValue: [UUID: CGRect] = [:]
    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

// MARK: - Панель

struct ToolbarBarView: View {
    let bar: BarID
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var frames: [UUID: CGRect] = [:]
    @State private var insertIndex: Int?

    private var entries: [ToolbarEntry] { settings.entries(for: bar) }
    private var space: String { "bar-\(bar.rawValue)" }

    var body: some View {
        HStack(spacing: 8) {
            ForEach(entries) { entry in
                ToolbarItemView(entry: entry, bar: bar)
                    .background(
                        GeometryReader { g in
                            Color.clear.preference(key: ToolbarFramesKey.self,
                                                   value: [entry.id: g.frame(in: .named(space))])
                        }
                    )
            }
            if entries.isEmpty {
                Spacer(minLength: 0)
            }
        }
        .frame(minHeight: bar == .toolbar ? 36 : 30)
        .frame(maxWidth: .infinity, alignment: .leading)
        .coordinateSpace(name: space)
        .onPreferenceChange(ToolbarFramesKey.self) { frames = $0 }
        .overlay(alignment: .topLeading) {
            if let idx = insertIndex {
                Capsule()
                    .fill(theme.accent)
                    .frame(width: 3)
                    .offset(x: indicatorX(idx))
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: insertIndex)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: entries)
        .overlay {
            if state.showToolbarEditor {
                RoundedRectangle(cornerRadius: Metrics.rButton)
                    .strokeBorder(theme.accent.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .padding(-4)
                    .allowsHitTesting(false)
            }
        }
        .contentShape(Rectangle())
        .appContextMenu(active: !state.menusBlocked) {
            [.item(settings.t("customize"), icon: "slider.horizontal.3") { state.showToolbarEditor = true }]
        }
        .onDrop(of: [.plainText],
                delegate: BarDropDelegate(bar: bar, entries: entries, frames: frames,
                                          insertIndex: $insertIndex, state: state, settings: settings))
    }

    private func indicatorX(_ idx: Int) -> CGFloat {
        guard !entries.isEmpty else { return 0 }
        if idx <= 0 { return (frames[entries[0].id]?.minX ?? 0) - 5.5 }
        let prev = entries[min(idx, entries.count) - 1]
        return (frames[prev.id]?.maxX ?? 0) + 2.5
    }
}

struct BarDropDelegate: DropDelegate {
    let bar: BarID
    let entries: [ToolbarEntry]
    let frames: [UUID: CGRect]
    @Binding var insertIndex: Int?
    let state: AppState
    let settings: AppSettings

    private func index(at p: CGPoint) -> Int {
        entries.filter { (frames[$0.id]?.midX ?? .infinity) < p.x }.count
    }

    func validateDrop(info: DropInfo) -> Bool {
        MainActor.assumeIsolated { state.draggingToolbar != nil }
    }

    func dropEntered(info: DropInfo) {
        insertIndex = index(at: info.location)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        insertIndex = index(at: info.location)
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        insertIndex = nil
    }

    func performDrop(info: DropInfo) -> Bool {
        let idx = index(at: info.location)
        insertIndex = nil
        return MainActor.assumeIsolated {
            guard let drag = state.draggingToolbar else { return false }
            state.draggingToolbar = nil
            settings.place(drag, into: bar, at: idx)
            return true
        }
    }
}

// MARK: - Элемент панели

struct ToolbarItemView: View {
    let entry: ToolbarEntry
    let bar: BarID
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    private var compact: Bool { bar == .quick }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editHover = false

    var body: some View {
        Group {
            if state.showToolbarEditor {
                editingBody
            } else {
                liveBody
            }
        }
        // Меню работает и у недоступных (серых) кнопок: оно не зависит от состояния кнопки
        .appContextMenu(active: !state.menusBlocked) { itemMenu }
    }

    private var itemMenu: [MenuEntry] {
        var e: [MenuEntry] = []
        if entry.kind.supportsLabel {
            e.append(.item(settings.t("showLabel"), icon: "tag", checked: entry.showLabel) {
                settings.toggleLabel(entry.id)
            })
        }
        e.append(.item(settings.t("customize"), icon: "slider.horizontal.3") { state.showToolbarEditor = true })
        return e
    }

    // Обычный режим: элементы работают
    @ViewBuilder
    private var liveBody: some View {
        switch entry.kind {
        case .separator:
            Rectangle().fill(theme.border).frame(width: 1, height: 22).padding(.horizontal, 4)
        case .space:
            Color.clear.frame(width: 14, height: 1)
        case .flexibleSpace:
            Spacer(minLength: 0)
        case .search:
            SearchFieldView(compact: compact)
        case .view:
            ViewMenuButton(entry: entry, compact: compact)
        default:
            actionButton
        }
    }

    // Режим настройки: элементы нельзя нажать, их можно перетаскивать
    private var editingBody: some View {
        editingVisual
            .allowsHitTesting(false)
            .overlay(Color.white.opacity(0.001))
            .scaleEffect(editHover ? 1.03 : 1)
            .shadow(color: .black.opacity(editHover ? 0.22 : 0), radius: 5, x: 0, y: 2)
            .onHover { editHover = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: editHover)
            .onDrag {
                state.draggingKeyword = nil
                state.draggingToolbar = ToolbarDrag(kind: entry.kind, entryID: entry.id)
                return NSItemProvider(object: "metaflow-toolbar" as NSString)
            }
    }

    @ViewBuilder
    private var editingVisual: some View {
        switch entry.kind {
        case .space:
            RoundedRectangle(cornerRadius: Metrics.rButtonCompact)
                .strokeBorder(theme.secondary, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                .overlay(ToolbarGlyph(kind: .space, size: 12).foregroundColor(theme.secondary))
                .frame(width: 34, height: 26)
        case .flexibleSpace:
            RoundedRectangle(cornerRadius: Metrics.rButtonCompact)
                .strokeBorder(theme.secondary, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                .overlay(ToolbarGlyph(kind: .flexibleSpace, size: 12).foregroundColor(theme.secondary))
                .frame(minWidth: 60, maxWidth: .infinity)
                .frame(height: 26)
        default:
            liveBody
        }
    }

    private var isDisabled: Bool {
        switch entry.kind {
        case .findReplace: return state.visibleItems.isEmpty
        case .append: return state.selectedItems.isEmpty
        case .importCSV: return state.isSaving || state.allLoadedItems.isEmpty
        case .exportCSV: return state.visibleItems.isEmpty
        case .clearMeta: return state.selectedItems.isEmpty || state.isSaving
        case .undo: return !state.canUndo
        case .redo: return !state.canRedo
        case .save: return state.dirtyCount == 0 || state.isSaving
        default: return false
        }
    }

    private func perform() {
        switch entry.kind {
        case .openFolder: state.chooseToOpen()
        case .findReplace: state.showFindReplace = true
        case .append: state.showAppend = true
        case .importCSV: state.importCSV()
        case .exportCSV: state.exportCSV()
        case .clearMeta: state.clearSelectedMetadata()
        case .undo: state.undo()
        case .redo: state.redo()
        case .save: Task { await state.saveAll() }
        default: break
        }
    }

    private var actionButton: some View {
        Button(action: perform) {
            ToolbarLabel(kind: entry.kind,
                         title: settings.t(entry.kind.titleKey),
                         show: entry.showLabel,
                         position: settings.labelPosition,
                         badge: entry.kind == .save ? state.dirtyCount : 0)
                .foregroundColor(entry.kind == .save && state.dirtyCount > 0 ? theme.accent : theme.text)
        }
        .buttonStyle(BarButtonStyle(compact: compact))
        .disabled(isDisabled)
        .fixedSize()
        .help(entry.kind.tipKey.map { settings.t($0) } ?? "")
    }
}

// MARK: - Кнопка «Вид» с выпадающим меню

struct ViewMenuButton: View {
    let entry: ToolbarEntry
    let compact: Bool
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings

    @State private var anchor = MenuAnchorBox()

    var body: some View {
        Button {
            guard let v = anchor.view else { return }
            popUpMenu([
                .item(settings.t("viewAll"), icon: "square.grid.2x2", checked: state.viewAll) { state.viewAll = true },
                .item(settings.t("viewNested"), icon: "folder", checked: !state.viewAll) { state.viewAll = false },
            ], below: v)
        } label: {
            ToolbarLabel(kind: .view,
                         title: settings.t("tbView"),
                         show: entry.showLabel,
                         position: settings.labelPosition)
        }
        .buttonStyle(BarButtonStyle(compact: compact))
        .fixedSize()
        .disabled(state.allLoadedItems.isEmpty)
        .background(MenuAnchor(box: anchor))
        .help(settings.t("tipViewMode"))
    }
}

// MARK: - Строка поиска

enum SearchScope: String, CaseIterable, Identifiable {
    case all, selected, empty, photo, video
    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .all: return "searchAll"
        case .selected: return "searchSelected"
        case .empty: return "searchEmpty"
        case .photo: return "searchPhoto"
        case .video: return "searchVideo"
        }
    }
}

struct SearchFieldView: View {
    let compact: Bool
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    private var isEmptyScope: Bool { state.searchScope == .empty }

    private var prompt: String {
        switch state.searchScope {
        case .all: return settings.t("searchPlaceholder")
        case .empty: return settings.t("searchEmptyHint")
        default: return settings.t(state.searchScope.titleKey)
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Menu {
                Picker("", selection: $state.searchScope) {
                    ForEach(SearchScope.allCases) { scope in
                        Text(settings.t(scope.titleKey)).tag(scope)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "magnifyingglass").font(.system(size: 14, weight: .medium))
                    Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                }
                .foregroundColor(state.searchScope == .all ? theme.secondary : theme.accent)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()

            TextField("", text: $state.searchText, prompt: Text(prompt))
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundColor(theme.text)
                .disabled(isEmptyScope)
                .opacity(isEmptyScope ? 0.5 : 1)

            if !state.searchText.isEmpty && !isEmptyScope {
                Button { state.searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 13))
                }
                .buttonStyle(SoftButtonStyle())
                .foregroundColor(theme.secondary)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, compact ? 5 : 7)
        .background(RoundedRectangle(cornerRadius: Metrics.rField).fill(theme.field))
        .overlay(RoundedRectangle(cornerRadius: Metrics.rField).stroke(theme.border, lineWidth: 1))
        .frame(minWidth: 140, maxWidth: .infinity)
    }
}

// MARK: - Выезжающая полоса редактора панелей (закреплена под панелью инструментов)

/// Редактор панелей — не отдельное окно, а полоса, которая выезжает сверху под панелью инструментов.
/// Остальное окно остаётся рабочим: кнопки можно перетаскивать на обе панели.
struct ToolbarEditorStrip: View {
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        ToolbarEditorView()
            .liquidGlass(cornerRadius: Metrics.rPanel, tint: 0.38)
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
            .foregroundColor(theme.text)
            .tint(theme.accent)
    }
}

// MARK: - Редактор панелей

struct PaletteChip: View {
    let kind: ToolbarKind
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 8) {
            ToolbarGlyph(kind: kind, size: 16)
            Text(settings.t(kind.titleKey)).font(.system(size: 12, weight: .medium)).lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .foregroundColor(theme.text)
        .background(RoundedRectangle(cornerRadius: Metrics.rButton).fill(theme.chip))
        .overlay(RoundedRectangle(cornerRadius: Metrics.rButton).stroke(theme.border, lineWidth: 1))
        .scaleEffect(hovering ? 1.03 : 1)
        .shadow(color: .black.opacity(hovering ? 0.2 : 0), radius: 4, x: 0, y: 2)
        .onHover { hovering = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovering)
        .onDrag {
            state.draggingKeyword = nil
            state.draggingToolbar = ToolbarDrag(kind: kind, entryID: nil)
            return NSItemProvider(object: "metaflow-toolbar" as NSString)
        }
    }
}

struct ToolbarEditorView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @State private var paletteTargeted = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// В области остаются кнопки, которых ещё нет на панелях, и всегда — разделитель и интервалы
    private var paletteKinds: [ToolbarKind] {
        ToolbarKind.allCases.filter { $0.isSpacer || !settings.isPlaced($0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(settings.t("toolbarEditorTitle"))
                    .font(.system(size: 14, weight: .semibold))
                Text(settings.t("tbEditorHint"))
                    .font(.system(size: 12))
                    .foregroundColor(theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }

            HStack(alignment: .top, spacing: 16) {
                // Область кнопок, которых нет на панелях; сюда же можно вернуть кнопку с панели
                FlowLayout(spacing: 8) {
                    ForEach(paletteKinds) { kind in
                        PaletteChip(kind: kind)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: Metrics.rSmallCard)
                    .fill(paletteTargeted ? theme.accent.opacity(0.14) : theme.field))
                .overlay(RoundedRectangle(cornerRadius: Metrics.rSmallCard)
                    .strokeBorder(paletteTargeted ? theme.accent : theme.border,
                                  style: StrokeStyle(lineWidth: 1, dash: paletteTargeted ? [] : [5, 3])))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: paletteTargeted)
                .onDrop(of: [.plainText], isTargeted: $paletteTargeted) { _ in
                    guard let drag = state.draggingToolbar else { return false }
                    state.draggingToolbar = nil
                    if let id = drag.entryID { settings.removeEntry(id) }
                    return true
                }

                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(settings.t("tbLabelPosition")).font(.system(size: 12, weight: .semibold))
                        Picker("", selection: $settings.labelPosition) {
                            Text(settings.t("labelLeft")).tag(LabelPosition.left)
                            Text(settings.t("labelRight")).tag(LabelPosition.right)
                            Text(settings.t("labelBottom")).tag(LabelPosition.bottom)
                        }
                        .pickerStyle(.radioGroup)
                        .horizontalRadioGroupLayout()
                        .labelsHidden()

                        // Подписи у всех кнопок сразу: показать или скрыть
                        HStack(spacing: 8) {
                            Button { settings.setAllLabels(true) } label: {
                                Label(settings.t("labelsShowAll"), systemImage: "eye")
                            }
                            Button { settings.setAllLabels(false) } label: {
                                Label(settings.t("labelsHideAll"), systemImage: "eye.slash")
                            }
                        }
                        .buttonStyle(BarButtonStyle(compact: true))
                        .font(.system(size: 12, weight: .medium))
                        .padding(.top, 2)
                    }

                    HStack(spacing: 8) {
                        Button { settings.resetToolbars() } label: { Text(settings.t("tbReset")) }
                            .buttonStyle(DialogButtonStyle())
                        Button { state.showToolbarEditor = false } label: { Text(settings.t("done")) }
                            .buttonStyle(DialogButtonStyle(primary: true))
                            .keyboardShortcut(.cancelAction)
                    }
                }
                .fixedSize()
            }
        }
        .font(.system(size: 14))
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

// MARK: - Выбор «галочки» в стиле программы (для окон)

struct SquareCheckToggleStyle: ToggleStyle {
    @Environment(\.theme) var theme

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 8) {
                Image(systemName: configuration.isOn ? "checkmark.square.fill" : "square")
                    .font(.system(size: Metrics.checkboxFont))
                    .foregroundColor(configuration.isOn ? theme.accent : theme.secondary)
                    .frame(width: Metrics.checkboxWidth, height: Metrics.checkboxWidth)
                configuration.label
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(SoftButtonStyle())
    }
}
