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
                .background(RoundedRectangle(cornerRadius: 4).fill(theme.card))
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
                MetaTable(rows: tab == 1 ? info : all, showHelp: tab == 2)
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

/// Таблица «Поле / Параметр»: первый столбец по ширине самого длинного названия, границу можно сдвинуть мышью
struct MetaTable: View {
    let rows: [MetaRow]
    var showHelp = false   // значки «?» с описанием поля — только у «Все метаданные»
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @State private var custom: CGFloat? = TableWidths.savedMetaName()   // подвинутую границу помним между запусками
    @State private var start: CGFloat?

    private var width: CGFloat {
        custom ?? min(340, (rows.map { textWidth($0.name) }.max() ?? 80) + 14)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                if showHelp { Color.clear.frame(width: 29, height: 1) }   // место под значок «?» (18 + отступ 11)
                Text(settings.t("mdFieldName")).frame(width: width, alignment: .leading)
                Rectangle().fill(theme.border).frame(width: 1, height: 14)
                    .padding(.horizontal, 5)
                    .contentShape(Rectangle().inset(by: -4))
                    .onHover { if $0 { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() } }
                    .gesture(DragGesture(minimumDistance: 1)
                        .onChanged { v in
                            if start == nil { start = width }
                            custom = min(520, max(70, (start ?? width) + v.translation.width))
                        }
                        .onEnded { _ in start = nil; TableWidths.saveMetaName(custom) })
                Text(settings.t("mdValue")).frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(theme.secondary)
            .padding(.horizontal, 10).padding(.vertical, 6)
            Divider()
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in
                        HStack(alignment: .top, spacing: 11) {
                            if showHelp { MetaHelpButton(row: r) }
                            Text(r.name).frame(width: width, alignment: .leading)
                            Text(r.value).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .font(.system(size: 13))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(i % 2 == 0 ? Color.clear : theme.field.opacity(0.5))
                    }
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: Metrics.rSmallCard).fill(theme.field.opacity(0.35)))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.rSmallCard))
    }
}
