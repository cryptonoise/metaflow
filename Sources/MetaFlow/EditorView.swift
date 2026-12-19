import SwiftUI
import AppKit

/// Редактор файла на всё окно: большое превью в оригинальном качестве, три поля и кнопки навигации.
/// Это не отдельное окно, а слой поверх содержимого окна программы (перекрывает сайдбар и панели).
struct EditorView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @State private var image: NSImage?
    @State private var keys: Any?
    @AppStorage("editorHeight") private var bottom: Double = 0   // 0 — по содержимому
    @State private var measured: CGFloat = 260

    var body: some View {
        Group {
            if let item = state.editorItem {
                content(item)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.window)
        .contentShape(Rectangle())
        .foregroundColor(theme.text)
        // стрелки листают файлы, пока курсор не в текстовом поле
        .onAppear {
            keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                let plain = event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty
                guard plain, state.editorItem != nil, event.keyCode == 123 || event.keyCode == 124,
                      !(event.window?.firstResponder is NSTextView) else { return event }
                state.editorStep(event.keyCode == 123 ? -1 : 1)
                return nil
            }
        }
        .onDisappear {
            if let k = keys { NSEvent.removeMonitor(k); keys = nil }
        }
    }

    @ViewBuilder
    private func content(_ item: MediaItem) -> some View {
        VStack(spacing: 0) {
            topBar(item)

            Color.clear.frame(height: 10)

            // Большое превью с масштабированием
            ZStack {
                theme.card
                if item.kind == .video {
                    // Видео: большая кнопка воспроизведения и полоса перемотки
                    VideoPreviewView(url: item.url, still: image)
                        .id(item.id)
                } else if let image {
                    ZoomableImageView(image: image)
                        .id(item.id)
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .frame(minHeight: 160)

            EditorHeightDivider(height: $bottom, current: measured)

            EditorBottom(item: item, auto: bottom == 0)
                .id(item.id)
                .padding(.horizontal, 20)
                .padding(.bottom, 10)
                .frame(maxWidth: .infinity)
                .frame(height: bottom == 0 ? nil : bottom)
                .background(theme.card)   // тот же фон, что у карточек в рабочей зоне: поля лежат на нём так же
                .background(GeometryReader { g in
                    Color.clear
                        .onAppear { measured = g.size.height }
                        .onChange(of: g.size.height) { measured = $0 }
                })
        }
        .task(id: item.id) { await loadPreview(item) }
    }

    /// Верхняя панель: слева тип файла, имя и счётчик; справа листалка, «Сохранить» и «Назад»
    private func topBar(_ item: MediaItem) -> some View {
        HStack(spacing: 12) {
            Image(systemName: item.kind == .video ? "video" : "photo")
                .font(.system(size: 14))
                .foregroundColor(theme.secondary)
                .help(item.kind == .video ? settings.t("kindVideo") : settings.t("kindPhoto"))
            Text(item.url.lastPathComponent)
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(1)
                .truncationMode(.middle)

            // Счётчик: «2 из 50» цветом темы оформления в рамке
            Text(settings.t("editorCounter", state.editorIndex + 1, state.editorItems.count))
                .font(.system(size: 13, weight: .bold).monospacedDigit())
                .foregroundColor(theme.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(theme.accent.opacity(0.14))
                .overlay(Capsule().stroke(theme.accent.opacity(0.55), lineWidth: 1))
                .clipShape(Capsule())
                .fixedSize()

            Spacer(minLength: 12)

            // Листалка  <  |  >  (по кругу)
            HStack(spacing: 0) {
                Button { state.editorStep(-1) } label: {
                    Image(systemName: "chevron.left").font(.system(size: 16, weight: .semibold))
                        .frame(width: 38, height: 30)
                }
                .keyboardShortcut(.leftArrow, modifiers: .command)
                .help(settings.t("tipPrev"))

                Rectangle().fill(theme.border).frame(width: 1, height: 20)

                Button { state.editorStep(1) } label: {
                    Image(systemName: "chevron.right").font(.system(size: 16, weight: .semibold))
                        .frame(width: 38, height: 30)
                }
                .keyboardShortcut(.rightArrow, modifiers: .command)
                .help(settings.t("tipNext"))
            }
            .buttonStyle(SoftButtonStyle(radius: Metrics.rButton))
            .foregroundColor(theme.text)
            .background(theme.field)
            .overlay(RoundedRectangle(cornerRadius: Metrics.rButton).stroke(theme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: Metrics.rButton))

            // Сохранить (с индикатором несохранённых изменений)
            Button { state.editorSave() } label: {
                HStack(spacing: 8) {
                    Text(settings.t("save")).font(.system(size: 14, weight: .semibold))
                    if state.editorDirtyCount > 0 {
                        Text("\(state.editorDirtyCount)")
                            .font(.system(size: 11, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Theme.warn)
                            .foregroundColor(.black)
                            .clipShape(Capsule())
                    }
                }
                .frame(height: 20)
            }
            .buttonStyle(AccentButtonStyle())
            .keyboardShortcut(.return, modifiers: .command)
            .help(settings.t("tipEditorSave"))

            // Назад в основное окно (выделена рамкой)
            Button { state.editorCancel() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.uturn.backward").font(.system(size: 13, weight: .bold))
                    Text(settings.t("back")).font(.system(size: 14, weight: .bold))
                }
                .frame(height: 20)
            }
            .buttonStyle(BackButtonStyle())
            .keyboardShortcut(.cancelAction)
            .help(settings.t("tipBack"))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 9)
        .liquidGlass(cornerRadius: Metrics.rPanel, tint: 0.38)
        .padding(.horizontal, 12)
        .padding(.top, 8)
    }

    private func loadPreview(_ item: MediaItem) async {
        // Пока грузится оригинал, показываем то, что уже есть в кэше превью
        image = ThumbnailLoader.shared.cached(item.url, width: 1600)
            ?? ThumbnailLoader.shared.cached(item.url, width: Int(settings.thumbSize))
        if let full = await FullImageLoader.load(url: item.url, kind: item.kind) {
            if Task.isCancelled { return }
            image = full
        }

        // Заранее готовим превью соседних файлов (оригиналы не грузим, чтобы не расходовать память)
        let n = state.editorItems.count
        if n > 1 {
            for delta in [1, -1] {
                let neighbor = state.editorItems[(state.editorIndex + delta + n) % n]
                _ = await ThumbnailLoader.shared.load(neighbor.url, width: 1600)
                if Task.isCancelled { return }
            }
        }
    }
}

// MARK: - Масштабирование и перемещение изображения

struct ZoomableImageView: View {
    let image: NSImage
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @State private var zoom: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var dragBase: CGSize?
    @State private var viewSize: CGSize = .zero

    private let maxZoom: CGFloat = 8

    /// Размер изображения при масштабе «по размеру окна»
    private var fitSize: CGSize {
        let iw = max(image.size.width, 1), ih = max(image.size.height, 1)
        guard viewSize.width > 0, viewSize.height > 0 else { return .zero }
        let scale = min(viewSize.width / iw, viewSize.height / ih)
        return CGSize(width: iw * scale, height: ih * scale)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: fitSize.width * zoom, height: fitSize.height * zoom)
                    .offset(offset)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .contentShape(Rectangle())
            .gesture(
                // Зажать кнопку мыши и двигать — перемещение увеличенного изображения
                DragGesture(minimumDistance: 1)
                    .onChanged { v in
                        if dragBase == nil { dragBase = offset }
                        let base = dragBase ?? .zero
                        offset = clamp(CGSize(width: base.width + v.translation.width,
                                              height: base.height + v.translation.height), zoom: zoom)
                    }
                    .onEnded { _ in dragBase = nil }
            )
            .background(
                ZoomEventCatcher(
                    onScroll: { delta, anchor in setZoom(zoom * exp(delta), anchor: anchor) },
                    onMagnify: { m, anchor in setZoom(zoom * (1 + m), anchor: anchor) })
            )
            .overlay(alignment: .bottomTrailing) { controls }
            .onAppear { viewSize = geo.size }
            .onChange(of: geo.size) { _, new in
                viewSize = new
                offset = clamp(offset, zoom: zoom)
            }
        }
    }

    private var controls: some View {
        HStack(spacing: 4) {
            Text("\(Int((zoom * 100).rounded()))%")
                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                .foregroundColor(theme.secondary)
                .frame(width: 48)
            zoomButton("minus.magnifyingglass", tip: settings.t("tipZoomOut")) { setZoom(zoom / 1.25, anchor: nil) }
            zoomButton("plus.magnifyingglass", tip: settings.t("tipZoomIn")) { setZoom(zoom * 1.25, anchor: nil) }
            zoomButton("arrow.up.left.and.down.right.magnifyingglass", tip: settings.t("tipZoomReset")) {
                withAnimation(.easeOut(duration: 0.15)) {
                    zoom = 1
                    offset = .zero
                }
            }
        }
        .padding(6)
        .liquidGlass(cornerRadius: Metrics.rSmallCard, tint: 0.40)
        .padding(14)
    }

    private func zoomButton(_ icon: String, tip: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17))
                .frame(width: 30, height: 26)
        }
        .buttonStyle(SoftButtonStyle())
        .foregroundColor(theme.text)
        .help(tip)
    }

    /// Масштаб вокруг точки (координаты от центра окна изображения); nil — вокруг центра
    private func setZoom(_ target: CGFloat, anchor: CGPoint?) {
        let z = min(maxZoom, max(1, target))
        let k = z / zoom
        let q = anchor ?? .zero
        var o = CGSize(width: q.x + (offset.width - q.x) * k, height: q.y + (offset.height - q.y) * k)
        if z == 1 { o = .zero }
        zoom = z
        offset = clamp(o, zoom: z)
    }

    /// Не даём утащить изображение за границы окна
    private func clamp(_ o: CGSize, zoom z: CGFloat) -> CGSize {
        let maxX = max(0, (fitSize.width * z - viewSize.width) / 2)
        let maxY = max(0, (fitSize.height * z - viewSize.height) / 2)
        return CGSize(width: min(maxX, max(-maxX, o.width)), height: min(maxY, max(-maxY, o.height)))
    }
}

