import SwiftUI
import AppKit

// MARK: - Язык

enum AppLanguage: String, CaseIterable, Identifiable {
    case ru, en
    var id: String { rawValue }
    var title: String { self == .ru ? "Русский" : "English" }
}

// MARK: - Темы

struct Theme: Identifiable, Equatable {
    let id: String
    let nameRu: String
    let nameEn: String
    let isDark: Bool
    let window: Color
    let sidebar: Color
    let card: Color
    let field: Color
    let chip: Color
    let accent: Color
    let text: Color
    let secondary: Color
    let border: Color
    /// Цвет полосы с именем файла; если не задан — берётся из акцентного цвета
    var headerOverride: Color? = nil

    var headerColor: Color { headerOverride ?? accent.opacity(isDark ? 0.20 : 0.16) }

    func name(_ lang: AppLanguage) -> String { lang == .ru ? nameRu : nameEn }

    /// Яркий цвет выделенной карточки (левая полоса и подсветка); подобран под каждую тему
    var selection: Color {
        switch id {
        case "light": return Color(hex: 0xFFB300)
        case "mint": return Color(hex: 0xF2A900)
        case "forest": return Color(hex: 0xFFD84D)
        case "sunset": return Color(hex: 0xFFE14D)
        case "sand": return Color(hex: 0x2E7DD7)
        default: return Color(hex: 0xFFD60A)
        }
    }

    static let dark = Theme(
        id: "dark", nameRu: "Тёмная", nameEn: "Dark", isDark: true,
        window: Color(hex: 0x262626), sidebar: Color(hex: 0x2B2B2B), card: Color(hex: 0x061A21),
        field: Color(hex: 0x2D3033), chip: Color(hex: 0x3A3D40), accent: Color(hex: 0x19B5C9),
        text: Color(hex: 0xE8E8E8), secondary: Color(hex: 0x8A9499), border: Color(hex: 0x3F5559))

    static let light = Theme(
        id: "light", nameRu: "Светлая", nameEn: "Light", isDark: false,
        window: Color(hex: 0xF2F3F5), sidebar: Color(hex: 0xE6E9ED), card: Color(hex: 0xFFFFFF),
        field: Color(hex: 0xF0F2F4), chip: Color(hex: 0xE1E6EB), accent: Color(hex: 0x0891A5),
        text: Color(hex: 0x1C1E21), secondary: Color(hex: 0x6B7580), border: Color(hex: 0xD0D5DB))

    static let mint = Theme(
        id: "mint", nameRu: "Мята", nameEn: "Mint", isDark: false,
        window: Color(hex: 0xF3F8F4), sidebar: Color(hex: 0xE3EFE7), card: Color(hex: 0xFCFEFC),
        field: Color(hex: 0xEDF5EF), chip: Color(hex: 0xD9EADF), accent: Color(hex: 0xE5786A),
        text: Color(hex: 0x22302A), secondary: Color(hex: 0x6B7F74), border: Color(hex: 0xC6DCCD),
        headerOverride: Color(hex: 0xD2E8E1))   // нежный аква-зелёный, не совпадает с коралловыми ключами

    static let forest = Theme(
        id: "forest", nameRu: "Лес", nameEn: "Forest", isDark: true,
        window: Color(hex: 0x141C17), sidebar: Color(hex: 0x18241D), card: Color(hex: 0x1E2D24),
        field: Color(hex: 0x142019), chip: Color(hex: 0x2C4435), accent: Color(hex: 0x6BCB77),
        text: Color(hex: 0xE4EFE6), secondary: Color(hex: 0x8FA797), border: Color(hex: 0x35523F))

    static let sunset = Theme(
        id: "sunset", nameRu: "Закат", nameEn: "Sunset", isDark: true,
        window: Color(hex: 0x2A1B1F), sidebar: Color(hex: 0x33212A), card: Color(hex: 0x3D2630),
        field: Color(hex: 0x2B1A22), chip: Color(hex: 0x55343F), accent: Color(hex: 0xFF8A5B),
        text: Color(hex: 0xFBE9E3), secondary: Color(hex: 0xC49A93), border: Color(hex: 0x6A4350))

    static let sand = Theme(
        id: "sand", nameRu: "Песок", nameEn: "Sand", isDark: false,
        window: Color(hex: 0xF4EDE1), sidebar: Color(hex: 0xEADFCC), card: Color(hex: 0xFFFBF2),
        field: Color(hex: 0xF1E8D6), chip: Color(hex: 0xE5D8BF), accent: Color(hex: 0xB4691F),
        text: Color(hex: 0x2E261B), secondary: Color(hex: 0x7C6E58), border: Color(hex: 0xD6C7A8))

    static let all: [Theme] = [.dark, .light, .mint, .forest, .sunset, .sand]

    // Цвета счётчиков
    static let good = Color(red: 0.25, green: 0.78, blue: 0.40)
    static let bad = Color(red: 0.95, green: 0.30, blue: 0.30)
    static let warn = Color(red: 0.98, green: 0.68, blue: 0.18)
    static let coral = Color(red: 1.0, green: 0.56, blue: 0.52)
    static let blue = Color(red: 0.22, green: 0.52, blue: 1.0)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme.dark
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

// MARK: - Настройки

final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private let d = UserDefaults.standard

