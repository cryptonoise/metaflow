import SwiftUI
import AppKit

/// Все ключевые слова карточки рисуются одним NSView: нет сотен SwiftUI-элементов, список листается быстро.
/// Сохранено: перетаскивание слов, удаление крестиком, номера, подсветка дублей, орфография, поле добавления.
final class KeywordCanvas: NSView, NSDraggingSource {
    override var isFlipped: Bool { true }

    var item: MediaItem?
    var state: AppState?
    var keywords: [String] = []
    /// Повторяющиеся слова (в единственном числе): они подчёркиваются волнистой линией
    var repeated = Set<String>()
    var k: CGFloat = 1
    var numbers = true
    var top10 = true
    var dupOn = true
    var top10Color = NSColor(hexString: KWColors.defaultHex("colorTop10", themeID: "mint"))
    var dupColor = NSColor(hexString: KWColors.defaultHex("colorDup", themeID: "mint"))
    var spellColor = NSColor(hexString: KWColors.defaultHex("colorSpell", themeID: "mint"))
    var spell = true
    var dark = false
    var chipColor = NSColor.gray
    var coral = NSColor.red
    var bad = NSColor.red
    var textColor = NSColor.labelColor

    private(set) var rects: [NSRect] = []
    private var inputRect = NSRect.zero
    private var dropIndex: Int?
    private var pressed: (index: Int, onX: Bool)?
    private var downPoint = NSPoint.zero
    private var hoverX: Int?
    private var pressX: Int?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self))
    }
    override func mouseMoved(with e: NSEvent) {
        let p = convert(e.locationInWindow, from: nil)
        let h = index(at: p).flatMap { p.x > rects[$0].maxX - xWidth ? $0 : nil }
        if h != hoverX { hoverX = h; needsDisplay = true }
    }
    override func mouseExited(with e: NSEvent) { hoverX = nil; needsDisplay = true }

    let field = NSTextField()
    var coordinator: KeywordInput.Coordinator?

    override init(frame: NSRect) {
        super.init(frame: frame)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.lineBreakMode = .byClipping
        (field.cell as? NSTextFieldCell)?.isScrollable = true
        addSubview(field)
        registerForDraggedTypes([.string])
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: Раскладка

    private func font(_ size: CGFloat, _ w: NSFont.Weight = .regular) -> NSFont { .systemFont(ofSize: size * k, weight: w) }
    private func width(_ s: String, _ f: NSFont) -> CGFloat { (s as NSString).size(withAttributes: [.font: f]).width }
    private var xWidth: CGFloat { 19 * k }

    /// Ширина значка с номером одна для всех слов: рассчитана на 2 цифры (на 3, если слов больше 99)
    private var pillWidth: CGFloat {
        let digits = max(2, String(keywords.count).count)
        return width(String(repeating: "0", count: digits), NSFont.monospacedDigitSystemFont(ofSize: 10 * k, weight: .semibold)) + 10 * k
    }
    private var leading: CGFloat { numbers ? 4 * k + pillWidth + 6 * k : 7 * k }

    func layoutChips(width total: CGFloat) -> CGFloat {
        let pad: CGFloat = 8, gap = 6 * k, h = 26 * k
        var x = pad, y = pad
        rects = []
        for (i, kw) in keywords.enumerated() {
            let w = leading + width(kw, font(13)) + 2 * k + xWidth
            if x + w > total - pad && x > pad { x = pad; y += h + gap }
            rects.append(NSRect(x: x, y: y, width: w, height: h))
            x += w + gap
        }
        let iw = 160 * k
        if x + iw > total - pad && x > pad { x = pad; y += h + gap }
        let f = NSFont.systemFont(ofSize: 13 * k)
        let ih = ceil(f.ascender - f.descender) + 3
        inputRect = NSRect(x: x, y: y + (h - ih) / 2, width: iw, height: ih)
        return max(44, y + h + pad)
    }

    override func layout() {
        super.layout()
        _ = layoutChips(width: bounds.width)
        field.frame = inputRect
    }

    // MARK: Рисование

    override func draw(_ dirty: NSRect) {
        let numFont = NSFont.monospacedDigitSystemFont(ofSize: 10 * k, weight: .semibold)
        for (i, r) in rects.enumerated() where r.intersects(dirty) {
            let kw = keywords[i]
                        let path = NSBezierPath(roundedRect: r, xRadius: 6, yRadius: 6)
            NSGraphicsContext.saveGraphicsState()
            path.addClip()
            (top10 && i < 10 ? top10Color.withAlphaComponent(dark ? 0.5 : 1)
                : (dark ? NSColor.white.withAlphaComponent(0.12) : chipColor)).setFill()
            r.fill()
            let x = r.minX + leading
            if numbers {
                // номер в круглом значке: светлая подложка на светлых темах, тёмная на тёмных
                let pill = NSRect(x: r.minX + 4 * k, y: r.midY - 10 * k, width: pillWidth, height: 20 * k)
                (dark ? NSColor.black.withAlphaComponent(0.35) : NSColor.white.withAlphaComponent(0.75)).setFill()
                NSBezierPath(roundedRect: pill, xRadius: 10 * k, yRadius: 10 * k).fill()
                let n = "\(i + 1)" as NSString
                let a: [NSAttributedString.Key: Any] = [.font: numFont, .foregroundColor: textColor]
                let sz = n.size(withAttributes: a)
                n.draw(at: NSPoint(x: pill.midX - sz.width / 2, y: pill.midY - sz.height / 2), withAttributes: a)
            }
            let attrs: [NSAttributedString.Key: Any] = [.font: font(13), .foregroundColor: textColor]
            let t = kw as NSString
            let tsz = t.size(withAttributes: attrs)
            let ty = r.midY - tsz.height / 2
            // маркер рисуется только за повторяющимся словом, остальные слова фразы остаются как есть
            var cx = x
            for tok in Duplicates.tokens(kw) {
                let ts = tok.text as NSString
                let w = ts.size(withAttributes: attrs).width
                if dupOn && tok.word && Duplicates.isRepeated(tok.text, in: repeated) {
                    dupColor.withAlphaComponent(dark ? 0.6 : 0.9).setFill()
                    NSBezierPath(roundedRect: NSRect(x: cx - 2 * k, y: ty - k, width: w + 4 * k, height: tsz.height + 2 * k),
                                 xRadius: 4, yRadius: 4).fill()
                }
                ts.draw(at: NSPoint(x: cx, y: ty), withAttributes: attrs)
                cx += w
            }
            if spell && Spell.wrong(kw) {
                // ошибка орфографии: красная волнистая линия
                let wave = NSBezierPath()
                let base = ty + tsz.height - k
                var px = x, up = true
                wave.move(to: NSPoint(x: px, y: base))
                while px < x + tsz.width {
                    px += 2 * k
                    wave.line(to: NSPoint(x: px, y: base + (up ? -1.5 : 1.5) * k))
                    up.toggle()
                }
                spellColor.setStroke()
                wave.lineWidth = 1
                wave.stroke()
            }
            let xr = NSRect(x: r.maxX - xWidth, y: r.minY, width: xWidth, height: r.height)
            if hoverX == i || pressX == i {
                textColor.withAlphaComponent(pressX == i ? 0.28 : 0.14).setFill()
                NSBezierPath(ovalIn: NSRect(x: xr.midX - 9 * k, y: xr.midY - 9 * k, width: 18 * k, height: 18 * k)).fill()
            }
            let xa: [NSAttributedString.Key: Any] = [.font: font(9, .heavy),
                .foregroundColor: textColor.withAlphaComponent(hoverX == i || pressX == i ? 1 : 0.65)]
            let xs = "✕" as NSString
            let sz = xs.size(withAttributes: xa)
            xs.draw(at: NSPoint(x: xr.midX - sz.width / 2, y: xr.midY - sz.height / 2), withAttributes: xa)
            NSGraphicsContext.restoreGraphicsState()
        }
        // полоска места вставки при перетаскивании
        if let d = dropIndex, !rects.isEmpty {
            let r = d < rects.count ? rects[d] : rects[rects.count - 1]
            let x = d < rects.count ? r.minX - 3 * k : r.maxX + 2 * k
            NSColor.controlAccentColor.setFill()
            NSBezierPath(roundedRect: NSRect(x: x, y: r.minY, width: 3, height: r.height), xRadius: 1.5, yRadius: 1.5).fill()
        }
    }

    /// Красная волнистая линия под повторяющимся словом
    private func drawWave(x: CGFloat, width: CGFloat, y: CGFloat) {
        let p = NSBezierPath()
        let step = 2 * k
        var cx = x
        var low = false
        p.move(to: NSPoint(x: cx, y: y))
        while cx < x + width {
            cx = min(cx + step, x + width)
            low.toggle()
            p.line(to: NSPoint(x: cx, y: low ? y + 1.8 * k : y))
        }
        bad.setStroke()
        p.lineWidth = 1
        p.stroke()
    }

    // MARK: Мышь

    private func index(at p: NSPoint) -> Int? { rects.firstIndex { $0.insetBy(dx: -3 * k, dy: -3 * k).contains(p) } }

    override func mouseDown(with e: NSEvent) {
        window?.makeFirstResponder(nil)
        let p = convert(e.locationInWindow, from: nil)
        downPoint = p
        pressed = index(at: p).map { ($0, p.x > rects[$0].maxX - xWidth) }
        pressX = pressed?.onX == true ? pressed?.index : nil
        needsDisplay = true
    }

    override func mouseUp(with e: NSEvent) {
        defer { pressed = nil; pressX = nil; needsDisplay = true }
        let p = convert(e.locationInWindow, from: nil)
        if let pr = pressed, pr.onX, index(at: p) == pr.index, let item, let state {
            state.removeKeyword(keywords[pr.index], from: item)
        }
    }

    override func mouseDragged(with e: NSEvent) {
        guard let pr = pressed, !pr.onX, let item, let state else { return }
        let p = convert(e.locationInWindow, from: nil)
        guard hypot(p.x - downPoint.x, p.y - downPoint.y) > 4 else { return }
        pressed = nil
        let kw = keywords[pr.index]
        state.draggingToolbar = nil
        state.draggingKeyword = (item, kw)
        let r = rects[pr.index]
        let drag = NSDraggingItem(pasteboardWriter: kw as NSString)
        if let rep = bitmapImageRepForCachingDisplay(in: r) {
            cacheDisplay(in: r, to: rep)
            let img = NSImage(size: r.size)
            img.addRepresentation(rep)
            drag.setDraggingFrame(r, contents: img)
        }
        beginDraggingSession(with: [drag], event: e, source: self)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .move }

    func draggingSession(_ session: NSDraggingSession, endedAt point: NSPoint, operation: NSDragOperation) {
        state?.draggingKeyword = nil
        dropIndex = nil
        needsDisplay = true
    }

    // MARK: Приём перетаскивания (только внутри своей карточки)

    private func track(_ s: NSDraggingInfo) -> NSDragOperation {
        guard let d = state?.draggingKeyword, d.item === item else { return [] }
        let p = convert(s.draggingLocation, from: nil)
        dropIndex = index(at: p) ?? keywords.count
        needsDisplay = true
        return .move
    }

    override func draggingEntered(_ s: NSDraggingInfo) -> NSDragOperation { track(s) }
    override func draggingUpdated(_ s: NSDraggingInfo) -> NSDragOperation { track(s) }
    override func draggingExited(_ s: NSDraggingInfo?) { dropIndex = nil; needsDisplay = true }

    override func performDragOperation(_ s: NSDraggingInfo) -> Bool {
        defer { dropIndex = nil; needsDisplay = true; state?.draggingKeyword = nil }
        guard let d = state?.draggingKeyword, d.item === item, let item, let state,
              let from = keywords.firstIndex(of: d.keyword), let to = dropIndex else { return false }
        var list = keywords
        let moved = list.remove(at: from)
        list.insert(moved, at: to > from ? to - 1 : to)
        if list != keywords { state.setKeywords(list, for: item, coalesce: true) }
        return true
    }
}

