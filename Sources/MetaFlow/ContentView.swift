import SwiftUI
import UniformTypeIdentifiers
import AppKit

struct ContentView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @State private var dropTargeted = false

    var body: some View {
        VStack(spacing: 0) {
            TopBar()
            Divider().overlay(theme.border.opacity(0.5))
            HSplitView {
                SidebarView()
                    .frame(minWidth: 180, idealWidth: 250, maxWidth: 480)
                MainArea()
                    .frame(minWidth: 480)
                    .layoutPriority(1)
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
        .onDrop(of: [.fileURL], isTargeted: $dropTargeted) { providers in
            state.handleDrop(providers)
        }
    }
}

// MARK: - Кнопки верхней панели

struct BarButtonStyle: ButtonStyle {
    @Environment(\.theme) var theme
    @Environment(\.isEnabled) var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(configuration.isPressed ? theme.accent.opacity(0.35) : theme.field)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .opacity(isEnabled ? 1 : 0.4)
    }
}

struct TopBar: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        HStack(spacing: 8) {
            Button { state.chooseFoldersToOpen() } label: {
                Label(settings.t("openFolder"), systemImage: "folder.badge.plus")
            }
            .buttonStyle(BarButtonStyle())
            .help(settings.t("tipOpenFolder"))

            Spacer()

            Button { state.undo() } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .buttonStyle(BarButtonStyle())
            .disabled(!state.canUndo)
            .help(settings.t("tipUndo"))

            Button { state.redo() } label: {
                Image(systemName: "arrow.uturn.forward")
            }
            .buttonStyle(BarButtonStyle())
            .disabled(!state.canRedo)
            .help(settings.t("tipRedo"))

            Button { Task { await state.saveAll() } } label: {
                HStack(spacing: 7) {
                    FloppyShape()
                        .stroke(style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                        .frame(width: 17, height: 17)
                    Text(settings.t("save"))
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
            Text(settings.t("itemsCount", state.currentItems.count))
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
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                header(settings.t("favorites"), tip: settings.t("tipAddFavorite")) { state.chooseFavoriteFolders() }
                ForEach(settings.favorites, id: \.self) { path in
                    FolderRow(ref: FolderRef(path: path), isFavorite: true)
                }

                header(settings.t("opened"), tip: settings.t("tipAddFolder")) { state.chooseFoldersToOpen() }
                    .padding(.top, 10)
                ForEach(state.openFolders) { ref in
                    FolderRow(ref: ref, isFavorite: false)
                }
            }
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

    /// Разрешаем перенос строки после «_», «-», «.», чтобы длинные имена переносились аккуратно
    private func wrappable(_ s: String) -> String {
        var r = s
        for ch in ["_", "-", ".", "–"] { r = r.replacingOccurrences(of: ch, with: ch + "\u{200B}") }
        return r
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isFavorite ? "star.fill" : "folder.fill")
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
        .help(ref.path)
        .contextMenu {
            if isFavorite {
                Button { state.removeFavorite(ref) } label: {
                    Label(settings.t("removeFromFavorites"), systemImage: "star.slash")
                }
            } else {
                Button { state.addFavorite(ref.url) } label: {
                    Label(settings.t("addToFavorites"), systemImage: "star")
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

// MARK: - Основная область

struct MainArea: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        Group {
            if let sel = state.selected {
                if state.loading.contains(sel.path) {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text(settings.t("loading")).foregroundColor(theme.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let err = state.loadErrors[sel.path] {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 34)).foregroundColor(Theme.bad)
                        Text(err).foregroundColor(theme.secondary).multilineTextAlignment(.center)
                        Button("Retry") { state.reload(sel) }
                    }
                    .padding(30)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if state.currentItems.isEmpty {
                    placeholder(icon: "photo.on.rectangle", title: settings.t("emptyFolder"), text: "")
                } else {
                    VStack(spacing: 0) {
                        QuickToolbar()
                        Divider().overlay(theme.border.opacity(0.5))
                        ScrollView {
                            LazyVStack(spacing: 10) {
                                ForEach(state.currentItems) { item in
                                    MediaRowView(item: item)
                                }
                            }
                            .padding(12)
                        }
                    }
                }
            } else {
                placeholder(icon: "tray.and.arrow.down",
                            title: settings.t("placeholderTitle"),
                            text: settings.t("placeholderText"))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.window)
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
        return state.selectedIDs.isEmpty ? "square" : "minus.square.fill"
    }

    var body: some View {
        HStack(spacing: 10) {
            Button { state.toggleSelectAll() } label: {
                Image(systemName: selectAllIcon)
                    .font(.system(size: 17))
                    .foregroundColor(state.selectedIDs.isEmpty ? theme.secondary : theme.accent)
            }
            .buttonStyle(.plain)
            .help(settings.t("tipSelectAll"))

            Text(settings.t("selectedCount", state.selectedIDs.count))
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
            .disabled(state.selectedIDs.isEmpty || state.isSaving)
            .help(settings.t("clearSelected"))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(theme.sidebar.opacity(0.6))
    }
}