    @Published var language: AppLanguage {
        didSet {
            d.set(language.rawValue, forKey: "language")
            d.set([language.rawValue], forKey: "AppleLanguages")   // системные пункты меню — после перезапуска
        }
    }
    @Published var themeID: String { didSet { d.set(themeID, forKey: "themeID") } }
    @Published var copyrightEnabled: Bool { didSet { d.set(copyrightEnabled, forKey: "copyrightEnabled") } }
    @Published var copyrightText: String { didSet { d.set(copyrightText, forKey: "copyrightText") } }
    @Published var favorites: [String] { didSet { d.set(favorites, forKey: "favorites") } }
    @Published var thumbSize: Double { didSet { d.set(thumbSize, forKey: "thumbSize") } }
    @Published var limitTitle: Int {
        didSet { if limitTitle < 1 { limitTitle = 1 }; d.set(limitTitle, forKey: "limitTitle") }
    }
    @Published var limitDescription: Int {
        didSet { if limitDescription < 1 { limitDescription = 1 }; d.set(limitDescription, forKey: "limitDescription") }
    }
    @Published var limitDuplicates = (UserDefaults.standard.object(forKey: "limitDuplicates") as? Int) ?? 4 {
        didSet { UserDefaults.standard.set(limitDuplicates, forKey: "limitDuplicates") }
    }
    @Published var limitKeywords: Int {
        didSet { if limitKeywords < 1 { limitKeywords = 1 }; d.set(limitKeywords, forKey: "limitKeywords") }
    }

    /// Панель инструментов (верхняя) и панель быстрого доступа (над списком файлов)
    @Published var toolbarLayout: [ToolbarEntry] { didSet { Self.saveLayout(toolbarLayout, key: "toolbarLayout") } }
    @Published var quickLayout: [ToolbarEntry] { didSet { Self.saveLayout(quickLayout, key: "quickLayout") } }
    /// Где показывать подпись кнопок: слева, справа или снизу
    @Published var labelPosition: LabelPosition { didSet { d.set(labelPosition.rawValue, forKey: "labelPosition") } }
    /// Масштаб блоков ключевых слов (1 = 100%)
    @Published var keywordScale: Double {
        didSet { d.set(keywordScale, forKey: "keywordScale") }
    }

    var theme: Theme { Theme.all.first { $0.id == themeID } ?? .dark }

    private init() {
        language = AppLanguage(rawValue: d.string(forKey: "language") ?? "") ?? .ru
        themeID = d.string(forKey: "themeID") ?? "dark"
        copyrightEnabled = d.bool(forKey: "copyrightEnabled")
        copyrightText = String((d.string(forKey: "copyrightText") ?? "").drop(while: { $0.isWhitespace }))
        favorites = d.stringArray(forKey: "favorites") ?? []
        thumbSize = (d.object(forKey: "thumbSize") as? Double) ?? 200
        limitTitle = max(1, (d.object(forKey: "limitTitle") as? Int) ?? Limits.defaultTitle)
        limitDescription = max(1, (d.object(forKey: "limitDescription") as? Int) ?? Limits.defaultDescription)
        limitKeywords = max(1, (d.object(forKey: "limitKeywords") as? Int) ?? Limits.defaultKeywords)
        var tb = Self.loadLayout("toolbarLayout") ?? ToolbarEntry.defaultToolbar()
        var qk = Self.loadLayout("quickLayout") ?? ToolbarEntry.defaultQuick()
        // Однократно: кнопка «Вид» переезжает с быстрой панели на панель инструментов
        if !d.bool(forKey: "viewMovedToToolbar") {
            if let i = qk.firstIndex(where: { $0.kind == .view }), !tb.contains(where: { $0.kind == .view }) {
                let entry = qk.remove(at: i)
                let at = tb.firstIndex(where: { $0.kind == .flexibleSpace }) ?? tb.count
                tb.insert(entry, at: at)
                Self.saveLayout(tb, key: "toolbarLayout")
                Self.saveLayout(qk, key: "quickLayout")
            }
            d.set(true, forKey: "viewMovedToToolbar")
        }
        // Однократно: кнопка «Перезаписать» появляется на панели слева от «Очистить»
        if !d.bool(forKey: "rewriteOnToolbar") {
            if !tb.contains(where: { $0.kind == .rewrite }) {
                let at = tb.firstIndex(where: { $0.kind == .clearMeta }) ?? tb.firstIndex(where: { $0.kind == .flexibleSpace }) ?? tb.count
                tb.insert(ToolbarEntry(kind: .rewrite, showLabel: true), at: at)
                Self.saveLayout(tb, key: "toolbarLayout")
            }
            d.set(true, forKey: "rewriteOnToolbar")
        }
        toolbarLayout = tb
        quickLayout = qk
        labelPosition = LabelPosition(rawValue: d.string(forKey: "labelPosition") ?? "") ?? .bottom
        keywordScale = min(1.6, max(0.8, (d.object(forKey: "keywordScale") as? Double) ?? 1.0))
        // Первый запуск с этой версией: Copyright, уже заданный в настройках, считается записанным (изменением он не показывается)
        if d.object(forKey: "copyrightBaseInit") == nil {
            copyrightBase = activeCopyright
            d.set(true, forKey: "copyrightBaseInit")
        }
    }

    /// Copyright, записанный в файлы при последнем полном сохранении (nil — не записывался).
    /// Любое добавление, изменение или очистка Copyright в настройках считается изменением метаданных всех файлов.
    var copyrightBase: String? {
        get { d.bool(forKey: "copyrightBaseSet") ? (d.string(forKey: "copyrightBase") ?? "") : nil }
        set { d.set(newValue != nil, forKey: "copyrightBaseSet"); d.set(newValue ?? "", forKey: "copyrightBase") }
    }

    // MARK: Панели инструментов

