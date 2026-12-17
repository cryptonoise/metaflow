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

    private func list(_ value: Binding<String>) -> some View {
        let ids = value.wrappedValue.components(separatedBy: ",")
        return ForEach(Array(ids.enumerated()), id: \.offset) { _, id in
            Label(settings.t(CardMenu.names[id] ?? id), systemImage: "line.3.horizontal")
        }
        .onMove { from, to in
            var moved = ids
            moved.move(fromOffsets: from, toOffset: to)
            value.wrappedValue = moved.joined(separator: ",")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(settings.t("menuDragHint")).foregroundColor(.secondary)
            List {
                Section { list($items) }
                Section(settings.t("copyGroup")) { list($tiles) }
            }
        }
        .padding(16)
    }
}
