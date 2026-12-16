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
                    LinearGradient(colors: [Color.white.opacity(theme.isDark ? 0.40 : 0.90),
                                            Color.white.opacity(0.06),
                                            Color.white.opacity(theme.isDark ? 0.16 : 0.50)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1)
                    .allowsHitTesting(false)
            )
            .shadow(color: .black.opacity(0.18), radius: 14, x: 0, y: 5)
    }
}

extension View {
    /// Стеклянная поверхность (Liquid Glass) со скруглёнными углами
    func liquidGlass(cornerRadius: CGFloat, tint: Double = 0.30) -> some View {
        modifier(LiquidGlass(radius: cornerRadius, tint: tint))
    }
}