    private static func loadLayout(_ key: String) -> [ToolbarEntry]? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode([ToolbarEntry].self, from: data)
    }

    private static func saveLayout(_ list: [ToolbarEntry], key: String) {
        if let data = try? JSONEncoder().encode(list) { UserDefaults.standard.set(data, forKey: key) }
    }

    func entries(for bar: BarID) -> [ToolbarEntry] { bar == .toolbar ? toolbarLayout : quickLayout }

    /// Кнопка уже стоит на одной из панелей
    func isPlaced(_ kind: ToolbarKind) -> Bool {
        toolbarLayout.contains { $0.kind == kind } || quickLayout.contains { $0.kind == kind }
    }

    /// Ставит перетащенный элемент на панель: новый из редактора или переносит существующий
    func place(_ drag: ToolbarDrag, into bar: BarID, at index: Int) {
        var tb = toolbarLayout
        var qk = quickLayout
        var entry = ToolbarEntry(kind: drag.kind)
        var target = index

        if let id = drag.entryID {
            var found = false
            if let i = tb.firstIndex(where: { $0.id == id }) {
                entry = tb.remove(at: i)
                if bar == .toolbar && i < target { target -= 1 }
                found = true
            } else if let i = qk.firstIndex(where: { $0.id == id }) {
                entry = qk.remove(at: i)
                if bar == .quick && i < target { target -= 1 }
                found = true
            }
            if !found && !drag.kind.isSpacer && isPlaced(drag.kind) { return }
        } else if !drag.kind.isSpacer && isPlaced(drag.kind) {
            return
        }

        if bar == .toolbar {
            tb.insert(entry, at: min(max(target, 0), tb.count))
        } else {
            qk.insert(entry, at: min(max(target, 0), qk.count))
        }
        toolbarLayout = tb
        quickLayout = qk
    }

    func removeEntry(_ id: UUID) {
        toolbarLayout.removeAll { $0.id == id }
        quickLayout.removeAll { $0.id == id }
    }

    /// Показывает подписи сразу у всех кнопок обеих панелей или скрывает их
    func setAllLabels(_ show: Bool) {
        toolbarLayout = toolbarLayout.map { var e = $0; if e.kind.supportsLabel { e.showLabel = show }; return e }
        quickLayout = quickLayout.map { var e = $0; if e.kind.supportsLabel { e.showLabel = show }; return e }
    }

    func toggleLabel(_ id: UUID) {
        if let i = toolbarLayout.firstIndex(where: { $0.id == id }) { toolbarLayout[i].showLabel.toggle() }
        if let i = quickLayout.firstIndex(where: { $0.id == id }) { quickLayout[i].showLabel.toggle() }
    }

    func resetToolbars() {
        toolbarLayout = ToolbarEntry.defaultToolbar()
        quickLayout = ToolbarEntry.defaultQuick()
        labelPosition = .bottom
    }

    // MARK: Размер окна

    static func saveWindowSize(_ size: CGSize) {
        guard size.width > 100, size.height > 100 else { return }
        UserDefaults.standard.set(Double(size.width), forKey: "windowWidth")
        UserDefaults.standard.set(Double(size.height), forKey: "windowHeight")
    }

    static func savedWindowSize() -> CGSize? {
        let w = UserDefaults.standard.double(forKey: "windowWidth")
        let h = UserDefaults.standard.double(forKey: "windowHeight")
        guard w > 100, h > 100 else { return nil }
        return CGSize(width: w, height: h)
    }

    func addFavorite(_ url: URL) {
        let p = url.standardizedFileURL.path
        if !favorites.contains(p) { favorites.append(p) }
    }

    func resetLimits() {
        limitTitle = Limits.defaultTitle
        limitDescription = Limits.defaultDescription
        limitKeywords = Limits.defaultKeywords
    }

    func removeFavorite(_ path: String) {
        favorites.removeAll { $0 == path }
    }

    /// Текст copyright, который нужно писать в файлы (nil — тумблер выключен, поле не трогаем).
    /// Тумблер включён, а текста нет — возвращается пустая строка: поле в файлах перезаписывается пустотой.
    var activeCopyright: String? {
        guard copyrightEnabled else { return nil }
        return copyrightText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func t(_ key: String) -> String { Loc.t(key, language) }
    func t(_ key: String, _ args: CVarArg...) -> String {
        String(format: Loc.t(key, language), arguments: args)
    }
}

// MARK: - Импорт / экспорт настроек (JSON)

struct SettingsSnapshot: Codable {
    var version: Int?
    var language: String?
    var theme: String?
    var copyrightEnabled: Bool?
    var copyrightText: String?
    var limitTitle: Int?
    var limitDescription: Int?
    var limitKeywords: Int?
    var thumbSize: Double?
    var sidebarWidth: Double?
    var favorites: [String]?
    var windowWidth: Double?
    var windowHeight: Double?
    var toolbarLayout: [ToolbarEntry]?
    var quickLayout: [ToolbarEntry]?
    var labelPosition: String?
    var keywordScale: Double?
    var viewAll: Bool?
    var limitDuplicates: Int?
    var showKeywordNumbers: Bool?
    var cardMenuItems: String?
    var cardMenuTiles: String?
    var editorHeight: Double?
    var sidebarHidden: Bool?
    // 0.57: остальные нестандартные значения
    var spellCheck: Bool?
    var highlightTop10: Bool?
    var highlightDups: Bool?
    var colorTop10: String?      // пусто — цвет следует за темой
    var colorDup: String?
    var colorSpell: String?
    var favoritesPinned: Bool?
    var metaTableNameWidth: Double?
    var csvColumnWidths: String?
    var keywordPresets: [KeywordPreset]?
}

