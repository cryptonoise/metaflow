import SwiftUI
import AppKit
import AVFoundation

// MARK: - Модель плеера

/// Плеер для видео в редакторе. Все обновления происходят в главном потоке.
final class VideoPlayerModel: ObservableObject {
    let player: AVPlayer
    @Published var isPlaying = false
    @Published var hasStarted = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var frameRate: Double = 25   // из дорожки видео; нужна для таймкода и покадрового шага

    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var scrubbing = false

    init(url: URL) {
        let item = AVPlayerItem(url: url)
        player = AVPlayer(playerItem: item)
        player.actionAtItemEnd = .pause

        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.05, preferredTimescale: 600), queue: .main) { [weak self] t in
            guard let self, !self.scrubbing else { return }
            let s = t.seconds
            self.currentTime = s.isFinite ? max(0, s) : 0
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            self?.isPlaying = false
        }

        Task { [weak self] in
            let d = try? await item.asset.load(.duration)
            let seconds = d?.seconds ?? 0
            var fps: Float = 0
            if let track = try? await item.asset.loadTracks(withMediaType: .video).first,
               let f = try? await track.load(.nominalFrameRate) { fps = f }
            await MainActor.run {
                if seconds.isFinite && seconds > 0 { self?.duration = seconds }
                if fps >= 1 { self?.frameRate = Double(fps) }
            }
        }
    }

    func toggle() {
        if isPlaying { pause() } else { play() }
    }

    func play() {
        // Если дошли до конца — начинаем сначала
        if duration > 0 && currentTime >= duration - 0.1 {
            player.seek(to: .zero)
            currentTime = 0
        }
        player.play()
        isPlaying = true
        hasStarted = true
    }

    func pause() {
        player.pause()
        isPlaying = false
    }

    /// Перемотка при перетаскивании по полосе (быстрая, по ключевым кадрам)
    func scrub(to fraction: Double) {
        guard duration > 0 else { return }
        scrubbing = true
        hasStarted = true
        let t = min(1, max(0, fraction)) * duration
        currentTime = t
        player.seek(to: CMTime(seconds: t, preferredTimescale: 600))
    }

    /// Конец перетаскивания: точная перемотка
    func endScrub(at fraction: Double) {
        guard duration > 0 else { scrubbing = false; return }
        let t = min(1, max(0, fraction)) * duration
        currentTime = t
        player.seek(to: CMTime(seconds: t, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            DispatchQueue.main.async { self?.scrubbing = false }
        }
    }

    /// Шаг от текущей позиции (кадр или секунда): видео ставится на паузу, перемотка точная
    func step(by delta: Double) {
        guard duration > 0 else { return }
        pause()
        hasStarted = true
        let t = min(duration, max(0, currentTime + delta))
        currentTime = t
        scrubbing = true
        player.seek(to: CMTime(seconds: t, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            DispatchQueue.main.async { self?.scrubbing = false }
        }
    }

    func stop() {
        player.pause()
        isPlaying = false
    }

    deinit {
        if let o = timeObserver { player.removeTimeObserver(o) }
        if let e = endObserver { NotificationCenter.default.removeObserver(e) }
        player.pause()
    }
}

func formatClock(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "00:00" }
    let total = Int(seconds.rounded(.down))
    let h = total / 3600, m = (total % 3600) / 60, s = total % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
}

/// Таймкод «мм:сс:кадры» (с часами, если видео длиннее часа)
func formatTimecode(_ seconds: Double, fps: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "00:00:00" }
    let fpsInt = max(1, Int(fps.rounded()))
    let total = Int(seconds.rounded(.down))
    let ff = min(fpsInt - 1, Int((seconds - Double(total)) * fps))
    let h = total / 3600, m = (total % 3600) / 60, sec = total % 60
    return h > 0 ? String(format: "%d:%02d:%02d:%02d", h, m, sec, ff) : String(format: "%02d:%02d:%02d", m, sec, ff)
}

// MARK: - Слой с видео (без встроенных элементов управления)

struct PlayerLayerView: NSViewRepresentable {
    let player: AVPlayer

    final class LayerView: NSView {
        let playerLayer = AVPlayerLayer()

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            layer = CALayer()
            playerLayer.videoGravity = .resizeAspect
            layer?.addSublayer(playerLayer)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func layout() {
            super.layout()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            playerLayer.frame = bounds
            CATransaction.commit()
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }   // клики обрабатывает SwiftUI
    }

    func makeNSView(context: Context) -> LayerView {
        let v = LayerView()
        v.playerLayer.player = player
        return v
    }

