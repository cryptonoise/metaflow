import SwiftUI

/// Большая анимация шрифтом Брайля с плавно меняющимися цветами. Показывается при долгих действиях.
struct BusyOverlay: View {
    let label: String
    let detail: String?
    @Environment(\.theme) var theme

    private let frames = ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"]

    var body: some View {
        ZStack {
            Color.black.opacity(0.5)
                .contentShape(Rectangle())   // блокирует клики под окном

            VStack(spacing: 22) {
                TimelineView(.animation(minimumInterval: 0.07)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    let step = Int(t / 0.08)
                    HStack(spacing: 2) {
                        ForEach(0..<5, id: \.self) { i in
                            Text(frames[(step + i * 2) % frames.count])
                                .font(.system(size: 112, weight: .regular, design: .monospaced))
                        }
                    }
                    // Градиент, цвета которого непрерывно «текут» по кругу оттенков
                    .foregroundStyle(LinearGradient(colors: gradient(t),
                                                    startPoint: .leading, endPoint: .trailing))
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

    private func gradient(_ t: Double) -> [Color] {
        (0..<6).map { i in
            Color(hue: (t * 0.18 + Double(i) * 0.14).truncatingRemainder(dividingBy: 1),
                  saturation: 0.7, brightness: 1)
        }
    }
}
