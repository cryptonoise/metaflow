import SwiftUI
import AppKit

// MARK: - Мягкая прокрутка колесом мыши
//
// Тачпад и Magic Mouse прокручивают плавно сами (с инерцией). Обычное колесо мыши в macOS двигает
// список ступеньками, из-за этого прокрутка кажется жёсткой. Здесь такие ступеньки превращаются
// в скольжение с плавным торможением. События тачпада не затрагиваются.

struct SmoothScrollEnabler: NSViewRepresentable {
    func makeNSView(context: Context) -> ProbeView { ProbeView() }
    func updateNSView(_ v: ProbeView, context: Context) {}

    final class ProbeView: NSView {
        private var monitor: Any?
        private var timer: Timer?
        private weak var scrollView: NSScrollView?
        private var target: CGFloat = 0

        /// Сколько точек проходит один «щелчок» колеса
        private let step: CGFloat = 46
        /// Доля оставшегося пути, проходимая за кадр: меньше — мягче и дольше торможение
        private let smoothing: CGFloat = 0.14

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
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
            let delta = event.scrollingDeltaY * step
            target -= doc.isFlipped ? delta : -delta
            target = min(max(target, minY), maxY)

            if timer == nil {
                let t = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in self?.tick() }
                RunLoop.main.add(t, forMode: .common)
                timer = t
            }
            return nil
        }

        private func tick() {
            guard let sv = scrollView else { stop(); return }
            let clip = sv.contentView
            let current = clip.bounds.origin.y
            var next = current + (target - current) * smoothing
            if abs(target - next) < 0.4 { next = target }
            clip.scroll(to: NSPoint(x: clip.bounds.origin.x, y: next))
            sv.reflectScrolledClip(clip)
            if next == target { stop() }
        }
    }
}