    func updateNSView(_ v: LayerView, context: Context) {
        if v.playerLayer.player !== player { v.playerLayer.player = player }
    }
}

// MARK: - Видео в редакторе

struct VideoPreviewView: View {
    let still: NSImage?
    @StateObject private var model: VideoPlayerModel
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Нижняя полоса видна, пока есть активность (движение мыши над видео, перемотка, пуск/пауза),
    /// и уходит через 3 секунды бездействия
    private final class ActivityBox { var last = Date() }
    private static let idleSeconds: TimeInterval = 3
    @State private var barVisible = true
    @State private var seeking = false
    @State private var activity = ActivityBox()
    @State private var watcher: Task<Void, Never>?

    init(url: URL, still: NSImage?) {
        self.still = still
        _model = StateObject(wrappedValue: VideoPlayerModel(url: url))
    }

    private var showBar: Bool { barVisible || seeking }

    /// Любая активность: показываем полосу и запускаем отсчёт бездействия
    private func poke() {
        activity.last = Date()
        if !barVisible { barVisible = true }
        guard watcher == nil else { return }
        watcher = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 500_000_000)
                if Task.isCancelled { return }
                if seeking { activity.last = Date(); continue }
                if Date().timeIntervalSince(activity.last) >= Self.idleSeconds {
                    barVisible = false
                    watcher = nil
                    return
                }
            }
        }
    }

    var body: some View {
        ZStack {
            if model.hasStarted {
                PlayerLayerView(player: model.player)
            } else if let still {
                Image(nsImage: still)
                    .resizable()
                    .scaledToFit()
            } else {
                ProgressView()
            }

            // Огромная полупрозрачная кнопка по центру: пропадает после начала воспроизведения
            Button { model.play() } label: {
                ZStack {
                    Circle().fill(Color.black.opacity(0.38))
                    Circle().stroke(Color.white.opacity(0.35), lineWidth: 2)
                    Image(systemName: "play.fill")
                        .font(.system(size: 64))
                        .foregroundColor(Color.white.opacity(0.88))
                        .offset(x: 6)
                }
                .frame(width: 150, height: 150)
            }
            .buttonStyle(.plain)
            .help(settings.t("tipPlay"))
            .opacity(model.isPlaying ? 0 : 1)
            .allowsHitTesting(!model.isPlaying)
            .animation(.easeOut(duration: 0.25), value: model.isPlaying)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { model.toggle() }
        .onContinuousHover { phase in
            if case .active = phase { poke() }
        }
        .overlay(alignment: .bottom) {
            VideoControlBar(model: model, seeking: $seeking, onActivity: poke)
                .onContinuousHover { phase in
                    if case .active = phase { poke() }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 14)
                .offset(y: showBar ? 0 : 90)
                .opacity(showBar ? 1 : 0)
                .allowsHitTesting(showBar)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: showBar)
        }
        .onChange(of: model.isPlaying) { _, _ in poke() }
        .onAppear { poke() }
        .clipped()
        .onDisappear {
            watcher?.cancel()
            watcher = nil
            model.stop()
        }
    }
}

// MARK: - Нижняя полоса: плей/пауза, время, перемотка

struct VideoControlBar: View {
    @ObservedObject var model: VideoPlayerModel
    @Binding var seeking: Bool
    let onActivity: () -> Void
    @EnvironmentObject var settings: AppSettings

    var body: some View {
        HStack(spacing: 12) {
            Button { model.toggle() } label: {
                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 18))
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(SoftButtonStyle())
            .help(model.isPlaying ? settings.t("tipPause") : settings.t("tipPlay"))

            Text("\(formatTimecode(model.currentTime, fps: model.frameRate)) / \(formatTimecode(model.duration, fps: model.frameRate))")
                .font(.system(size: 13, weight: .medium).monospacedDigit())
                .fixedSize()

            VideoSeekBar(model: model, seeking: $seeking, onActivity: onActivity)
        }
        .foregroundColor(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color.black.opacity(0.22))
        .liquidGlass(cornerRadius: Metrics.rSmallCard, tint: 0.10)
        .contentShape(Rectangle())
        .onTapGesture { }   // клик по полосе не должен ставить видео на паузу
    }
}

/// Полоса перемотки в виде линейки: засечки по секундам, таймкод с кадрами, маркер позиции и линия под курсором.
/// Клик и перетаскивание перематывают; после клика стрелки ← → двигают на кадр, с Shift — на секунду.
struct VideoSeekBar: View {
    @ObservedObject var model: VideoPlayerModel
    @Binding var seeking: Bool
    let onActivity: () -> Void
    @Environment(\.theme) var theme
    @State private var hoverX: CGFloat?
    @State private var dragging = false
    @FocusState private var focused: Bool

