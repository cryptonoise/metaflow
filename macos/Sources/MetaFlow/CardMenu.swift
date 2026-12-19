import SwiftUI
import AppKit

// MARK: - Порядок меню карточки и группы плиток

enum CardMenu {
    static let items = "edit,sep,copyAll,pasteAll,sep,group,sep,labels,sep,meta,finder,remove"
    /// Одноразовая миграция старых сохранённых порядков: добавляет «метки» и разделитель после них
    static func normalize(_ s: String) -> String {
        var ids = s.components(separatedBy: ",").filter { !$0.isEmpty }
        let d = UserDefaults.standard
        if !d.bool(forKey: "cardMenuMigrated3") {
            if !ids.contains("labels") { ids.insert("labels", at: ids.firstIndex(of: "meta") ?? ids.count) }
            if let i = ids.firstIndex(of: "labels"), i + 1 < ids.count, ids[i + 1] != "sep" { ids.insert("sep", at: i + 1) }
            d.set(ids.joined(separator: ","), forKey: "cardMenuItems")
            d.set(true, forKey: "cardMenuMigrated3")
        }
        if !d.bool(forKey: "cardMenuMigrated4") {
            if !ids.contains("remove") { ids.append("remove") }
            d.set(ids.joined(separator: ","), forKey: "cardMenuItems")
            d.set(true, forKey: "cardMenuMigrated4")
        }
        return ids.joined(separator: ",")
    }
    static let tiles = "title,description,keywords,name"
    static let names = ["edit": "ctxEdit", "copyAll": "ctxCopy", "pasteAll": "ctxPaste", "group": "copyGroup", "labels": "labelsMenuName",
                        "meta": "ctxAllMeta", "remove": "removeFromListMenu", "finder": "showInFinderMenu", "sep": "separatorName",
                        "title": "title", "description": "description", "keywords": "keywords", "name": "fileName"]
}

/// Плитка группы: иконка и подпись по центру, при наведении — ровное акцентное выделение
final class MenuTileView: NSView {
    private var run: () -> Void = {}
    private var label = ""
    private var symbol = ""
    private var hover = false

    convenience init(_ e: MenuEntry, frame: NSRect) {
        self.init(frame: frame)
        run = e.action
        label = e.title
        symbol = e.icon
    }

    override var acceptsFirstResponder: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }
    override func mouseEntered(with event: NSEvent) { hover = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hover = false; needsDisplay = true }

    override func mouseUp(with event: NSEvent) {
        guard bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        let action = run
        enclosingMenuItem?.menu?.cancelTracking()
        DispatchQueue.main.async { action() }
    }

    override func draw(_ dirty: NSRect) {
        let box = bounds.insetBy(dx: 4, dy: 2)
        if hover {
            NSColor.controlAccentColor.setFill()
            NSBezierPath(roundedRect: box, xRadius: 6, yRadius: 6).fill()
        }
        let color: NSColor = hover ? .white : .labelColor
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: color]
        let text = label as NSString
        let ts = text.size(withAttributes: attrs)
        let block = 16 + 4 + ts.height
        let top = box.midY - block / 2
        if let img = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 14, weight: .regular)) {
            let tinted = img.copy() as! NSImage
            tinted.lockFocus()
            color.set()
            NSRect(origin: .zero, size: tinted.size).fill(using: .sourceAtop)
            tinted.unlockFocus()
            tinted.isTemplate = false
            let w = tinted.size.width, h = tinted.size.height
            tinted.draw(in: NSRect(x: box.midX - w / 2, y: top + (16 - h) / 2, width: w, height: h),
                        from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
        text.draw(at: NSPoint(x: box.midX - ts.width / 2, y: top + 20), withAttributes: attrs)
    }

    override var isFlipped: Bool { true }
}

/// Ряд цветных кружков-меток: клик ставит метку, повторный клик по выбранной снимает её
final class LabelsMenuView: NSView {
    private let item: MediaItem
    private let state: AppState
    private let d: CGFloat = 16, gap: CGFloat = 9
    private var hoverIdx: Int?
    private var pressIdx: Int?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    private func index(_ e: NSEvent) -> Int? {
        let p = convert(e.locationInWindow, from: nil)
        return (0..<6).first { rect($0).insetBy(dx: -4, dy: -6).contains(p) }
    }
    override func mouseMoved(with e: NSEvent) { hoverIdx = index(e); needsDisplay = true }
    override func mouseExited(with e: NSEvent) { hoverIdx = nil; needsDisplay = true }
    override func mouseDown(with e: NSEvent) { pressIdx = index(e); needsDisplay = true }

