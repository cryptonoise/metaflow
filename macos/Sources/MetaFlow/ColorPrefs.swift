import SwiftUI
import AppKit

/// Цвета выделения в блоках ключевых слов (хранятся как #RRGGBB)
enum KWColors {
    static let presets = ["#F8D5C0", "#F4C4BE", "#F7E3A8", "#F2C84B", "#BFE36A", "#B8E0C8",
                          "#C9E0F5", "#DCD3F2", "#C9A8F0", "#F5B26B", "#F29B9B", "#E5484D"]

    /// Цвета по умолчанию для каждой темы — всегда из готовой палитры; порядок: топ-10, дубли, орфография
    private static let themeDefaults: [String: [String: String]] = [
        "dark":   ["colorTop10": "#F5B26B", "colorDup": "#C9A8F0", "colorSpell": "#E5484D"],
        "light":  ["colorTop10": "#F2C84B", "colorDup": "#C9A8F0", "colorSpell": "#E5484D"],
        "mint":   ["colorTop10": "#F8D5C0", "colorDup": "#C9A8F0", "colorSpell": "#E5484D"],
        "forest": ["colorTop10": "#F2C84B", "colorDup": "#C9A8F0", "colorSpell": "#F29B9B"],
        "sunset": ["colorTop10": "#F7E3A8", "colorDup": "#C9E0F5", "colorSpell": "#F29B9B"],
        "sand":   ["colorTop10": "#B8E0C8", "colorDup": "#C9A8F0", "colorSpell": "#E5484D"],
    ]

    /// Цвет по умолчанию для настройки `key` в теме `themeID`
    static func defaultHex(_ key: String, themeID: String) -> String {
        themeDefaults[themeID]?[key] ?? themeDefaults["mint"]![key] ?? "#F8D5C0"
    }

    /// Итоговый цвет: сохранённый выбор пользователя, а если его нет (пусто) — цвет текущей темы
    static func resolve(_ stored: String, key: String, themeID: String) -> String {
        stored.isEmpty ? defaultHex(key, themeID: themeID) : stored
    }
}

extension NSColor {
    convenience init(hexString s: String) {
        let v = UInt32(s.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0
        self.init(srgbRed: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255,
                  blue: CGFloat(v & 255) / 255, alpha: 1)
    }
    var hexString: String {
        let c = usingColorSpace(.sRGB) ?? self
        return String(format: "#%02X%02X%02X", Int((c.redComponent * 255).rounded()),
                      Int((c.greenComponent * 255).rounded()), Int((c.blueComponent * 255).rounded()))
    }
}

/// Цветовой круг: оттенок по углу, насыщенность по расстоянию от центра
private struct ColorWheel: View {
    @Binding var hue: Double
    @Binding var sat: Double
    let bri: Double
    private let size: CGFloat = 150

    var body: some View {
        ZStack {
            Circle().fill(AngularGradient(gradient: Gradient(colors: (0...12).map { Color(hue: Double($0) / 12, saturation: 1, brightness: 1) }),
                                          center: .center))
            Circle().fill(RadialGradient(colors: [.white, .white.opacity(0)], center: .center, startRadius: 0, endRadius: size / 2))
            Circle().fill(Color.black.opacity(1 - bri))
            Circle()
                .stroke(Color.white, lineWidth: 2)
                .background(Circle().fill(Color(hue: hue, saturation: sat, brightness: bri)))
                .shadow(radius: 1.5)
                .frame(width: 16, height: 16)
                .offset(x: cos(hue * 2 * .pi) * sat * size / 2, y: sin(hue * 2 * .pi) * sat * size / 2)
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { v in
            let dx = v.location.x - size / 2, dy = v.location.y - size / 2
            var a = atan2(dy, dx) / (2 * .pi)
            if a < 0 { a += 1 }
            hue = a
            sat = min(1, sqrt(dx * dx + dy * dy) / (size / 2))
        })
    }
}

/// Цветной индикатор: по клику открывается палитра готовых цветов и цветовой круг, внизу «Сброс», «Отмена» и «ОК»
struct ColorSwatchButton: View {
    let title: String
    let key: String
    @AppStorage private var stored: String
    @EnvironmentObject var settings: AppSettings
    @State private var open = false

    /// В хранилище пусто = цвет следует за выбранной темой; иначе — цвет, выбранный пользователем
    init(title: String, key: String) {
        self.title = title
        self.key = key
        _stored = AppStorage(wrappedValue: "", key)
    }

