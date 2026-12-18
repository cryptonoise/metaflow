import SwiftUI
import AppKit

// MARK: - Контекстные меню программы
//
// Системное меню нельзя сделать выше, поэтому все контекстные меню программы рисуются одинаково:
// крупные пункты с иконками, подсветка под курсором. Меню открывается по правому клику
// над своей областью; если областей несколько (кнопка внутри панели), выбирается самая маленькая.

/// Пункт меню или разделитель
struct MenuEntry {
    var title = ""
    var icon = ""
    var enabled = true
    var checked = false
    var isSeparator = false
    var group: [MenuEntry] = []
    var custom: ((CGFloat) -> NSView)?
    var action: () -> Void = {}

    static let separator = MenuEntry(isSeparator: true)

    static func item(_ title: String, icon: String, enabled: Bool = true, checked: Bool = false,
                     action: @escaping () -> Void) -> MenuEntry {
        MenuEntry(title: title, icon: icon, enabled: enabled, checked: checked, isSeparator: false, action: action)
    }
}

extension AppState {
    /// Пока открыто окно или редактор, меню карточек и панелей под ними не открываются
    var menusBlocked: Bool {
        editorActive || showFindReplace || showAppend || limitAlert != nil || busyLabel != nil || metadataItem != nil
    }
}

extension View {
    /// Контекстное меню программы (правый клик по этому элементу)
    func appContextMenu(active: Bool = true, _ entries: @escaping () -> [MenuEntry]) -> some View {
        background(ContextMenuCatcher(active: active, entries: entries))
    }
}

// MARK: - Строка меню

final class MenuRowView: NSView {
    static let rowHeight: CGFloat = 34

    private let entry: MenuEntry
    private var hovering = false

    init(entry: MenuEntry, width: CGFloat) {
        self.entry = entry
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: MenuRowView.rowHeight))
        addTrackingArea(NSTrackingArea(rect: .zero,
                                       options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func tinted(_ image: NSImage, _ color: NSColor) -> NSImage {
        NSImage(size: image.size, flipped: false) { rect in
            image.draw(in: rect)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let active = hovering && entry.enabled
        if active {
            NSColor.controlAccentColor.setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 2), xRadius: 6, yRadius: 6).fill()
        }
        let color: NSColor = active ? .white : (entry.enabled ? .labelColor : .disabledControlTextColor)

        let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular)
        if let img = NSImage(systemSymbolName: entry.icon, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) {
            let icon = tinted(img, color)
            let r = NSRect(x: 16, y: (bounds.height - icon.size.height) / 2,
                           width: icon.size.width, height: icon.size.height)
            icon.draw(in: r)
        }

        let text = NSAttributedString(string: entry.title, attributes: [
            .font: NSFont.systemFont(ofSize: 13), .foregroundColor: color])
        let size = text.size()
        text.draw(at: NSPoint(x: 42, y: (bounds.height - size.height) / 2))

        if entry.checked,
           let mark = NSImage(systemSymbolName: "checkmark", accessibilityDescription: nil)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 12, weight: .semibold)) {
            let icon = tinted(mark, color)
            icon.draw(in: NSRect(x: bounds.width - 28, y: (bounds.height - icon.size.height) / 2,
                                 width: icon.size.width, height: icon.size.height))
        }
    }

    override func mouseEntered(with event: NSEvent) { hovering = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hovering = false; needsDisplay = true }

    override func mouseUp(with event: NSEvent) {
        guard entry.enabled else { return }
        let action = entry.action
        enclosingMenuItem?.menu?.cancelTracking()
        DispatchQueue.main.async { action() }
    }
}

// MARK: - Перехват правого клика

struct ContextMenuCatcher: NSViewRepresentable {
    let active: Bool
    let entries: () -> [MenuEntry]

    func makeNSView(context: Context) -> CatcherView {
        let v = CatcherView()
        v.active = active
        v.entries = entries
        CatcherView.register(v)
        return v
    }

