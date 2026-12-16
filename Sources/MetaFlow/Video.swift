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
            await MainActor.run {
                if seconds.isFinite && seconds > 0 { self?.duration = seconds }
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
    /// Курсор над видео, над нижней полосой и над самой полосой перемотки отслеживаются отдельно:
    /// вложенные области наведения «перехватывают» курсор друг у друга, и полоса пряталась под курсором
    @State private var hoverVideo = false
    @State private var hoverBar = false
    @State private var hoverSeek = false
    @State private var seeking = false
    @State private var holdVisible = false
    @State private var hideTask: Task<Void, Never>?

    init(url: URL, still: NSImage?) {
        self.still = still
        _model = StateObject(wrappedValue: VideoPlayerModel(url: url))
    }

    private var pointerInside: Bool { hoverVideo || hoverBar || hoverSeek || seeking }
    private var showBar: Bool { !model.isPlaying || pointerInside || holdVisible }

    /// Полоса уходит не сразу, а через полсекунды после того, как курсор её покинул
    private func pointerChanged() {
        hideTask?.cancel()
        if pointerInside {
            holdVisible = true
        } else {
            hideTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 600_000_000)
                if !Task.isCancelled { holdVisible = false }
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
            switch phase {
            case .active: hoverVideo = true
            case .ended: hoverVideo = false
            }
        }
        .overlay(alignment: .bottom) {
            VideoControlBar(model: model, hoverSeek: $hoverSeek, seeking: $seeking)
                .onContinuousHover { phase in
                    switch phase {
                    case .active: hoverBar = true
                    case .ended: hoverBar = false
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 14)
                .offset(y: showBar ? 0 : 90)
                .opacity(showBar ? 1 : 0)
                .allowsHitTesting(showBar)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: showBar)
        }
        .onChange(of: hoverVideo) { _, _ in pointerChanged() }
        .onChange(of: hoverBar) { _, _ in pointerChanged() }
        .onChange(of: hoverSeek) { _, _ in pointerChanged() }
        .onChange(of: seeking) { _, _ in pointerChanged() }
        .clipped()
        .onDisappear { model.stop() }
    }
}

// MARK: - Нижняя полоса: плей/пауза, время, перемотка

struct VideoControlBar: View {
    @ObservedObject var model: VideoPlayerModel
    @Binding var hoverSeek: Bool
    @Binding var seeking: Bool
    @EnvironmentObject var settings: AppSettings

    var body: some View {
        HStack(spacing: 12) {
            Button { model.toggle() } label: {
                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 18))
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(model.isPlaying ? settings.t("tipPause") : settings.t("tipPlay"))

            Text("\(formatClock(model.currentTime)) / \(formatClock(model.duration))")
                .font(.system(size: 13, weight: .medium).monospacedDigit())
                .fixedSize()

            VideoSeekBar(model: model, hoverSeek: $hoverSeek, seeking: $seeking)
        }
        .foregroundColor(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color.black.opacity(0.35))
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: Metrics.rSmallCard))
        .overlay(RoundedRectangle(cornerRadius: Metrics.rSmallCard).stroke(Color.white.opacity(0.14), lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture { }   // клик по полосе не должен ставить видео на паузу
    }
}

struct VideoSeekBar: View {
    @ObservedObject var model: VideoPlayerModel
    @Binding var hoverSeek: Bool
    @Binding var seeking: Bool
    @Environment(\.theme) var theme
    @State private var hoverX: CGFloat?
    @State private var dragging = false

    var body: some View {
        GeometryReader { geo in
            let w = max(geo.size.width, 1)
            let fraction = model.duration > 0 ? min(1, max(0, model.currentTime / model.duration)) : 0
            let active = hoverX != nil || dragging
            let thickness: CGFloat = active ? 6 : 4

            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.28)).frame(height: thickness)
                Capsule().fill(theme.accent).frame(width: w * CGFloat(fraction), height: thickness)
                Circle()
                    .fill(Color.white)
                    .frame(width: 13, height: 13)
                    .offset(x: w * CGFloat(fraction) - 6.5)
                    .opacity(active ? 1 : 0)

                // Время под курсором, как на YouTube
                if let hx = hoverX, model.duration > 0 {
                    Text(formatClock(Double(min(max(hx / w, 0), 1)) * model.duration))
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.8))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .fixedSize()
                        .offset(x: min(max(hx - 22, 0), max(w - 46, 0)), y: -28)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let p):
                    hoverX = p.x
                    if !hoverSeek { hoverSeek = true }
                case .ended:
                    hoverX = nil
                    hoverSeek = false
                }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        dragging = true
                        seeking = true
                        model.scrub(to: Double(v.location.x / w))
                    }
                    .onEnded { v in
                        model.endScrub(at: Double(v.location.x / w))
                        dragging = false
                        seeking = false
                    }
            )
            .animation(.easeOut(duration: 0.12), value: active)
        }
        .frame(height: 24)
    }
}