    private var hex: String { KWColors.resolve(stored, key: key, themeID: settings.themeID) }

    var body: some View {
        Button { open.toggle() } label: {
            RoundedRectangle(cornerRadius: 5)
                .fill(Color(nsColor: NSColor(hexString: hex)))
                .frame(width: 22, height: 22)
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.gray.opacity(0.6), lineWidth: 1))
        }
        .buttonStyle(PressStyle())
        .help(settings.t("colorTip"))
        .accessibilityLabel(title)
        .id(key)
        .popover(isPresented: $open, arrowEdge: .bottom) {
            // Содержимое создаётся при каждом открытии с текущим цветом — белого «по умолчанию» не бывает
            ColorPopoverContent(initialHex: hex,
                                onReset: { stored = ""; open = false },
                                onCancel: { open = false },
                                onApply: { stored = $0; open = false })
        }
    }
}

/// Содержимое окна выбора цвета; начальный цвет задаётся при создании, поэтому первый кадр уже правильный
private struct ColorPopoverContent: View {
    let onReset: () -> Void
    let onCancel: () -> Void
    let onApply: (String) -> Void
    @EnvironmentObject var settings: AppSettings
    @State private var hue: Double
    @State private var sat: Double
    @State private var bri: Double

    init(initialHex: String, onReset: @escaping () -> Void, onCancel: @escaping () -> Void,
         onApply: @escaping (String) -> Void) {
        self.onReset = onReset
        self.onCancel = onCancel
        self.onApply = onApply
        let c = NSColor(hexString: initialHex).usingColorSpace(.sRGB) ?? .white
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0
        c.getHue(&h, saturation: &s, brightness: &b, alpha: nil)
        _hue = State(initialValue: Double(h))
        _sat = State(initialValue: Double(s))
        _bri = State(initialValue: Double(b))
    }

    private var pending: Color { Color(hue: hue, saturation: sat, brightness: bri) }

    private func load(_ h: String) {
        let c = NSColor(hexString: h).usingColorSpace(.sRGB) ?? .white
        var hh: CGFloat = 0, ss: CGFloat = 0, bb: CGFloat = 0
        c.getHue(&hh, saturation: &ss, brightness: &bb, alpha: nil)
        hue = Double(hh); sat = Double(ss); bri = Double(bb)
    }

    var body: some View {
        VStack(spacing: 14) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(26), spacing: 8), count: 6), spacing: 10) {
                ForEach(KWColors.presets, id: \.self) { p in
                    Button { load(p) } label: {
                        Circle().fill(Color(nsColor: NSColor(hexString: p))).frame(width: 24, height: 24)
                            .overlay(Circle().stroke(Color.gray.opacity(0.5), lineWidth: 1))
                            .overlay(Circle().stroke(Color.accentColor, lineWidth: pending.hexValue == p ? 2.5 : 0).padding(-3))
                    }
                    .buttonStyle(PressStyle())
                }
            }
            Divider()
            HStack(alignment: .center, spacing: 14) {
                ColorWheel(hue: $hue, sat: $sat, bri: bri)
                // правая колонка тянется до правого края окна — по нему же заканчивается кнопка «ОК»
                VStack(alignment: .leading, spacing: 8) {
                    RoundedRectangle(cornerRadius: 7).fill(pending).frame(maxWidth: .infinity).frame(height: 36)
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.gray.opacity(0.5), lineWidth: 1))
                    Text(pending.hexValue).font(.system(size: 12).monospaced()).foregroundColor(.secondary)
                    Slider(value: $bri, in: 0.3...1).frame(maxWidth: .infinity)
                }
                .frame(maxWidth: .infinity)
            }
            HStack(spacing: 8) {
                // «Сброс» — к цвету по умолчанию текущей темы (он есть в палитре сверху)
                Button(action: onReset) { Text(settings.t("colorReset")) }
                    .buttonStyle(DialogButtonStyle(soft: true, compact: true))
                Spacer(minLength: 0)
                Button(action: onCancel) { Text(settings.t("cancel")) }
                    .buttonStyle(DialogButtonStyle(compact: true))
                    .keyboardShortcut(.cancelAction)
                Button { onApply(pending.hexValue) } label: { Text(settings.t("colorApply")) }
                    .buttonStyle(DialogButtonStyle(primary: true, compact: true))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(14)
        .frame(width: 340)
    }
}

extension Color {
    var hexValue: String { NSColor(self).hexString }
}
