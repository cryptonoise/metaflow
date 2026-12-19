import SwiftUI
import AppKit

@MainActor enum ScrollClock {
    static var last = Date.distantPast
    static var idle: Bool { Date().timeIntervalSince(last) > 0.25 }
}

// MARK: - Мягкая прокрутка колесом мыши
//
// Тачпад и Magic Mouse прокручивают плавно сами (с инерцией). Обычное колесо мыши в macOS двигает
// список ступеньками, из-за этого прокрутка кажется жёсткой. Здесь такие ступеньки превращаются
// в скольжение с плавным торможением. События тачпада не затрагиваются.

struct SmoothScrollEnabler: NSViewRepresentable {
    func makeNSView(context: Context) -> ProbeView { ProbeView() }
    func updateNSView(_ v: ProbeView, context: Context) { v.styleScroller() }

    final class ProbeView: NSView {
        private var monitor: Any?
        private var timer: Timer?
        private weak var scrollView: NSScrollView?
        private var target: CGFloat = 0
        private var lastTick: CFTimeInterval = 0

        /// Сколько точек проходит один «щелчок» колеса
        private let step: CGFloat = 60

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        /// Полоса прокрутки не доходит до краёв области: сверху и снизу у неё есть скруглённое окончание
        func styleScroller() {
            guard let sv = enclosingScrollView else { return }
            sv.scrollerInsets = NSEdgeInsets(top: 6, left: 0, bottom: 10, right: 2)
            if !(sv.verticalScroller is RoundedScroller) {
                let scroller = RoundedScroller()
                scroller.scrollerStyle = sv.scrollerStyle
                sv.verticalScroller = scroller
            }
        }

        override func viewDidMoveToSuperview() {
            super.viewDidMoveToSuperview()
            styleScroller()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window != nil {
                styleScroller()
                DispatchQueue.main.async { [weak self] in self?.styleScroller() }
            }
            if window == nil { stop(); removeMonitor(); return }
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel]) { [weak self] event in
                self?.handle(event) ?? event
            }
        }

        deinit {
            timer?.invalidate()
            if let monitor { NSEvent.removeMonitor(monitor) }
        }

        private func removeMonitor() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }

        private func stop() {
            timer?.invalidate()
            timer = nil
        }

        private func handle(_ event: NSEvent) -> NSEvent? {
            ScrollClock.last = Date()
            // Тачпад и Magic Mouse (точные дельты) и инерция — как есть
            guard !event.hasPreciseScrollingDeltas, event.momentumPhase == [],
                  let sv = enclosingScrollView, let doc = sv.documentView,
                  event.window === sv.window else { return event }
            let p = sv.convert(event.locationInWindow, from: nil)
            guard sv.bounds.contains(p) else { return event }
            scrollView = sv

            let clip = sv.contentView
            let minY = -sv.contentInsets.top
            let maxY = max(minY, doc.bounds.height - clip.bounds.height + sv.contentInsets.bottom)

            if timer == nil { target = clip.bounds.origin.y }
            // событие уже учитывает направление «естественной» прокрутки
            // медленный щелчок даёт дельту около 0.1: считаем его полным шагом, иначе список «ждёт»
            let d = event.scrollingDeltaY
            if d == 0 { return nil }
            let delta = (d < 0 ? -1 : 1) * max(abs(d), 1) * step
            target -= doc.isFlipped ? delta : -delta
            target = min(max(target, minY), maxY)

            if timer == nil {
                let t = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in self?.tick() }
                RunLoop.main.add(t, forMode: .common)
                timer = t
                lastTick = CACurrentMediaTime() - 1.0 / 60.0
                tick()   // движение начинается сразу
            }
            return nil
        }

        private func tick() {
            guard let sv = scrollView else { stop(); return }
            let clip = sv.contentView
            let current = clip.bounds.origin.y
            // по времени, а не по кадрам: пропущенные кадры не растягивают прокрутку
            let now = CACurrentMediaTime()
            var next = current + (target - current) * CGFloat(1 - exp(-(now - lastTick) / 0.05))
            lastTick = now
            ScrollClock.last = Date()
            if abs(target - next) < 0.4 { next = target }
            clip.scroll(to: NSPoint(x: clip.bounds.origin.x, y: next))
            sv.reflectScrolledClipView(clip)
            if next == target { stop() }
        }
    }
}


// MARK: - Полоса прокрутки со скруглённым дорожным окончанием

/// Дорожка полосы прокрутки рисуется скруглённой «капсулой», поэтому у неё виден чёткий верх и низ
final class RoundedScroller: NSScroller {
    override class var isCompatibleWithOverlayScrollers: Bool { true }
    override var isOpaque: Bool { false }

    /// Рисуем сами и дорожку, и ползунок: системная отрисовка игнорировала прозрачность
    override func draw(_ dirtyRect: NSRect) {
        drawKnobSlot(in: rect(for: .knobSlot), highlight: false)
        drawKnob()
    }

    override func drawKnobSlot(in slotRect: NSRect, highlight flag: Bool) {
        let r = slotRect.insetBy(dx: 2, dy: 0)
        guard r.width > 0, r.height > 0 else { return }
        let path = NSBezierPath(roundedRect: r, xRadius: r.width / 2, yRadius: r.width / 2)
        NSColor.separatorColor.withAlphaComponent(0.06).setFill()
        path.fill()
    }

    /// Ползунок как матовое стекло: полупрозрачная заливка и светлая кромка
    override func drawKnob() {
        let r = rect(for: .knob).insetBy(dx: 2.5, dy: 1)
        guard r.width > 0, r.height > 0 else { return }
        let path = NSBezierPath(roundedRect: r, xRadius: r.width / 2, yRadius: r.width / 2)
        NSColor.labelColor.withAlphaComponent(0.09).setFill()
        path.fill()
        NSColor.white.withAlphaComponent(0.45).setStroke()
        path.lineWidth = 1
        path.stroke()
    }
}
