import SwiftUI
import AppKit

// MARK: - Цветные метки

enum Labels {
    static let colors: [Color] = [.red, .orange, .yellow, .green, .blue, .purple]
    /// Цветной кружок для пунктов меню (не шаблонное изображение, поэтому цвет сохраняется)
    static func dot(_ i: Int) -> NSImage {
        let img = NSImage(size: NSSize(width: 12, height: 12), flipped: false) { r in
            if i == 0 {
                NSColor.secondaryLabelColor.setStroke()
                let p = NSBezierPath(ovalIn: r.insetBy(dx: 1, dy: 1)); p.lineWidth = 1.2; p.stroke()
            } else {
                NSColor(colors[i - 1]).setFill()
                NSBezierPath(ovalIn: r.insetBy(dx: 0.5, dy: 0.5)).fill()
            }
            return true
        }
        img.isTemplate = false
        return img
    }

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
    @State private var open = false

    var body: some View {
        Button { open.toggle() } label: {
            Image(systemName: item.label == 0 ? "circle" : "circle.fill")
                .foregroundColor(item.label == 0 ? .secondary : Labels.colors[item.label - 1])
        }
        .buttonStyle(.plain)
        .help(settings.t("tipLabel"))
        .popover(isPresented: $open, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(0...6, id: \.self) { i in
                    Button { item.label = i; open = false } label: {
                        HStack(spacing: 8) {
                            Circle().fill(i == 0 ? Color.clear : Labels.colors[i - 1])
                                .overlay(Circle().stroke(Color.secondary, lineWidth: i == 0 ? 1.2 : 0))
                                .frame(width: 12, height: 12)
                            Text(settings.t(i == 0 ? "labelNone" : "labelColor\(i)"))
                            Spacer(minLength: 12)
                            if item.label == i { Image(systemName: "checkmark").font(.system(size: 11)) }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                }
            }
            .padding(6)
            .frame(minWidth: 170)
        }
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

// MARK: - Изменения файла на диске (проверяются только при сохранении)

enum FileStamp {
    static func mtime(_ url: URL) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }
}