extension AppSettings {
    @MainActor
    func exportJSON() throws -> Data {
        let win = AppSettings.currentWindowSize() ?? AppSettings.savedWindowSize()
        let snap = SettingsSnapshot(
            version: 3,
            language: language.rawValue,
            theme: themeID,
            copyrightEnabled: copyrightEnabled,
            copyrightText: copyrightText,
            limitTitle: limitTitle,
            limitDescription: limitDescription,
            limitKeywords: limitKeywords,
            thumbSize: thumbSize,
            sidebarWidth: UserDefaults.standard.object(forKey: "sidebarWidth") as? Double ?? 250,
            favorites: favorites,
            windowWidth: win.map { Double($0.width) },
            windowHeight: win.map { Double($0.height) },
            toolbarLayout: toolbarLayout,
            quickLayout: quickLayout,
            labelPosition: labelPosition.rawValue,
            keywordScale: keywordScale,
            viewAll: UserDefaults.standard.object(forKey: "viewAllFiles") as? Bool ?? true,
            limitDuplicates: limitDuplicates,
            showKeywordNumbers: UserDefaults.standard.object(forKey: "showKeywordNumbers") as? Bool,
            cardMenuItems: UserDefaults.standard.object(forKey: "cardMenuItems") as? String,
            cardMenuTiles: UserDefaults.standard.object(forKey: "cardMenuTiles") as? String,
            editorHeight: UserDefaults.standard.object(forKey: "editorHeight") as? Double,
            sidebarHidden: UserDefaults.standard.object(forKey: "sidebarHidden") as? Bool,
            spellCheck: UserDefaults.standard.object(forKey: "spellCheck") as? Bool,
            highlightTop10: UserDefaults.standard.object(forKey: "highlightTop10") as? Bool,
            highlightDups: UserDefaults.standard.object(forKey: "highlightDups") as? Bool,
            colorTop10: UserDefaults.standard.object(forKey: "colorTop10") as? String,
            colorDup: UserDefaults.standard.object(forKey: "colorDup") as? String,
            colorSpell: UserDefaults.standard.object(forKey: "colorSpell") as? String,
            favoritesPinned: UserDefaults.standard.object(forKey: "favoritesPinned") as? Bool,
            metaTableNameWidth: UserDefaults.standard.object(forKey: TableWidths.metaNameKey) as? Double,
            csvColumnWidths: UserDefaults.standard.object(forKey: TableWidths.csvKey) as? String,
            keywordPresets: PresetStore.shared.presets.isEmpty ? nil : PresetStore.shared.presets)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try enc.encode(snap)
    }

    /// Применяет настройки из JSON. Значения, которых в файле нет, остаются прежними.
    @MainActor
    func importJSON(_ data: Data) throws {
        let s = try JSONDecoder().decode(SettingsSnapshot.self, from: data)
        if let v = s.language, let l = AppLanguage(rawValue: v) { language = l }
        if let v = s.theme, Theme.all.contains(where: { $0.id == v }) { themeID = v }
        if let v = s.copyrightEnabled { copyrightEnabled = v }
        if let v = s.copyrightText { copyrightText = String(v.drop(while: { $0.isWhitespace })) }
        if let v = s.limitDuplicates { limitDuplicates = max(1, v) }
        if let v = s.showKeywordNumbers { UserDefaults.standard.set(v, forKey: "showKeywordNumbers") }
        if let v = s.cardMenuItems { UserDefaults.standard.set(v, forKey: "cardMenuItems") }
        if let v = s.cardMenuTiles { UserDefaults.standard.set(v, forKey: "cardMenuTiles") }
        if let v = s.editorHeight { UserDefaults.standard.set(v, forKey: "editorHeight") }
        if let v = s.sidebarHidden { UserDefaults.standard.set(v, forKey: "sidebarHidden") }
        if let v = s.spellCheck { UserDefaults.standard.set(v, forKey: "spellCheck") }
        if let v = s.highlightTop10 { UserDefaults.standard.set(v, forKey: "highlightTop10") }
        if let v = s.highlightDups { UserDefaults.standard.set(v, forKey: "highlightDups") }
        // цвет: допустимы только пустое значение (следовать теме) или корректный #RRGGBB
        func validColor(_ v: String) -> Bool { v.isEmpty || (v.count == 7 && v.hasPrefix("#") && UInt32(v.dropFirst(), radix: 16) != nil) }
        if let v = s.colorTop10, validColor(v) { UserDefaults.standard.set(v, forKey: "colorTop10") }
        if let v = s.colorDup, validColor(v) { UserDefaults.standard.set(v, forKey: "colorDup") }
        if let v = s.colorSpell, validColor(v) { UserDefaults.standard.set(v, forKey: "colorSpell") }
        if let v = s.favoritesPinned { UserDefaults.standard.set(v, forKey: "favoritesPinned") }
        if let v = s.metaTableNameWidth { UserDefaults.standard.set(min(520, max(70, v)), forKey: TableWidths.metaNameKey) }
        if let v = s.csvColumnWidths { UserDefaults.standard.set(TableWidths.encode(TableWidths.decode(v)), forKey: TableWidths.csvKey) }
        if let v = s.keywordPresets { PresetStore.shared.presets = v }
        if let v = s.limitTitle { limitTitle = max(1, v) }
        if let v = s.limitDescription { limitDescription = max(1, v) }
        if let v = s.limitKeywords { limitKeywords = max(1, v) }
        if let v = s.thumbSize { thumbSize = min(320, max(100, v)) }
        if let v = s.sidebarWidth { UserDefaults.standard.set(min(480, max(180, v)), forKey: "sidebarWidth") }
        if let v = s.favorites { favorites = v }
        if let v = s.toolbarLayout { toolbarLayout = v }
        if let v = s.quickLayout { quickLayout = v }
        if let v = s.labelPosition, let p = LabelPosition(rawValue: v) { labelPosition = p }
        if let v = s.keywordScale { keywordScale = min(1.6, max(0.8, v)) }
        if let v = s.viewAll { AppState.shared.viewAll = v }
        if let w = s.windowWidth, let h = s.windowHeight {
            AppSettings.saveWindowSize(CGSize(width: w, height: h))
            AppSettings.applyWindowSize(CGSize(width: w, height: h))
        }
    }

    /// Размер содержимого главного окна
    @MainActor
    static func currentWindowSize() -> CGSize? {
        NSApp.windows.first { $0.isVisible && $0.canBecomeMain }?.contentView?.frame.size
    }

