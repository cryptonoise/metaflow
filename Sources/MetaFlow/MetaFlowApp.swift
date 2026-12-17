import SwiftUI
import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let state = AppState.shared
        guard state.dirtyCount > 0 else { return .terminateNow }
        switch state.askUnsaved(count: state.dirtyCount) {
        case .cancel:
            return .terminateCancel
        case .discard:
            return .terminateNow
        case .save:
            Task {
                await state.saveAll()
                NSApp.reply(toApplicationShouldTerminate: state.dirtyCount == 0)
            }
            return .terminateLater
        }
    }
}

@main
struct MetaFlowApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var state = AppState.shared
    @StateObject private var settings = AppSettings.shared

    init() {
        // Всплывающие подсказки появляются быстрее (по умолчанию в macOS около секунды)
        UserDefaults.standard.set(500, forKey: "NSInitialToolTipDelay")
    }

    var body: some Scene {
        Window("MetaFlow", id: "main") {
            ContentView()
                .environmentObject(state)
                .environmentObject(settings)
                .environment(\.theme, settings.theme)
                .frame(minWidth: 900, minHeight: 560)
                .onOpenURL { url in Task { @MainActor in AppState.shared.openURLs([url]) } }
        }
        .defaultSize(width: 1200, height: 800)
        .commands {
            AppCommands(state: state, settings: settings)
        }

        // Окно настроек — обычное окно программы (а не системная сцена Settings): так в меню нет второго
        // пункта «Settings…» на английском, а название берётся из выбранного языка
        Window(settings.t("settingsTitle"), id: "settings") {
            SettingsView()
                .environmentObject(settings)
                .environment(\.theme, settings.theme)
                .preferredColorScheme(settings.theme.isDark ? .dark : .light)
        }
        .windowResizability(.contentSize)
    }
}

struct AppCommands: Commands {
    @ObservedObject var state: AppState
    @ObservedObject var settings: AppSettings
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button(settings.t("aboutApp")) { showAboutPanel() }
        }
        // Системный пункт «Settings…» не знает о языке, выбранном в программе, поэтому он заменён своим
        CommandGroup(replacing: .appSettings) {
            Button(settings.t("settingsMenu")) { openWindow(id: "settings") }
                .keyboardShortcut(",")
        }
        CommandGroup(replacing: .newItem) {
            Button(settings.t("openFolder")) { state.chooseToOpen() }
                .keyboardShortcut("o")
            Button(settings.t("addFavorite")) { state.chooseFavoriteFolders() }
                .keyboardShortcut("o", modifiers: [.command, .shift])
        }
        CommandGroup(replacing: .importExport) {
            Button(settings.t("importSettings")) { state.importSettings() }
            Button(settings.t("exportSettings")) { state.exportSettings() }
        }
        CommandGroup(replacing: .saveItem) {
            Button(settings.t("save")) { Task { await state.saveAll() } }
                .keyboardShortcut("s")
                .disabled(state.dirtyCount == 0 || state.isSaving)
        }
        CommandGroup(replacing: .undoRedo) {
            Button(settings.t("undo")) { state.undo() }
                .keyboardShortcut("z")
                .disabled(!state.canUndo)
            Button(settings.t("redo")) { state.redo() }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!state.canRedo)
        }
    }
}

/// Окно «О программе»: версия MetaFlow (из Info.plist) и версия встроенного ExifTool
@MainActor
func showAboutPanel() {
    Task {
        let exif = await ExifToolService.version() ?? "—"
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        let credits = NSAttributedString(
            string: "ExifTool \(exif)\nexiftool.org",
            attributes: [
                .font: NSFont.systemFont(ofSize: 11),
                .foregroundColor: NSColor.secondaryLabelColor,
                .paragraphStyle: para,
            ])
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
        NSApp.activate(ignoringOtherApps: true)
    }
}