    func updateNSView(_ v: CatcherView, context: Context) {
        v.active = active
        v.entries = entries
    }

    static func dismantleNSView(_ v: CatcherView, coordinator: ()) {
        CatcherView.registry.remove(v)
    }

    final class CatcherView: NSView {
        var active = true
        var entries: () -> [MenuEntry] = { [] }

        static let registry = NSHashTable<CatcherView>.weakObjects()
        private static var monitor: Any?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }   // мышь проходит сквозь

        static func register(_ v: CatcherView) {
            registry.add(v)
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown]) { event in
                CatcherView.handle(event) ? nil : event
            }
        }

        /// true — событие обработано (меню показано)
        private static func handle(_ event: NSEvent) -> Bool {
            guard let win = event.window, let content = win.contentView else { return false }

            // Правый клик по текстовому полю оставляем системному меню (вырезать, копировать, вставить)
            let point = content.superview?.convert(event.locationInWindow, from: nil) ?? event.locationInWindow
            var hit: NSView? = content.hitTest(point)
            while let v = hit {
                if v is NSTextView || v is NSTextField { return false }
                hit = v.superview
            }

            // Самая маленькая область под курсором (кнопка важнее панели, на которой она стоит)
            var best: CatcherView?
            var bestArea = CGFloat.infinity
            for c in registry.allObjects where c.active && c.window === win && !c.isHiddenOrHasHiddenAncestor {
                let p = c.convert(event.locationInWindow, from: nil)
                guard c.bounds.contains(p) else { continue }
                let area = c.bounds.width * c.bounds.height
                if area < bestArea { best = c; bestArea = area }
            }
            guard let target = best else { return false }
            let list = target.entries()
            guard !list.isEmpty else { return false }

            let menu = makeMenu(list)
            DispatchQueue.main.async {
                NSMenu.popUpContextMenu(menu, with: event, for: target)
            }
            return true
        }

        static func makeMenu(_ list: [MenuEntry]) -> NSMenu {
            let menu = NSMenu()
            menu.autoenablesItems = false
            let font = NSFont.systemFont(ofSize: 13)
            let textWidth = list.filter { !$0.isSeparator }
                .map { ($0.title as NSString).size(withAttributes: [.font: font]).width }
                .max() ?? 100
            let width = max(230, ceil(textWidth) + 42 + 44)
            for e in list {
                if !e.group.isEmpty {
                    let item = NSMenuItem()
                    item.view = menuGroupView(e, width: width)
                    menu.addItem(item)
                } else if let make = e.custom {
                    let item = NSMenuItem()
                    item.view = make(width)
                    menu.addItem(item)
                } else if e.isSeparator {
                    menu.addItem(.separator())
                } else {
                    let item = NSMenuItem()
                    item.view = MenuRowView(entry: e, width: width)
                    menu.addItem(item)
                }
            }
            return menu
        }
    }
}

// MARK: - Меню под кнопкой (по левому клику)

final class MenuAnchorBox {
    weak var view: NSView?
}

/// Невидимая «привязка» к кнопке: даёт NSView, под которым открывается меню
struct MenuAnchor: NSViewRepresentable {
    let box: MenuAnchorBox

    final class AnchorView: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    func makeNSView(context: Context) -> NSView {
        let v = AnchorView()
        box.view = v
        return v
    }

    func updateNSView(_ v: NSView, context: Context) { box.view = v }
}

/// Показывает такое же крупное меню, как контекстное, под указанным элементом
@MainActor
func popUpMenu(_ entries: [MenuEntry], below view: NSView) {
    let menu = ContextMenuCatcher.CatcherView.makeMenu(entries)
    let y = view.isFlipped ? view.bounds.height + 4 : -4
    menu.popUp(positioning: nil, at: NSPoint(x: 0, y: y), in: view)
}
