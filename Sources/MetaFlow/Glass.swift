import SwiftUI

// MARK: - Liquid Glass
//
// На macOS 26 и новее используется системный эффект Liquid Glass (`glassEffect`).
// На более старых системах (и при сборке старым Xcode) рисуется его аналог:
// полупрозрачная поверхность с размытием, тонировкой темы, световой границей и бликом сверху.

struct LiquidGlass: ViewModifier {
    let radius: CGFloat
    /// Насколько сильно поверхность тонируется цветом темы (0…1): у окон с текстом выше, у панелей ниже
    var tint: Double = 0.30
    @Environment(\.theme) var theme

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: radius, style: .continuous) }

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            content
                .background(theme.window.opacity(tint * 0.6), in: shape)
                .glassEffect(.regular, in: shape)
        } else {
            legacy(content)
        }
        #else
        legacy(content)
        #endif
    }

    private func legacy(_ content: Content) -> some View {
        content
            .background(theme.window.opacity(tint))
            .background(.ultraThinMaterial)
            .clipShape(shape)
            // отражение: светлый блик в верхней части
            .overlay(
                shape.fill(LinearGradient(colors: [Color.white.opacity(theme.isDark ? 0.10 : 0.30), Color.clear],
                                          startPoint: .top, endPoint: .center))
                    .allowsHitTesting(false)
            )
            // тонкая световая граница
            .overlay(
                shape.strokeBorder(
                    LinearGradient(colors: [Color.white.opacity(theme.isDark ? 0.30 : 0.70),
                                            Color.white.opacity(0.04),
                                            Color.white.opacity(theme.isDark ? 0.12 : 0.40)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1)
                    .allowsHitTesting(false)
            )
            .shadow(color: .black.opacity(0.09), radius: 10, x: 0, y: 3)
    }
}

extension View {
    /// Стеклянная поверхность (Liquid Glass) со скруглёнными углами
    func liquidGlass(cornerRadius: CGFloat, tint: Double = 0.30) -> some View {
        modifier(LiquidGlass(radius: cornerRadius, tint: tint))
    }
}

// MARK: - Лёгкий отклик кнопок: наведение и нажатие

/// Для кнопок-иконок и мелких кнопок без рамки: при наведении появляется мягкая подсветка,
/// при нажатии — чуть ярче и кнопка слегка сжимается.
struct SoftButtonStyle: ButtonStyle {
    var radius: CGFloat = Metrics.rButtonCompact

    func makeBody(configuration: Configuration) -> some View {
        SoftButtonBody(configuration: configuration, radius: radius)
    }
}

private struct SoftButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let radius: CGFloat
    @Environment(\.theme) var theme
    @Environment(\.isEnabled) var isEnabled
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var hovering = false

    var body: some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(theme.accent.opacity(configuration.isPressed ? 0.28 : (hovering && isEnabled ? 0.14 : 0)))
                    .padding(-3)
            )
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .opacity(isEnabled ? 1 : 0.4)
            .onHover { hovering = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovering)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: configuration.isPressed)
    }
}
