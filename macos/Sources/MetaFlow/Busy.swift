import SwiftUI

/// Индикатор «Sliding Dots»: три круглые точки скользят слева направо внутри неподвижных скобок  [ • • • ].
/// Цвет берётся из активной темы. При включённой настройке «Уменьшить движение» точки стоят на месте.
struct SlidingDotsIndicator: View {
    var scale: CGFloat = 1
    @Environment(\.theme) var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let dot: CGFloat = 7          // размер точки
    private let gap: CGFloat = 7          // расстояние между точками
    private let track: CGFloat = 64       // ширина окна между скобками
    private let cycle: Double = 1.1       // полный цикл, секунд

    private var groupWidth: CGFloat { dot * 3 + gap * 2 }

    var body: some View {
        let k = scale
        HStack(spacing: 6 * k) {
            bracket("[", k)
            ZStack(alignment: .leading) {
                if reduceMotion {
                    // Без движения: три точки стоят посередине
                    dots(k).offset(x: (track - groupWidth) * k / 2)
                } else {
                    TimelineView(.animation) { context in
                        let t = context.date.timeIntervalSinceReferenceDate
                        let phase = CGFloat(t.truncatingRemainder(dividingBy: cycle) / cycle)   // 0…1
                        // Точки появляются из левой скобки и целиком уходят в правую; затем всё повторяется
                        dots(k).offset(x: (-groupWidth + (track + groupWidth) * phase) * k)
                    }
                }
            }
            .frame(width: track * k, height: dot * k, alignment: .leading)
            .clipped()
            bracket("]", k)
        }
        .accessibilityHidden(true)
    }

    private func dots(_ k: CGFloat) -> some View {
        HStack(spacing: gap * k) {
            ForEach(0..<3, id: \.self) { _ in
                Circle().fill(theme.accent).frame(width: dot * k, height: dot * k)
            }
        }
    }

    private func bracket(_ s: String, _ k: CGFloat) -> some View {
        Text(s)
            .font(.system(size: 26 * k, weight: .light, design: .monospaced))
            .foregroundColor(theme.secondary)
    }
}

/// Окно при долгих действиях (дольше 2 секунд): индикатор, название действия и подробности.
struct BusyOverlay: View {
    let label: String
    let detail: String?
    @Environment(\.theme) var theme

    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .contentShape(Rectangle())   // блокирует клики под окном

            VStack(spacing: 20) {
                SlidingDotsIndicator(scale: 1.4)

                Text(label)
                    .font(.system(size: 18, weight: .semibold))
                if let detail {
                    Text(detail)
                        .font(.system(size: 14))
                        .foregroundColor(theme.secondary)
                }
            }
            .padding(.horizontal, 44)
            .padding(.vertical, 30)
            .foregroundColor(theme.text)
            .liquidGlass(cornerRadius: Metrics.rPanel + 2, tint: 0.45)
        }
        .transition(.opacity)
    }
}
