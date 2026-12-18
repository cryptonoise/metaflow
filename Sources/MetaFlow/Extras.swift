import SwiftUI
import AppKit

// MARK: - Цветные метки

enum Labels {
    static let colors: [Color] = [.red, .orange, .yellow, .green, .blue, .purple]
    static func get(_ path: String) -> Int {
        (UserDefaults.standard.dictionary(forKey: "labels") as? [String: Int])?[path] ?? 0
    }
    static func set(_ path: String, _ v: Int) {
        var d = (UserDefaults.standard.dictionary(forKey: "labels") as? [String: Int]) ?? [:]
        d[path] = v == 0 ? nil : v
        UserDefaults.standard.set(d, forKey: "labels")
    }
}

struct LabelMenu: View {
    @ObservedObject var item: MediaItem
    @EnvironmentObject var settings: AppSettings

    var body: some View {
        Menu {
            Button(settings.t("labelNone")) { item.label = 0 }
            ForEach(1...6, id: \.self) { i in
                Button { item.label = i } label: { Label(settings.t("labelColor\(i)"), systemImage: "circle.fill") }
            }
        } label: {
            Image(systemName: item.label == 0 ? "circle" : "circle.fill")
                .foregroundColor(item.label == 0 ? .secondary : Labels.colors[item.label - 1])
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(settings.t("tipLabel"))
    }
}

// MARK: - Пресеты ключевых слов

struct KeywordPreset: Codable, Identifiable {
    var id = UUID()
    var name: String
    var keywords: [String]
}

@MainActor
final class PresetStore: ObservableObject {
    static let shared = PresetStore()
    @Published var presets: [KeywordPreset] {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(presets), forKey: "keywordPresets") }
    }
    init() {
        presets = (UserDefaults.standard.data(forKey: "keywordPresets")
            .flatMap { try? JSONDecoder().decode([KeywordPreset].self, from: $0) }) ?? []
    }
}

struct PresetsMenu: View {
    @ObservedObject var item: MediaItem
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @ObservedObject private var store = PresetStore.shared

    private func targets() -> [MediaItem] {
        let sel = state.selectedItems
        return sel.count > 1 && sel.contains { $0.id == item.id } ? sel : [item]
    }

    private func apply(_ p: KeywordPreset, replace: Bool) {
        for t in targets() {
            var list = replace ? [] : t.values.keywords
            var seen = Set(list.map { $0.lowercased() })
            for k in p.keywords where seen.insert(k.lowercased()).inserted { list.append(k) }
            state.setKeywords(list, for: t)
        }
    }

    private func saveCurrent() {
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        let a = NSAlert()
        a.messageText = settings.t("presetName")
        a.accessoryView = field
        a.addButton(withTitle: settings.t("save"))
        a.addButton(withTitle: settings.t("cancel"))
        a.window.initialFirstResponder = field
        guard a.runModal() == .alertFirstButtonReturn else { return }
        let name = field.stringValue.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty { store.presets.append(KeywordPreset(name: name, keywords: item.values.keywords)) }
    }

    var body: some View {
        Menu {
            ForEach(store.presets) { p in
                Menu(p.name) {
                    Button(settings.t("presetAdd")) { apply(p, replace: false) }
                    Button(settings.t("presetReplace")) { apply(p, replace: true) }
                    Button(settings.t("presetDelete")) { store.presets.removeAll { $0.id == p.id } }
                }
            }
            if !store.presets.isEmpty { Divider() }
            Button(settings.t("presetSave")) { saveCurrent() }.disabled(item.values.keywords.isEmpty)
        } label: {
            Image(systemName: "tag.square")
                .font(.system(size: 12, weight: .bold))
                .frame(width: 22, height: 18)
                .background(RoundedRectangle(cornerRadius: Metrics.rButtonCompact).fill(theme.chip))
                .foregroundColor(theme.accent)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(settings.t("tipPresets"))
    }
}

// MARK: - Проверка орфографии

enum Spell {
    private static var cache: [String: Bool] = [:]
    @MainActor static func wrong(_ phrase: String) -> Bool {
        if let c = cache[phrase] { return c }
        let checker = NSSpellChecker.shared
        checker.automaticallyIdentifiesLanguages = true
        let bad = phrase.split(separator: " ").contains { w in
            !w.contains { $0.isNumber } && checker.checkSpelling(of: String(w), startingAt: 0).location != NSNotFound
        }
        cache[phrase] = bad
        return bad
    }
}

// MARK: - Изменения файла на диске в реальном времени

@MainActor enum Watch { static var timer: Timer? }

extension AppState {
    func startWatching() {
        guard Watch.timer == nil else { return }
        Watch.timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.checkDisk() }
        }
    }

    private func checkDisk() async {
        guard !isSaving else { return }
        let items = allLoadedItems
        let pairs = items.map { ($0.id, $0.url) }
        let stamps = await Task.detached { () -> [UUID: Date] in
            var r: [UUID: Date] = [:]
            for (id, url) in pairs {
                if let d = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date { r[id] = d }
            }
            return r
        }.value
        for item in items {
            guard let date = stamps[item.id] else { continue }
            guard let known = item.diskStamp else { item.diskStamp = date; continue }
            guard known != date, !item.changedOnDisk else { continue }
            if item.isModified { item.changedOnDisk = true } else { await rereadFromDisk(item) }
        }
    }

    func rereadFromDisk(_ item: MediaItem) async {
        if let all = try? await ExifToolService.read(urls: [item.url]), let m = all[item.url.path] {
            item.values = m
            item.saved = m
            item.pendingClear = false
        }
        item.diskStamp = (try? FileManager.default.attributesOfItem(atPath: item.url.path))?[.modificationDate] as? Date
        item.changedOnDisk = false
    }
}
