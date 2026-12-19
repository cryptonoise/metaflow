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
        // Системные пункты меню («Настройки…», «Скрыть», «Завершить») берут язык из этого списка при запуске:
        // так они совпадают с языком, выбранным в программе
        let lang = UserDefaults.standard.string(forKey: "language") ?? "ru"
        UserDefaults.standard.set([lang], forKey: "AppleLanguages")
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

        Settings {
            SettingsView()
                .environmentObject(settings)
                .environment(\.theme, settings.theme)
                .preferredColorScheme(settings.theme.isDark ? .dark : .light)
        }
    }
}

struct AppCommands: Commands {
    @ObservedObject var state: AppState
    @ObservedObject var settings: AppSettings

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button(settings.t("aboutApp")) { showAboutPanel() }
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
        let credits = NSMutableAttributedString()
        func add(_ text: String, link: String? = nil) {
            var a: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor, .paragraphStyle: para]
            if let link, let url = URL(string: link) { a[.link] = url; a[.foregroundColor] = NSColor.linkColor }
            credits.append(NSAttributedString(string: text, attributes: a))
        }
        add("ExifTool \(exif) · ")
        add("exiftool.org", link: "https://exiftool.org")
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits, .applicationVersion: short, .version: ""])
        NSApp.activate(ignoringOtherApps: true)
    }
}