    init(item: MediaItem, state: AppState, width: CGFloat) {
        self.item = item
        self.state = state
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 30))
    }
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func rect(_ i: Int) -> NSRect {
        let total = 6 * d + 5 * gap
        return NSRect(x: (bounds.width - total) / 2 + CGFloat(i) * (d + gap), y: (bounds.height - d) / 2, width: d, height: d)
    }

    override func draw(_ dirty: NSRect) {
        for i in 0..<6 {
            let color = NSColor(Labels.colors[i])
            var r = rect(i)
            if pressIdx == i { r = r.insetBy(dx: 1.5, dy: 1.5) } else if hoverIdx == i { r = r.insetBy(dx: -2, dy: -2) }
            color.setFill()
            NSBezierPath(ovalIn: r).fill()
            if item.label == i + 1 || hoverIdx == i {
                color.withAlphaComponent(item.label == i + 1 ? 1 : 0.55).setStroke()
                let ring = NSBezierPath(ovalIn: r.insetBy(dx: -3.5, dy: -3.5))
                ring.lineWidth = 1.5
                ring.stroke()
            }
        }
    }

    override func mouseUp(with event: NSEvent) {
        pressIdx = nil
        needsDisplay = true
        let p = convert(event.locationInWindow, from: nil)
        guard let i = (0..<6).first(where: { rect($0).insetBy(dx: -4, dy: -6).contains(p) }) else { return }
        let value = item.label == i + 1 ? 0 : i + 1
        let sel = state.selectedItems
        let targets = sel.count > 1 && sel.contains { $0.id == item.id } ? sel : [item]
        enclosingMenuItem?.menu?.cancelTracking()
        DispatchQueue.main.async { targets.forEach { $0.label = value } }
    }
}

/// Группа: заголовок и плитки по две в ряд
@MainActor
func menuGroupView(_ e: MenuEntry, width: CGFloat) -> NSView {
    let rows = (e.group.count + 1) / 2
    let tile: CGFloat = 52
    let view = NSView(frame: NSRect(x: 0, y: 0, width: width, height: CGFloat(rows) * tile + 24))
    let head = NSTextField(labelWithString: e.title)
    head.font = .boldSystemFont(ofSize: 11)
    head.textColor = .secondaryLabelColor
    head.frame = NSRect(x: 16, y: view.frame.height - 20, width: width - 32, height: 16)
    view.addSubview(head)
    let w = (width - 16) / 2
    for (i, entry) in e.group.enumerated() {
        let frame = NSRect(x: 8 + CGFloat(i % 2) * w, y: CGFloat(rows - 1 - i / 2) * tile, width: w, height: tile - 4)
        view.addSubview(MenuTileView(entry, frame: frame))
    }
    return view
}

// MARK: - Вкладка настроек «Контекстное меню»

struct MenuTab: View {
    @EnvironmentObject var settings: AppSettings
    @AppStorage("cardMenuItems") private var items = CardMenu.items
    @AppStorage("cardMenuTiles") private var tiles = CardMenu.tiles
    @State private var overItem: Int?
    @State private var overTile: Int?
    @State private var overEnd = false
    @State private var overTray = false

    private let allItems = ["edit", "copyAll", "pasteAll", "group", "labels", "meta", "finder", "remove"]
    private let allTiles = ["title", "description", "keywords", "name"]

    private func list(_ s: String) -> [String] { s.components(separatedBy: ",").filter { !$0.isEmpty } }
    private func name(_ id: String) -> String { settings.t(CardMenu.names[id] ?? id) }

    /// Перенос в меню: из самого меню ("i:3", "t:1") или из лотка ("p:edit", "q:title")
    private func drop(_ payload: String?, into value: Binding<String>, kind: String, at index: Int?) -> Bool {
        let p = (payload ?? "").split(separator: ":", maxSplits: 1).map(String.init)
        guard p.count == 2 else { return false }
        var ids = list(value.wrappedValue)
        if p[0] == kind, let from = Int(p[1]), from < ids.count {
            let id = ids.remove(at: from)
            var to = index ?? ids.count
            if let idx = index, from < idx { to = idx - 1 }
            ids.insert(id, at: min(to, ids.count))
        } else if p[0] == (kind == "i" ? "p" : "q") {
            if p[1] != "sep" && ids.contains(p[1]) { return false }
            ids.insert(p[1], at: min(index ?? ids.count, ids.count))
        } else { return false }
        value.wrappedValue = ids.joined(separator: ",")
        return true
    }

    /// Бросили в лоток — пункт убирается из меню
    private func discard(_ payload: String?) -> Bool {
        let p = (payload ?? "").split(separator: ":", maxSplits: 1).map(String.init)
        guard p.count == 2, let i = Int(p[1]) else { return false }
        let target: Binding<String>? = p[0] == "i" ? $items : (p[0] == "t" ? $tiles : nil)
        guard let t = target else { return false }
        var ids = list(t.wrappedValue)
        guard i < ids.count else { return false }
        ids.remove(at: i)
        t.wrappedValue = ids.joined(separator: ",")
        return true
    }