struct KeywordCanvasView: NSViewRepresentable {
    @AppStorage("highlightDups") private var dupOn = true
    @AppStorage("colorTop10") private var colorTop10 = ""   // пусто — цвет текущей темы
    @AppStorage("colorDup") private var colorDup = ""
    @AppStorage("colorSpell") private var colorSpell = ""
    @AppStorage("highlightTop10") private var top10 = true
    @ObservedObject var item: MediaItem
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @AppStorage("showKeywordNumbers") private var numbers = true
    @AppStorage("spellCheck") private var spell = true

    func makeNSView(context: Context) -> KeywordCanvas { KeywordCanvas(frame: .zero) }

    func updateNSView(_ v: KeywordCanvas, context: Context) {
        let kw = item.values.keywords
        let scale = CGFloat(settings.keywordScale)
        v.item = item
        v.state = state
        v.keywords = kw
        v.repeated = Duplicates.repeatedStems(kw, limit: settings.limitDuplicates)
        v.k = scale
        v.numbers = numbers
        v.top10 = top10
        v.dupOn = dupOn
        v.top10Color = NSColor(hexString: KWColors.resolve(colorTop10, key: "colorTop10", themeID: theme.id))
        v.dupColor = NSColor(hexString: KWColors.resolve(colorDup, key: "colorDup", themeID: theme.id))
        v.spellColor = NSColor(hexString: KWColors.resolve(colorSpell, key: "colorSpell", themeID: theme.id))
        v.spell = spell
        v.dark = theme.isDark
        v.chipColor = NSColor(theme.chip)
        v.coral = NSColor(Theme.coral)
        v.bad = NSColor(Theme.bad)
        v.textColor = NSColor(theme.text)
        let proto = KeywordInput(placeholder: settings.t("addKeyword"), textColor: theme.text,
                                 placeholderColor: theme.secondary, fontSize: 13 * scale,
                                 onAdd: { [state, item] word in state.addKeywords(word, to: item) })
        if v.coordinator == nil {
            v.coordinator = proto.makeCoordinator()
            v.field.delegate = v.coordinator
        }
        v.coordinator?.parent = proto
        v.field.font = .systemFont(ofSize: 13 * scale)
        v.field.textColor = NSColor(theme.text)
        v.field.placeholderAttributedString = NSAttributedString(
            string: settings.t("addKeyword"),
            attributes: [.foregroundColor: NSColor(theme.secondary), .font: NSFont.systemFont(ofSize: 13 * scale)])
        v.needsLayout = true
        v.needsDisplay = true
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: KeywordCanvas, context: Context) -> CGSize? {
        let w = proposal.width ?? 400
        return CGSize(width: w, height: nsView.layoutChips(width: w))
    }
}