    private let height: CGFloat = 32
    private let baseline: CGFloat = 8     // линия линейки, от неё вниз идут засечки

    /// Шаг подписей: самый мелкий из «круглых», при котором подписи не слипаются
    private func majorStep(pxPerSecond: CGFloat) -> Double {
        let steps: [Double] = [1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 900, 1800, 3600]
        return steps.first { CGFloat($0) * pxPerSecond >= 64 } ?? 3600
    }

    var body: some View {
        Canvas { ctx, size in
            let w = max(size.width, 1)
            let duration = model.duration
            let white = Color.white
            ctx.fill(Path(CGRect(x: 0, y: baseline, width: w, height: 1)), with: .color(white.opacity(focused ? 0.55 : 0.30)))

            if duration > 0 {
                let pxPerSecond = w / CGFloat(duration)
                let major = majorStep(pxPerSecond: pxPerSecond)
                let minor = major / 2
                let showMinor = CGFloat(minor) * pxPerSecond >= 8
                var t = 0.0
                while t <= duration + 0.0001 {
                    let x = CGFloat(t) * pxPerSecond
                    let isMajor = t.truncatingRemainder(dividingBy: major) < 0.0001
                    if isMajor || showMinor {
                        let len: CGFloat = isMajor ? 8 : 4
                        ctx.fill(Path(CGRect(x: min(x, w - 1), y: baseline + 1, width: 1, height: len)), with: .color(white.opacity(isMajor ? 0.5 : 0.32)))
                    }
                    if isMajor {
                        let label = ctx.resolve(Text(formatClock(t)).font(.system(size: 10).monospacedDigit()).foregroundColor(white.opacity(0.62)))
                        let lw = label.measure(in: CGSize(width: 80, height: 20)).width
                        let cx = min(max(x, lw / 2), w - lw / 2)
                        ctx.draw(label, at: CGPoint(x: cx, y: baseline + 19), anchor: .center)
                    }
                    t += minor
                }

                // линия и таймкод под курсором
                if let hx = hoverX, !dragging {
                    let x = min(max(hx, 0), w)
                    ctx.fill(Path(CGRect(x: x - 0.5, y: 0, width: 1, height: size.height)), with: .color(white.opacity(0.5)))
                    let tc = ctx.resolve(Text(formatTimecode(Double(x / w) * duration, fps: model.frameRate))
                        .font(.system(size: 10, weight: .medium).monospacedDigit()).foregroundColor(.white))
                    let tw = tc.measure(in: CGSize(width: 120, height: 20)).width
                    let pw = tw + 12
                    let cx = min(max(x, pw / 2), w - pw / 2)
                    let pill = CGRect(x: cx - pw / 2, y: baseline + 11, width: pw, height: 16)
                    ctx.fill(Path(roundedRect: pill, cornerRadius: 5), with: .color(Color.black.opacity(0.7)))
                    ctx.draw(tc, at: CGPoint(x: cx, y: pill.midY), anchor: .center)
                }

                // маркер текущей позиции: линия и треугольник
                let fraction = min(1, max(0, model.currentTime / duration))
                let px = min(max(CGFloat(fraction) * w, 1), w - 1)
                let accent = theme.accent
                ctx.fill(Path(CGRect(x: px - 1, y: 0, width: 2, height: size.height)), with: .color(accent))
                var tri = Path()
                tri.move(to: CGPoint(x: px - 5, y: 0))
                tri.addLine(to: CGPoint(x: px + 5, y: 0))
                tri.addLine(to: CGPoint(x: px, y: 7))
                tri.closeSubpath()
                ctx.fill(tri, with: .color(accent))
            }
        }
        .frame(height: height)
        .contentShape(Rectangle())
        .overlay {
            GeometryReader { geo in
                let w = max(geo.size.width, 1)
                Color.clear
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let p):
                            hoverX = p.x
                            onActivity()
                        case .ended:
                            hoverX = nil
                        }
                    }
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { v in
                                dragging = true
                                seeking = true
                                focused = true      // после клика работают стрелки
                                onActivity()
                                model.scrub(to: Double(v.location.x / w))
                            }
                            .onEnded { v in
                                model.endScrub(at: Double(v.location.x / w))
                                dragging = false
                                seeking = false
                            }
                    )
            }
        }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .rightArrow], phases: [.down, .repeat]) { press in
            let unit = press.modifiers.contains(.shift) ? 1.0 : 1.0 / max(1, model.frameRate)
            model.step(by: press.key == .rightArrow ? unit : -unit)
            onActivity()
            return .handled
        }
    }
}
