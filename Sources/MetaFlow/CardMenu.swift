import SwiftUI
import AppKit

// MARK: - Порядок меню карточки и группы плиток

enum CardMenu {
    static let items = "edit,sep,copyAll,pasteAll,sep,group,sep,meta,finder"
    static let tiles = "title,description,keywords,name"
    static let names = ["edit": "ctxEdit", "copyAll": "ctxCopy", "pasteAll": "ctxPaste", "group": "copyGroup",
                        "meta": "ctxAllMeta", "finder": "showInFinderMenu", "sep": "separatorName",
                        "title": "title", "description": "description", "keywords": "keywords", "name": "fileName"]
}

/// Плитка группы: иконка, под ней подпись
final class MenuTileView: NSButton {
    private var run: () -> Void = {}

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }
    override func mouseEntered(with event: NSEvent) { setHover(true) }
    override func mouseExited(with event: NSEvent) { setHover(false) }

    private func setHover(_ on: Bool) {
        wantsLayer = true
        layer?.cornerRadius = 6
        layer?.backgroundColor = on ? NSColor.controlAccentColor.cgColor : nil
        contentTintColor = on ? .white : nil
        attributedTitle = NSAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: 11), .foregroundColor: on ? NSColor.white : NSColor.labelColor])
    }

    convenience init(_ e: MenuEntry, frame: NSRect) {
        self.init(frame: frame)
        run = e.action
        title = e.title
        image = NSImage(systemSymbolName: e.icon, accessibilityDescription: nil)
        imagePosition = .imageAbove
        font = .systemFont(ofSize: 11)
        isBordered = false
        target = self
        action = #selector(tap)
    }

    @objc private func tap() {
        let action = run
        enclosingMenuItem?.menu?.cancelTracking()
        DispatchQueue.main.async { action() }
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
                ForEach(Array(tiles.components(separatedBy: ",").enumerated()), id: \.element) { i, id in
                    VStack(spacing: 4) {
                        Image(systemName: ["title": "textformat", "description": "text.alignleft", "keywords": "tag"][id] ?? "doc")
                        Text(settings.t(CardMenu.names[id] ?? id)).font(.system(size: 11))
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                    .overlay(alignment: .leading) { if overTile == i { insertionBar(vertical: true) } }
                    .draggable("t:\(i)")
                    .dropDestination(for: String.self) { d, _ in overTile = nil; return move($tiles, "t", d, to: i) } isTargeted: { overTile = $0 ? i : (overTile == i ? nil : overTile) }
                }
            }
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            Text(settings.t("menuDragHint")).foregroundColor(.secondary)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(items.components(separatedBy: ",").enumerated()), id: \.offset) { i, id in
                    Group {
                        if id == "sep" {
                            Divider().frame(height: 11)
                        } else if id == "group" {
                            group
                        } else {
                            Text(settings.t(CardMenu.names[id] ?? id)).frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, 12)
                    .contentShape(Rectangle())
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
            Spacer()
        }
        .padding(16)
    }
}