    private func bar(vertical: Bool) -> some View {
        Capsule().fill(Color.accentColor)
            .frame(width: vertical ? 3 : nil, height: vertical ? nil : 3)
            .padding(vertical ? .vertical : .horizontal, 2)
    }

    private func trayChip(_ text: String, _ payload: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.gray.opacity(0.2)))
            .draggable(payload)
    }

    private var group: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(settings.t("copyGroup")).font(.system(size: 11, weight: .bold)).foregroundColor(.secondary)
                .dropDestination(for: String.self) { d, _ in drop(d.first, into: $tiles, kind: "t", at: nil) }
            if list(tiles).isEmpty { Text(settings.t("menuDropHere")).font(.system(size: 11)).foregroundColor(.secondary) }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 4) {
                ForEach(Array(list(tiles).enumerated()), id: \.element) { i, id in
                    VStack(spacing: 4) {
                        Image(systemName: ["title": "textformat", "description": "text.alignleft", "keywords": "tag"][id] ?? "doc")
                        Text(name(id)).font(.system(size: 11))
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                    .overlay(alignment: .leading) { if overTile == i { bar(vertical: true) } }
                    .draggable("t:\(i)")
                    .dropDestination(for: String.self) { d, _ in overTile = nil; return drop(d.first, into: $tiles, kind: "t", at: i) }
                        isTargeted: { overTile = $0 ? i : (overTile == i ? nil : overTile) }
                }
            }
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            Color.clear.frame(height: 0).onAppear { items = CardMenu.normalize(items) }
            Text(settings.t("menuDragHint")).foregroundColor(.secondary)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(list(items).enumerated()), id: \.offset) { i, id in
                    Group {
                        if id == "sep" {
                            Divider().frame(height: 11)
                        } else if id == "group" {
                            group
                        } else if id == "labels" {
                            HStack(spacing: 9) {
                                ForEach(0..<6, id: \.self) { Circle().fill(Labels.colors[$0]).frame(width: 16, height: 16) }
                            }
                            .frame(maxWidth: .infinity, minHeight: 30)
                        } else {
                            Text(name(id)).frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, 12)
                    .contentShape(Rectangle())
                    .overlay(alignment: .top) { if overItem == i { bar(vertical: false) } }
                    .draggable("i:\(i)")
                    .dropDestination(for: String.self) { d, _ in overItem = nil; return drop(d.first, into: $items, kind: "i", at: i) }
                        isTargeted: { overItem = $0 ? i : (overItem == i ? nil : overItem) }
                }
                Color.clear.frame(height: 12)
                    .overlay(alignment: .top) { if overEnd { bar(vertical: false) } }
                    .dropDestination(for: String.self) { d, _ in overEnd = false; return drop(d.first, into: $items, kind: "i", at: nil) }
                        isTargeted: { overEnd = $0 }
            }
            .padding(.vertical, 6)
            .frame(width: 250)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .windowBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.35)))
            .shadow(radius: 6)

            // Лоток: сюда бросают ненужное, отсюда берут недостающее. Разделитель в нём бесконечный
            VStack(alignment: .leading, spacing: 8) {
                Text(settings.t("trayHint")).font(.system(size: 12)).foregroundColor(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 6, alignment: .leading)], alignment: .leading, spacing: 6) {
                    trayChip(settings.t("separatorName"), "p:sep")
                    if !list(items).contains("group") {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(settings.t("copyGroup")).font(.system(size: 11, weight: .bold)).foregroundColor(.secondary)
                            LazyVGrid(columns: [GridItem(.fixed(44)), GridItem(.fixed(44))], spacing: 4) {
                                ForEach(["textformat", "text.alignleft", "tag", "doc"], id: \.self) { Image(systemName: $0).frame(height: 22) }
                            }
                        }
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.gray.opacity(0.2)))
                        .draggable("p:group")
                    }
                    ForEach(allItems.filter { !list(items).contains($0) && $0 != "group" && $0 != "labels" }, id: \.self) { trayChip(name($0), "p:\($0)") }
                    if !list(items).contains("labels") {
                        HStack(spacing: 6) { ForEach(0..<6, id: \.self) { Circle().fill(Labels.colors[$0]).frame(width: 12, height: 12) } }
                            .padding(.horizontal, 10).padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.gray.opacity(0.2)))
                            .draggable("p:labels")
                    }
                    ForEach(allTiles.filter { !list(tiles).contains($0) }, id: \.self) { id in
                        VStack(spacing: 3) {
                            Image(systemName: ["title": "textformat", "description": "text.alignleft", "keywords": "tag"][id] ?? "doc")
                            Text(name(id)).font(.system(size: 11))
                        }
                        .frame(minWidth: 96, minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.gray.opacity(0.2)))
                        .draggable("q:\(id)")
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.gray.opacity(overTray ? 0.18 : 0.08)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
            .dropDestination(for: String.self) { d, _ in discard(d.first) } isTargeted: { overTray = $0 }
        }
        .padding(16)
    }
}
