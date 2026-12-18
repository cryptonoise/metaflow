import SwiftUI
import AppKit
import AVFoundation
import ImageIO

/// Высота нижней области редактора меняется перетаскиванием
struct EditorHeightDivider: View {
    @Binding var height: Double
    var current: CGFloat = 260
    @Environment(\.theme) var theme
    @State private var start: Double?

    var body: some View {
        ZStack {
            Rectangle().fill(theme.border).frame(height: 1)
            Image(systemName: "arrow.up.and.down")
                .font(.system(size: 9, weight: .bold))
                .frame(width: 38, height: 14)
                .background(RoundedRectangle(cornerRadius: 4).fill(theme.sidebar))
        }
        .frame(height: 18)
        .contentShape(Rectangle())
        .onHover { if $0 { NSCursor.resizeUpDown.push() } else { NSCursor.pop() } }
        .onTapGesture(count: 2) { height = 0 }   // двойной клик возвращает адаптивную высоту
        .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .onChanged { v in
                if start == nil { start = height == 0 ? Double(current) : height }
                height = min(520, max(160, (start ?? height) - Double(v.translation.height)))
            }
            .onEnded { _ in start = nil })
    }
}

/// Вкладки слева: поля, сведения о файле, все метаданные
struct EditorBottom: View {
    @ObservedObject var item: MediaItem
    var auto = false
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @State private var tab = 0
    @State private var info: [MetaRow] = []
    @State private var all: [MetaRow] = []

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 6) {
                ForEach(Array(["square.and.pencil", "info.circle", "list.bullet.rectangle"].enumerated()), id: \.offset) { i, icon in
                    Button { tab = i } label: {
                        Image(systemName: icon)
                            .font(.system(size: 15))
                            .frame(width: 34, height: 34)
                            .background(RoundedRectangle(cornerRadius: 8).fill(tab == i ? theme.accent.opacity(0.2) : theme.chip))
                    }
                    .buttonStyle(.plain)
                    .help(settings.t(["tabFields", "tabInfo", "ctxAllMeta"][i]))
                }
            }
            if tab == 0 {
                if auto { EditorFields(item: item) } else { ScrollView { EditorFields(item: item) } }
            } else {
                // ширину столбцов можно менять мышью
                let rows = tab == 1 ? info : all
                let first = min(420, max(80, (rows.map { textWidth($0.name) }.max() ?? 100) + 24))
                Table(rows) {
                    TableColumn(settings.t("mdFieldName"), value: \.name).width(min: 70, ideal: first, max: 520)
                    TableColumn(settings.t("mdValue"), value: \.value)
                }
                .id("\(tab)-\(rows.count)")
                .frame(minHeight: auto ? 260 : 0)
            }
        }
        .task {
            info = await fileInfo()
            all = (try? await ExifToolService.readAll(url: item.url)) ?? []
        }
    }

    private func fileInfo() async -> [MetaRow] {
        var pairs: [(String, String)] = [(settings.t("infoPath"), item.url.path)]
        let a = (try? FileManager.default.attributesOfItem(atPath: item.url.path)) ?? [:]
        if let size = a[.size] as? Int64 {
            pairs.append((settings.t("infoSize"), ByteCountFormatter.string(fromByteCount: size, countStyle: .file)))
        }
        for (key, attr) in [("infoCreated", FileAttributeKey.creationDate), ("infoModified", .modificationDate)] {
            if let d = a[attr] as? Date { pairs.append((settings.t(key), d.formatted())) }
        }
        if item.kind == .video {
            let asset = AVURLAsset(url: item.url)
            if let d = try? await asset.load(.duration) {
                pairs.append((settings.t("infoDuration"), String(format: "%.2f s", d.seconds)))
            }
            for track in (try? await asset.load(.tracks)) ?? [] {
                let isVideo = track.mediaType == .video
                if !isVideo && track.mediaType != .audio { continue }
                if let f = try? await track.load(.formatDescriptions).first {
                    let c = CMFormatDescriptionGetMediaSubType(f)
                    let name = String(bytes: [24, 16, 8, 0].map { UInt8((c >> $0) & 255) }, encoding: .macOSRoman) ?? "?"
                    pairs.append((settings.t(isVideo ? "infoVideoCodec" : "infoAudioCodec"), name))
                }
                if isVideo, let v = try? await track.load(.naturalSize, .nominalFrameRate) {
                    let (size, fps) = v
                    pairs.append((settings.t("infoResolution"), "\(Int(size.width))×\(Int(size.height))"))
                    pairs.append((settings.t("infoFrameRate"), String(format: "%.3g fps", fps)))
                }
            }
        } else if let src = CGImageSourceCreateWithURL(item.url as CFURL, nil),
                  let p = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
                  let w = p[kCGImagePropertyPixelWidth] as? Int, let h = p[kCGImagePropertyPixelHeight] as? Int {
            pairs.append((settings.t("infoResolution"), "\(w)×\(h)"))
        }
        return pairs.map { MetaRow(group: "File", name: $0.0, value: $0.1) }
    }
}
