import SwiftUI
import AppKit

/// Быстрые фильтры над списком
struct FilterChips: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(["filterAll", "filterModified", "filterNoKeywords", "filterOver"].enumerated()), id: \.offset) { i, key in
                Button { state.quickFilter = i } label: {
                    Text(settings.t(key))
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Capsule().fill(state.quickFilter == i ? theme.accent.opacity(0.25) : theme.chip))
                }
                .buttonStyle(.plain)
                .help(settings.t("tipFilter"))
            }
            ForEach(1...6, id: \.self) { i in
                Button { state.labelFilter = state.labelFilter == i ? 0 : i } label: {
                    Circle().fill(Labels.colors[i - 1]).frame(width: 14, height: 14)
                        .overlay(Circle().stroke(theme.text, lineWidth: state.labelFilter == i ? 2 : 0))
                }
                .buttonStyle(.plain)
                .help(settings.t("labelColor\(i)"))
            }
            Spacer()
        }
        .padding(.horizontal, Metrics.listPadding)
        .padding(.bottom, 8)
    }
}

// MARK: - Дубли в ключевых словах

enum Duplicates {
    private static let skip: Set<String> = ["a", "an", "the", "of", "in", "on", "at", "and", "with", "for", "to"]
    private static let irregular = ["leaves": "leaf", "people": "person", "children": "child", "men": "man",
                                    "women": "woman", "mice": "mouse", "geese": "goose", "feet": "foot", "teeth": "tooth"]

    /// Единственное число английского слова (упрощённо)
    static func stem(_ w: String) -> String {
        if let s = irregular[w] { return s }
        if w.count > 4 && w.hasSuffix("ies") { return w.dropLast(3) + "y" }
        if ["ches", "shes", "xes", "sses", "zes"].contains(where: w.hasSuffix) { return String(w.dropLast(2)) }
        if w.count > 3 && w.hasSuffix("s") && !["ss", "us", "is"].contains(where: w.hasSuffix) { return String(w.dropLast()) }
        return w
    }

    /// Фразы, в которых есть слово, повторяющееся больше limit раз
    static func flagged(_ keywords: [String], limit: Int) -> Set<String> {
        let stems = keywords.map { kw in
            Set(kw.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber })
                .map(String.init).filter { !skip.contains($0) }.map(stem))
        }
        var count: [String: Int] = [:]
        for set in stems { for s in set { count[s, default: 0] += 1 } }
        return Set(zip(keywords, stems).filter { $0.1.contains { count[$0, default: 0] > limit } }.map(\.0))
    }
}