/// Ловит колесо мыши и щипок на трекпаде над своей областью. Клики и перетаскивание пропускает дальше.
struct ZoomEventCatcher: NSViewRepresentable {
    let onScroll: (CGFloat, CGPoint) -> Void
    let onMagnify: (CGFloat, CGPoint) -> Void

    final class CatcherView: NSView {
        var monitor: Any?
        var onScroll: ((CGFloat, CGPoint) -> Void)?
        var onMagnify: ((CGFloat, CGPoint) -> Void)?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }   // мышь проходит сквозь

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            removeMonitor()
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .magnify]) { [weak self] event in
                guard let self, let win = self.window, event.window === win else { return event }
                let p = self.convert(event.locationInWindow, from: nil)
                guard self.bounds.contains(p) else { return event }
                // точка относительно центра, ось Y сверху вниз (как в SwiftUI)
                let q = CGPoint(x: p.x - self.bounds.width / 2, y: self.bounds.height / 2 - p.y)
                if event.type == .scrollWheel {
                    let d = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY * 0.01 : event.scrollingDeltaY * 0.1
                    self.onScroll?(d, q)
                } else {
                    self.onMagnify?(event.magnification, q)
                }
                return nil
            }
        }

        func removeMonitor() {
            if let m = monitor { NSEvent.removeMonitor(m) }
            monitor = nil
        }

        deinit { removeMonitor() }
    }

    func makeNSView(context: Context) -> CatcherView {
        let v = CatcherView()
        v.onScroll = onScroll
        v.onMagnify = onMagnify
        return v
    }

    func updateNSView(_ v: CatcherView, context: Context) {
        v.onScroll = onScroll
        v.onMagnify = onMagnify
    }

    static func dismantleNSView(_ v: CatcherView, coordinator: ()) {
        v.removeMonitor()
    }
}

