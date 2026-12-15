import SwiftUI

/// Анимация ожидания при долгих действиях: шарики «бегут» внутри скобок  [   •   •   • ]
/// и на каждом шаге смещаются на один символ вправо. Цвет берётся из темы оформления.
struct BusyOverlay: View {
    let label: String
    let detail: String?
    @Environment(\.theme) var theme

    /// Сколько символов внутри скобок и через сколько символов стоят шарики
    private let cells = 12
    private let gap = 4

    var body: some View {
        ZStack {
            Color.black.opacity(0.5)
                .contentShape(Rectangle())   // блокирует клики под окном

            VStack(spacing: 22) {
                TimelineView(.animation(minimumInterval: 0.05)) { context in
                    let step = Int(context.date.timeIntervalSinceReferenceDate / 0.14)
                    (Text("[").foregroundColor(theme.secondary)
                     + Text(inner(step)).foregroundColor(theme.accent)
                     + Text("]").foregroundColor(theme.secondary))
                        .font(.system(size: 56, weight: .regular, design: .monospaced))
                }

                Text(label)
                    .font(.system(size: 20, weight: .semibold))
                if let detail {
                    Text(detail)
                        .font(.system(size: 15))
                        .foregroundColor(theme.secondary)
                }
            }
            .padding(.horizontal, 48)
            .padding(.vertical, 34)
            .background(theme.window.opacity(0.96))
            .foregroundColor(theme.text)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(theme.border, lineWidth: 1))
            .shadow(color: .black.opacity(0.5), radius: 26, x: 0, y: 10)
        }
        .transition(.opacity)
    }

    /// Шарики по кругу: каждый шаг сдвигает их на одну позицию вправо
    private func inner(_ step: Int) -> String {
        var chars = Array(repeating: " ", count: cells)
        let shift = step % cells
        var pos = shift
        while pos < cells + shift {
            chars[pos % cells] = "•"
            pos += gap
        }
        return chars.joined()
    }
}
