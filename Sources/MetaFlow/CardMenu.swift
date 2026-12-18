import SwiftUI
import AppKit

// MARK: - Порядок меню карточки и группы плиток

enum CardMenu {
    static let items = "edit,sep,copyAll,pasteAll,sep,group,sep,labels,sep,meta,finder"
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
        return ids.joined(separator: ",")
    }
    static let tiles = "title,description,keywords,name"
    static let names = ["edit": "ctxEdit", "copyAll": "ctxCopy", "pasteAll": "ctxPaste", "group": "copyGroup", "labels": "labelsMenuName",
                        "meta": "ctxAllMeta", "finder": "showInFinderMenu", "sep": "separatorName",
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
            color.setFill()
            NSBezierPath(ovalIn: rect(i)).fill()
            if item.label == i + 1 {
                color.setStroke()
                let ring = NSBezierPath(ovalIn: rect(i).insetBy(dx: -3.5, dy: -3.5))
                ring.lineWidth = 1.5
                ring.stroke()
            }
        }
    }

    override func mouseUp(with event: NSEvent) {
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

    private func move(_ value: Binding<String>, _ kind: String, _ dropped: [String], to: Int) -> Bool {
        let p = (dropped.first ?? "").split(separator: ":")
        guard p.count == 2, p[0] == kind, let from = Int(p[1]) else { return false }
        var ids = value.wrappedValue.components(separatedBy: ",")
        let moved = ids.remove(at: from)
        ids.insert(moved, at: from < to ? to - 1 : to)   // вставка перед целевой строкой
        value.wrappedValue = ids.joined(separator: ",")
        return true
    }

    private func removeButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: "minus.circle.fill").foregroundColor(.secondary) }
            .buttonStyle(.plain)
            .help(settings.t("menuRemove"))
            .padding(4)
    }

    private func remove(_ value: Binding<String>, _ i: Int) {
        var ids = value.wrappedValue.components(separatedBy: ",").filter { !$0.isEmpty }
        guard i < ids.count else { return }
        ids.remove(at: i)
        value.wrappedValue = ids.joined(separator: ",")
    }

    private func addMenu(_ value: Binding<String>, all: [String], title: String, separator: Bool) -> some View {
        let present = Set(value.wrappedValue.components(separatedBy: ","))
        func append(_ id: String) {
            let cur = value.wrappedValue
            value.wrappedValue = cur.isEmpty ? id : cur + "," + id
        }
        return Menu(title) {
            ForEach(all.filter { !present.contains($0) }, id: \.self) { id in
                Button(settings.t(CardMenu.names[id] ?? id)) { append(id) }
            }
            if separator {
                Divider()
                Button(settings.t("separatorName")) { append("sep") }
            }
        }
        .fixedSize()
    }

    /// Полоска места вставки
    private func insertionBar(vertical: Bool) -> some View {
        Capsule().fill(Color.accentColor)
            .frame(width: vertical ? 3 : nil, height: vertical ? nil : 3)
            .padding(vertical ? .vertical : .horizontal, 2)
    }

    private var group: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(settings.t("copyGroup")).font(.system(size: 11, weight: .bold)).foregroundColor(.secondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 4) {
                ForEach(Array(tiles.components(separatedBy: ",").filter { !$0.isEmpty }.enumerated()), id: \.element) { i, id in
                    VStack(spacing: 4) {
                        Image(systemName: ["title": "textformat", "description": "text.alignleft", "keywords": "tag"][id] ?? "doc")
                        Text(settings.t(CardMenu.names[id] ?? id)).font(.system(size: 11))
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                    .overlay(alignment: .topTrailing) { removeButton { remove($tiles, i) } }
                    .overlay(alignment: .leading) { if overTile == i { insertionBar(vertical: true) } }
                    .draggable("t:\(i)")
                    .dropDestination(for: String.self) { d, _ in overTile = nil; return move($tiles, "t", d, to: i) } isTargeted: { overTile = $0 ? i : (overTile == i ? nil : overTile) }
                }
            }
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            Color.clear.frame(height: 0).onAppear { items = CardMenu.normalize(items) }
            Text(settings.t("menuDragHint")).foregroundColor(.secondary)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(items.components(separatedBy: ",").filter { !$0.isEmpty }.enumerated()), id: \.offset) { i, id in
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
                            Text(settings.t(CardMenu.names[id] ?? id)).frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, 12)
                    .contentShape(Rectangle())
                    .overlay(alignment: .trailing) { removeButton { remove($items, i) } }
                    .overlay(alignment: .top) { if overItem == i { insertionBar(vertical: false) } }
                    .draggable("i:\(i)")
                    .dropDestination(for: String.self) { d, _ in overItem = nil; return move($items, "i", d, to: i) } isTargeted: { overItem = $0 ? i : (overItem == i ? nil : overItem) }
                }
            }
            .padding(.vertical, 6)
            .frame(width: 250)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .windowBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.35)))
            .shadow(radius: 6)
            HStack {
                addMenu($items, all: ["edit", "copyAll", "pasteAll", "group", "labels", "meta", "finder"],
                        title: settings.t("menuAddItem"), separator: true)
                addMenu($tiles, all: ["title", "description", "keywords", "name"],
                        title: settings.t("menuAddTile"), separator: false)
            }
            Spacer()
        }
        .padding(16)
    }
}