    /// Меняет размер главного окна (в пределах экрана и минимального размера)
    @MainActor
    static func applyWindowSize(_ size: CGSize) {
        guard let w = NSApp.windows.first(where: { $0.isVisible && $0.canBecomeMain }) else { return }
        let screen = w.screen?.visibleFrame.size ?? CGSize(width: 3000, height: 2000)
        let fixed = CGSize(width: min(max(size.width, 900), screen.width),
                           height: min(max(size.height, 560), screen.height))
        w.setContentSize(fixed)
    }
}

// MARK: - Локализация (RU / EN)

enum Loc {
    static func t(_ key: String, _ lang: AppLanguage) -> String {
        guard let pair = table[key] else { return key }
        return lang == .ru ? pair.0 : pair.1
    }

    static let table: [String: (String, String)] = [
        "favorites": ("Избранное", "Favorites"),
        "opened": ("Контент", "Content"),
        "title": ("Заголовок", "Title"),
        "description": ("Описание", "Description"),
        "keywords": ("Ключевые слова", "Keywords"),
        "addKeyword": ("Добавить слово…", "Add keyword…"),
        "save": ("Сохранить", "Save"),
        "undo": ("Отменить", "Undo"),
        "redo": ("Повторить", "Redo"),
        "openFolder": ("Открыть…", "Open…"),
        "addFavorite": ("Добавить в избранное…", "Add Favorite…"),
        "addToFavorites": ("Добавить в избранное", "Add to Favorites"),
        "removeFromFavorites": ("Убрать из избранного", "Remove from Favorites"),
        "closeFolder": ("Закрыть папку", "Close Folder"),
        "showInFinder": ("Показать в Finder", "Show in Finder"),
        "itemsCount": ("Файлов: %d", "Items: %d"),
        "modifiedCount": ("Изменено: %d", "Modified: %d"),
        "noChanges": ("Нет изменений", "No changes"),
        "placeholderTitle": ("Перетащите файлы или папки сюда", "Drop files or folders here"),
        "placeholderText": ("", ""),
        "emptyFolder": ("В папке нет файлов JPG, JPEG, MOV, MP4", "No JPG, JPEG, MOV or MP4 files in this folder"),
        "loading": ("Чтение метаданных…", "Reading metadata…"),
        "saving": ("Сохранение %d из %d…", "Saving %d of %d…"),
        "saved": ("Сохранено: %d", "Saved: %d"),
        "saveFailed": ("Не удалось сохранить: %d", "Failed to save: %d"),
        "unsavedTitle": ("Изменения не сохранены", "Changes not saved"),
        "unsavedMessage": ("Изменено файлов: %d\nСохранить перед продолжением?", "%d file(s) modified\nSave before continuing?"),
        "dontSave": ("Не сохранять", "Don’t Save"),
        "cancel": ("Отмена", "Cancel"),
        "exiftoolMissing": ("ExifTool не найден внутри приложения", "ExifTool was not found inside the app"),
        "settingsLanguage": ("Язык", "Language"),
        "settingsTheme": ("Цветовая тема", "Color theme"),
        "settingsCopyright": ("Copyright", "Copyright"),
        "settingsCopyrightToggle": ("Записывать Copyright в файлы", "Write Copyright into files"),
        "settingsCopyrightPlaceholder": ("Copyright", "Copyright"),
        "chooseFolder": ("Выберите папку", "Choose a folder"),
        "chooseFilesOrFolders": ("Выберите файлы или папки", "Choose files or folders"),
        "choose": ("Выбрать", "Choose"),
        "selectAll": ("Выделить все", "Select all"),
        "selectedCount": ("Выбрано: %d", "Selected: %d"),
        "importCSV": ("Импорт из CSV", "Import from CSV"),
        "importCSVTip": ("Импорт метаданных из CSV-файла (в файлы не сохраняется, пока вы не нажмёте «Сохранить»)", "Import metadata from a CSV file (not written to files until you press Save)"),
        "exportCSV": ("Экспорт в CSV", "Export to CSV"),
        "exportCSVTip": ("Экспорт в CSV: метаданные выбранных файлов (или всех показанных)", "Export to CSV: metadata of the selected (or all shown) files"),
        "clearSelected": ("Очистить метаданные выбранных файлов", "Clear metadata of selected files"),
        "tipRewrite": ("Перезаписать метаданные выбранных файлов (даже если они не менялись)", "Rewrite the metadata of the selected files (even if unchanged)"),
        "rewrittenMany": ("Перезаписано файлов: %d", "Files rewritten: %d"),
        "csvNoItems": ("Сначала добавьте файлы или папки, к которым относится CSV", "Add the files or folders the CSV refers to first"),
        "clearConfirmTitle": ("Очистить метаданные для выбранных файлов?", "Clear metadata for the selected files?"),
        "clearConfirmText": ("Файлов: %d. Будут очищены только заголовок, описание, ключевые слова и copyright. Остальные метаданные не затрагиваются. В файлах изменения применятся после нажатия «Сохранить».",
                             "Files: %d. Only title, description, keywords and copyright will be cleared. Other metadata stays untouched. Changes are written to the files when you press Save."),
        "clearAction": ("Очистить", "Clear"),
        "clearing": ("Очистка метаданных…", "Clearing metadata…"),
        "cleared": ("Очищено в программе: %d. Применится при сохранении", "Cleared in the app: %d. Applied on Save"),
        "rewrite": ("Перезаписать метаданные в файл", "Rewrite metadata into the file"),
        "rewritten": ("Записано в файл: %@", "Written to file: %@"),
        "copyField": ("Копировать поле", "Copy field"),
        "tipCounter": ("Использовано / лимит. Красный — лимит превышен", "Used / limit. Red means over the limit"),
        "mdTitle": ("Все метаданные файла — %@", "All metadata of %@"),
        "clearField": ("Очистить поле", "Clear field"),
        "csvImported": ("Импортировано из CSV: %d, не найдено среди загруженных файлов: %d", "Imported from CSV: %d, not found among loaded files: %d"),
        "csvNoFilename": ("В CSV не найден столбец Filename", "No Filename column found in the CSV"),
        "csvReadError": ("Не удалось прочитать CSV", "Could not read the CSV"),
        "csvExported": ("Экспортировано в CSV: %d", "Exported to CSV: %d"),
        "copyMeta": ("Копировать", "Copy"),
        "pasteMeta": ("Вставить", "Paste"),
        "tipSelectFile": ("Выбрать файл", "Select file"),
        "tipRemoveKeyword": ("Удалить слово", "Remove keyword"),
        "keywordExists": ("Такое слово уже есть в списке", "This keyword is already in the list"),
        "tipUndo": ("Отменить последнее изменение (⌘Z)", "Undo the last change (⌘Z)"),
        "tipRedo": ("Повторить отменённое изменение (⇧⌘Z)", "Redo the undone change (⇧⌘Z)"),
        "tipSave": ("Сохранить все изменения в файлы (⌘S)", "Save all changes to files (⌘S)"),
        "tipOpenFolder": ("Открыть файлы или папки с фото и видео (⌘O)", "Open files or folders with photos and videos (⌘O)"),
        "tipAddFavorite": ("Добавить папку в избранное", "Add a folder to Favorites"),
        "tipAddFolder": ("Открыть папку", "Open a folder"),
        "looseFilesTip": ("Только добавленные файлы из этой папки", "Only the files you added from this folder"),
        "removeFromList": ("Убрать из списка", "Remove from list"),
        "findReplace": ("Найти и заменить", "Find and Replace"),
        "tipFindReplace": ("Найти и заменить текст в метаданных (в выбранных или во всех показанных файлах)", "Find and replace text in metadata (selected or all shown files)"),
        "findLabel": ("Искать:", "Find:"),
        "replaceLabel": ("Заменить на:", "Replace with:"),
        "searchScope": ("Область поиска", "Search in"),
        "scopeTitles": ("Заголовки", "Titles"),
        "scopeDescriptions": ("Описания", "Descriptions"),
        "scopeKeywords": ("Ключевые слова", "Keywords"),
        "matchCase": ("Учитывать регистр букв", "Match case"),
        "wholeWords": ("Только целые слова", "Whole words only"),
        "replaceTarget": ("Будет применено к файлам: %d", "Will be applied to files: %d"),
        "replaceResult": ("Заменено вхождений: %d, файлов: %d", "Replacements: %d, files: %d"),
        "nothingFound": ("Ничего не найдено", "Nothing found"),
        "appendToEnd": ("Добавление текста в конец полей", "Append Text to Fields"),
        "tipAppend": ("Добавить текст в конец полей выбранных файлов", "Append text to the fields of the selected files"),
        "appendHint": ("Текст будет добавлен в конец заголовка и описания каждого выбранного файла. Ключевые слова через запятую.", "The text is appended to the end of every selected file’s title and description. Keywords are comma-separated."),
        "appendSelected": ("Выбрано файлов: %d", "Selected files: %d"),
        "position": ("Позиция", "Position"),
        "apply": ("Применить", "Apply"),
        "appendResult": ("Добавлено в файлов: %d", "Appended to files: %d"),
        "tabAppearance": ("Оформление", "Appearance"),
        "tabCopyright": ("Copyright", "Copyright"),
        "tabLimits": ("Лимиты", "Limits"),
        "limitsHint": ("Выше лимита счётчик становится красным. «Дубли ключевых слов»: сколько раз одно слово может повторяться, учитываются только ключевые слова.", "A counter turns red above its limit. Keyword duplicates: how many times a word may repeat; only keywords are counted."),
        "resetLimits": ("Сбросить по умолчанию", "Reset to defaults"),
        "aboutApp": ("О программе…", "About…"),
        "copyGroup": ("Копировать", "Copy"),
        "fileName": ("Имя файла", "File Name"),
        "separatorName": ("— разделитель —", "— separator —"),
        "tabMenu": ("Контекстное меню", "Context Menu"),
        "menuDragHint": ("Перетаскивайте пункты меню, чтобы поменять их позиции", "Drag menu items to reorder them"),
        "kwNumbers": ("Показывать нумерацию ключевых слов", "Show keyword numbers"),
        "tabFields": ("Редактор полей", "Fields"),
        "tabInfo": ("Сведения о файле", "File info"),
        "infoPath": ("Путь", "Path"),
        "infoSize": ("Размер", "Size"),
        "infoCreated": ("Создан", "Created"),
        "infoModified": ("Изменён", "Modified"),
        "infoDuration": ("Длительность", "Duration"),
        "infoVideoCodec": ("Видеокодек", "Video codec"),
        "infoAudioCodec": ("Аудиокодек", "Audio codec"),
        "infoResolution": ("Разрешение", "Resolution"),
        "infoFrameRate": ("Фреймрейт", "Frame rate"),
        "duplicates": ("Дубли ключевых слов", "Keyword duplicates"),
        "filterAll": ("Все", "All"),
        "filterModified": ("Изменённые", "Modified"),
        "filterNoKeywords": ("Без ключей", "No keywords"),
        "filterOver": ("Сверх лимита", "Over limit"),
        "tipFilter": ("Быстрый фильтр списка файлов", "Quick file list filter"),
        "labelColor1": ("Красная", "Red"),
        "labelColor2": ("Оранжевая", "Orange"),
        "labelColor3": ("Жёлтая", "Yellow"),
        "labelColor4": ("Зелёная", "Green"),
        "labelColor5": ("Синяя", "Blue"),
        "labelColor6": ("Фиолетовая", "Purple"),
        "labelNone": ("Без метки", "No label"),
        "tipLabel": ("Цветная метка файла. Фильтр по цвету — над списком", "Color label. Filter by color above the list"),
        "presetName": ("Название пресета", "Preset name"),
        "presetAdd": ("Добавить к ключевым словам", "Add to keywords"),
        "presetReplace": ("Заменить ключевые слова", "Replace keywords"),
        "presetDelete": ("Удалить пресет", "Delete preset"),
        "presetSave": ("Сохранить ключевые слова как пресет…", "Save keywords as preset…"),
        "tipPresets": ("Пресеты ключевых слов. Применяются ко всем выбранным карточкам, если выбрано несколько", "Keyword presets. Applied to all selected cards when several are selected"),
        "spellCheck": ("Проверка орфографии", "Spell check"),
        "diskChanged": ("Файл изменён вне программы", "File was changed outside the app"),
        "reread": ("Перечитать", "Reload"),
        "tipLimitTitle": ("Максимум символов в заголовке. Выше счётчик краснеет", "Maximum title length. The counter turns red above it"),
        "tipLimitDescription": ("Максимум символов в описании. Выше счётчик краснеет", "Maximum description length. The counter turns red above it"),
        "tipLimitKeywords": ("Максимум ключевых слов. Выше счётчик краснеет", "Maximum number of keywords. The counter turns red above it"),
        "tipLimitDuplicates": ("Сколько раз слово может повторяться в ключевых словах (с формами и в составе фраз). Больше — слова подсвечиваются красным", "How many times a word may repeat across keywords (including forms and phrases). More highlights them in red"),
        "diskTitle": ("Файлы изменены вне программы", "Files changed outside the app"),
        "diskMessage": ("С момента загрузки эти файлы были изменены другой программой. Сохранение перезапишет их метаданные.", "These files were modified by another app since they were loaded. Saving will overwrite their metadata."),
        "diskOverwrite": ("Перезаписать", "Overwrite"),
        "diskSkip": ("Пропустить эти файлы", "Skip these files"),
        "labelsMenuName": ("Метки", "Labels"),
        "filterEmpty": ("Пустые", "Empty"),
        "filterNoKeywordsFull": ("Без ключевых слов", "No keywords"),
        "filterPhoto": ("Фото", "Photos"),
        "filterVideo": ("Видео", "Videos"),
        "tipFilterMenu": ("Выбрать фильтр списка файлов. Поиск работает внутри выбранного фильтра", "Choose a file list filter. Search works inside the chosen filter"),
        "tipFilterQuick": ("Показать только эти файлы. Повторный клик сбрасывает фильтр. Поиск работает внутри фильтра", "Show only these files. Click again to reset. Search works inside the filter"),
        "tipFilterLabel": ("Показать файлы с меткой: %@. Повторный клик сбрасывает фильтр", "Show files with label: %@. Click again to reset"),
        "menuRemove": ("Убрать из меню", "Remove from menu"),
        "menuAddItem": ("Добавить пункт", "Add item"),
        "menuAddTile": ("Добавить в «Копировать»", "Add to Copy"),
        "trayHint": ("Перетащите пункт из лотка в меню. Чтобы убрать пункт, перетащите его обратно сюда", "Drag an item from the tray into the menu. Drag it back here to remove it"),
        "menuDropHere": ("Перетащите кнопку сюда", "Drop a button here"),
        "csvPreviewTitle": ("Предпросмотр экспорта в CSV", "CSV export preview"),
        "csvExportBtn": ("Экспорт", "Export"),
        "removeFromListMenu": ("Убрать из списка", "Remove from list"),
        "kwTop10": ("Подсвечивать топ-10 ключевых слов", "Highlight the top 10 keywords"),
        "tipPinFavorites": ("Закрепить «Избранное»: блок останется на месте при прокрутке папок", "Pin Favorites: the block stays in place while folders scroll"),
        "tipUnpinFavorites": ("Открепить «Избранное»: блок будет прокручиваться вместе с папками", "Unpin Favorites: the block scrolls together with the folders"),
        "kwDups": ("Подсвечивать дубли", "Highlight duplicates"),
        "colorApply": ("ОК", "OK"),
        "colorTip": ("Выбрать цвет: готовые цвета или цветовой круг", "Choose a color: presets or the color wheel"),
        "colorReset": ("Сброс", "Reset"),
        "tipShowSidebar": ("Показать сайдбар", "Show the sidebar"),
        "options": ("Опции", "Options"),
        "tipResizeSidebar": ("Потяните, чтобы изменить ширину сайдбара. Двойной клик скроет его", "Drag to resize the sidebar. Double-click to hide it"),
        "importSettings": ("Импорт настроек…", "Import Settings…"),
        "exportSettings": ("Экспорт настроек…", "Export Settings…"),
        "settingsImported": ("Настройки импортированы", "Settings imported"),
        "settingsExported": ("Настройки экспортированы", "Settings exported"),
        "settingsImportError": ("Не удалось прочитать файл настроек", "Could not read the settings file"),
        "openEditor": ("Открыть в редакторе", "Open in Editor"),
        "tipOpenEditor": ("Двойной клик: открыть редактор файла", "Double-click to open the file editor"),
        "tipPrev": ("Предыдущий файл (←)", "Previous file (←)"),
        "tipNext": ("Следующий файл (→)", "Next file (→)"),
        "tipEditorSave": ("Сохранить изменения в файлы и закрыть редактор (⌘Return)", "Save changes to the files and close the editor (⌘Return)"),
        "tipEditorCancel": ("Отменить изменения, сделанные в редакторе, и закрыть его (Esc)", "Discard the changes made in the editor and close it (Esc)"),
        "mixedContent": ("Содержимое разное", "Contents differ"),
        "tipClose": ("Закрыть редактор (Esc)", "Close the editor (Esc)"),
        "tipZoomIn": ("Увеличить", "Zoom in"),
        "tipZoomOut": ("Уменьшить", "Zoom out"),
        "tipZoomReset": ("Сбросить масштаб", "Reset zoom"),
        "kindPhoto": ("Фото", "Photo"),
        "kindVideo": ("Видео", "Video"),
        "viewAll": ("Все папки", "All Folders"),
        "viewNested": ("Выбранная папка", "Selected Folder"),
        "tipViewMode": ("Вид: «Все папки» — файлы всех добавленных папок, «Выбранная папка» — только активной", "View: All Folders shows every added folder, Selected Folder only the active one"),
        "limitAlertTitle": ("Превышены лимиты", "Limits exceeded"),
        "limitAlertText": ("Файлов с превышенными лимитами: %d. Сохранить их всё равно?", "Files over the limits: %d. Save them anyway?"),
        "saveAnyway": ("Сохранить всё равно", "Save anyway"),
        "limTitle": ("заголовок %d из %d", "title %d of %d"),
        "limDescription": ("описание %d из %d", "description %d of %d"),
        "limKeywords": ("ключевые слова %d из %d", "keywords %d of %d"),
        "busyWriting": ("Запись метаданных в файлы…", "Writing metadata to files…"),
        "editorCounter": ("%d из %d", "%d of %d"),
        "back": ("Назад", "Back"),
        "tipBack": ("Вернуться в основное окно без сохранения изменений, сделанных в редакторе (Esc)", "Return to the main window without saving the changes made in the editor (Esc)"),
        "tipSelectAll": ("Выделить все файлы / снять выделение", "Select all files / deselect"),
        "showInFinderMenu": ("Показать в проводнике", "Show in Finder"),
        "settingsThumb": ("Размер превью", "Thumbnail size"),
        "settingsThumbHint": ("Чем меньше превью, тем быстрее работает программа и прокручивается список.",
                              "Smaller thumbnails make the app and scrolling faster."),
        "viewMenu": ("Вид", "View"),
        "settingsMenu": ("Настройки…", "Settings…"),
        "settingsTitle": ("Настройки", "Settings"),
        "mdCopyAll": ("Копировать все", "Copy All"),
        "mdCopied": ("Скопировано", "Copied"),
        "copyrightSet": ("В файлы будет записано:", "Will be written to files:"),
        "copyrightEmpty": ("Поле Copyright в файлах будет очищено", "The Copyright field in files will be cleared"),
        "copyrightLeadingSpace": ("Текст не может начинаться с пробела", "Text cannot start with a space"),
        "ctxCopy": ("Копировать все поля", "Copy All Fields"),
        "ctxPaste": ("Вставить все поля", "Paste All Fields"),
        "ctxEdit": ("Редактировать", "Edit"),
        "ctxAllMeta": ("Показать все метаданные", "Show All Metadata"),
        "mdFieldName": ("Поле", "Field"),
        "mdValue": ("Параметр", "Value"),
        "mdClose": ("Закрыть", "Close"),
        "mdLoading": ("Чтение метаданных…", "Reading metadata…"),
        "mdEmpty": ("Метаданных не найдено", "No metadata found"),
        "mdGroup": ("Группа", "Group"),
        "labelsShowAll": ("Показать подписи", "Show Labels"),
        "labelsHideAll": ("Скрыть подписи", "Hide Labels"),
        "customize": ("Настроить…", "Customize…"),
        "showLabel": ("Показать подпись", "Show Label"),
        "toolbarEditorTitle": ("Настройка панелей", "Customize Toolbars"),
        "tbEditorHint": ("Перетаскивайте кнопки на панель инструментов или на панель быстрых инструментов (над списком файлов), меняйте их местами. Чтобы убрать кнопку с панели, перетащите её обратно в эту область.",
                         "Drag buttons onto the toolbar or the quick-access bar (above the file list) and rearrange them. To remove a button, drag it back into this area."),
        "tbLabelPosition": ("Подпись кнопок:", "Button labels:"),
        "labelLeft": ("Слева", "Left"),
        "labelRight": ("Справа", "Right"),
        "labelBottom": ("Снизу", "Below"),
        "tbReset": ("По умолчанию", "Restore Defaults"),
        "done": ("Готово", "Done"),
        "tbOpenFolder": ("Открыть", "Open"),
        "tbFindReplace": ("Найти и заменить", "Find & Replace"),
        "tbAppend": ("Добавить в конец", "Append"),
        "tbImportCSV": ("Импорт из CSV", "Import from CSV"),
        "tbExportCSV": ("Экспорт в CSV", "Export to CSV"),
        "tbClearMeta": ("Очистить", "Clear"),
        "tbRewrite": ("Перезаписать", "Rewrite"),
        "tbUndo": ("Отменить", "Undo"),
        "tbRedo": ("Повторить", "Redo"),
        "tbSave": ("Сохранить", "Save"),
        "tbView": ("Вид", "View"),
        "tbSearch": ("Строка поиска", "Search Field"),
        "tbSeparator": ("Разделитель", "Separator"),
        "tbSpace": ("Интервал", "Space"),
        "tbFlexible": ("Гибкий интервал", "Flexible Space"),
        "searchAll": ("Все", "All"),
        "searchSelected": ("Выбранные", "Selected"),
        "searchEmpty": ("Пустые", "Empty"),
        "searchPhoto": ("Фото", "Photos"),
        "searchVideo": ("Видео", "Videos"),
        "searchPlaceholder": ("Поиск по заголовку, описанию, ключевым словам…", "Search title, description, keywords…"),
        "searchEmptyHint": ("Файлы без заголовка, описания и ключевых слов", "Files without title, description and keywords"),
        "folderClosed": ("Папка %@ закрыта", "Folder %@ closed"),
        "undoClose": ("Отменить", "Undo"),
        "settingsKeywordSize": ("Размер блоков ключевых слов", "Keyword block size"),
        "settingsKeywordHint": ("Меняет размер блоков ключевых слов в карточках и в редакторе.", "Changes the size of keyword blocks in cards and in the editor."),
        "modifiedDot": ("Есть несохранённые изменения", "Has unsaved changes"),
        "tipPlay": ("Воспроизвести", "Play"),
        "tipPause": ("Пауза", "Pause"),
    ]
}
