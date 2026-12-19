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
                    HoverRow(plain: true, action: { item.label = i; open = false }) {
                        HStack(spacing: 8) {
                            Circle().fill(i == 0 ? Color.clear : Labels.colors[i - 1])
                                .overlay(Circle().stroke(Color.secondary, lineWidth: i == 0 ? 1.2 : 0))
                                .frame(width: 12, height: 12)
                            Text(settings.t(i == 0 ? "labelNone" : "labelColor\(i)"))
                            Spacer(minLength: 12)
                            if item.label == i { Image(systemName: "checkmark").font(.system(size: 11)) }
                        }
                    }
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

    /// Слово проверяется на русском или английском в зависимости от букв (автоопределение языка по одному слову не работает)
    @MainActor static func wrong(_ phrase: String) -> Bool {
        if let c = cache[phrase] { return c }
        let checker = NSSpellChecker.shared
        let langs = checker.availableLanguages
        let bad = phrase.split(whereSeparator: { !$0.isLetter && $0 != "'" }).contains { w in
            let word = String(w)
            if word.count < 3 { return false }
            let cyrillic = word.unicodeScalars.contains { (0x0400...0x04FF).contains($0.value) }
            guard let lang = langs.first(where: { $0.hasPrefix(cyrillic ? "ru" : "en") }) else { return false }
            func misspelled(_ w: String) -> Bool {
                checker.checkSpelling(of: w, startingAt: 0, language: lang, wrap: false,
                                      inSpellDocumentWithTag: 0, wordCount: nil).location != NSNotFound
            }
            if !misspelled(word) { return false }
            // Слово с маленькой буквы (christmas, paris, москва) — не ошибка, если с большой буквы оно написано верно
            if word == word.lowercased(), let first = word.first {
                let capitalized = first.uppercased() + word.dropFirst()
                if !misspelled(capitalized) { return false }
            }
            return true
        }
        cache[phrase] = bad
        return bad
    }
}

func textWidth(_ s: String, size: CGFloat = 13, weight: NSFont.Weight = .regular) -> CGFloat {
    (s as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight)]).width
}

// MARK: - Изменения файла на диске (проверяются только при сохранении)

enum FileStamp {
    static func mtime(_ url: URL) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }
}

// MARK: - Наведение и нажатие

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

/// Строка списка во всплывающем окне: подсветка при наведении, клик по всей ширине
struct HoverRow<Content: View>: View {
    var plain = false
    let action: () -> Void
    @ViewBuilder let content: () -> Content
    @Environment(\.theme) var theme
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            content()
                .foregroundColor(theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 6)
                    .fill(hover ? theme.accent.opacity(0.3) : (plain ? Color.clear : theme.chip)))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.1), value: hover)
    }
}

/// Цветной кружок метки: увеличивается при наведении, сжимается при нажатии
struct LabelDot: View {
    let color: Color
    let selected: Bool
    let tip: String
    let action: () -> Void
    @Environment(\.theme) var theme
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Circle().fill(color).frame(width: 14, height: 14)
                .overlay(Circle().stroke(theme.text, lineWidth: selected ? 2 : 0))
                .overlay(Circle().stroke(theme.text.opacity(0.5), lineWidth: hover && !selected ? 1.5 : 0).padding(-2))
                .scaleEffect(hover ? 1.2 : 1)
        }
        .buttonStyle(PressStyle())
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.12), value: hover)
        .help(tip)
    }
}