struct EditorFields: View {
    @ObservedObject var item: MediaItem
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    private var titleColor: Color { item.values.title.count > settings.limitTitle ? Theme.bad : Theme.good }
    private var descColor: Color { item.values.description.count > settings.limitDescription ? Theme.bad : Theme.good }
    private var kwCount: Int { item.values.keywords.count }
    private var kwColor: Color { kwCount > settings.limitKeywords ? Theme.bad : Theme.good }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FieldHeader(title: settings.t("title"), count: item.values.title.count,
                        limit: settings.limitTitle, color: titleColor,
                        hasValue: !item.values.title.isEmpty, copyText: item.values.title) {
                state.clearField(.title, of: item)
            }
            SyncedTextField(item: item, keyPath: \.title, multiline: false) {
                state.setTitle($0, for: item)
            }

            FieldHeader(title: settings.t("description"), count: item.values.description.count,
                        limit: settings.limitDescription, color: descColor,
                        hasValue: !item.values.description.isEmpty, copyText: item.values.description) {
                state.clearField(.description, of: item)
            }
            SyncedTextField(item: item, keyPath: \.description, multiline: true) {
                state.setDescription($0, for: item)
            }

            FieldHeader(title: settings.t("keywords"), count: kwCount,
                        limit: settings.limitKeywords, color: kwColor,
                        hasValue: kwCount > 0, copyText: item.values.keywords.joined(separator: ", ")) {
                state.clearField(.keywords, of: item)
            }
            KeywordsEditor(item: item)
        }
    }
}

struct AccentButtonStyle: ButtonStyle {
    @Environment(\.theme) var theme
    @Environment(\.isEnabled) var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(theme.accent.opacity(configuration.isPressed ? 0.7 : 1))
            .foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.rButton))
            .opacity(isEnabled ? 1 : 0.4)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct BackButtonStyle: ButtonStyle {
    @Environment(\.theme) var theme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .foregroundColor(theme.accent)
            .background(theme.accent.opacity(configuration.isPressed ? 0.30 : 0.12))
            .overlay(RoundedRectangle(cornerRadius: Metrics.rButton).stroke(theme.accent, lineWidth: 1.5))
            .clipShape(RoundedRectangle(cornerRadius: Metrics.rButton))
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}
