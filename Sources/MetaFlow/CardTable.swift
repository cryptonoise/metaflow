import SwiftUI
import AppKit

/// Быстрые фильтры над списком
struct FilterChips: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme
    @AppStorage("filterOrder") private var order = "t0,t1,t2,t3,c1,c2,c3,c4,c5,c6"
    @State private var over: String?

    private var ids: [String] {
        let all = "t0,t1,t2,t3,c1,c2,c3,c4,c5,c6".components(separatedBy: ",")
        let saved = order.components(separatedBy: ",").filter { all.contains($0) }
        return saved + all.filter { !saved.contains($0) }
    }

    @ViewBuilder private func chip(_ id: String) -> some View {
        let n = Int(id.dropFirst()) ?? 0
        if id.hasPrefix("t") {
            Button { state.quickFilter = n } label: {
                Text(settings.t(["filterAll", "filterModified", "filterNoKeywords", "filterOver"][n]))
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(state.quickFilter == n ? theme.accent.opacity(0.25) : theme.chip))
            }
            .buttonStyle(.plain)
            .help(settings.t("tipFilter"))
        } else {
            Button { state.labelFilter = state.labelFilter == n ? 0 : n } label: {
                Circle().fill(Labels.colors[n - 1]).frame(width: 14, height: 14)
                    .overlay(Circle().stroke(theme.text, lineWidth: state.labelFilter == n ? 2 : 0))
            }
            .buttonStyle(.plain)
            .help(settings.t("labelColor\(n)"))
        }
    }

    private func move(_ dropped: [String], before target: String) -> Bool {
        guard let id = dropped.first, id != target else { return false }
        var list = ids
        guard let from = list.firstIndex(of: id) else { return false }
        list.remove(at: from)
        list.insert(id, at: list.firstIndex(of: target) ?? list.count)
        order = list.joined(separator: ",")
        return true
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(ids, id: \.self) { id in
                chip(id)
                    .overlay(alignment: .leading) {
                        if over == id { Capsule().fill(theme.accent).frame(width: 3, height: 18).offset(x: -5) }
                    }
                    .draggable(id)
                    .dropDestination(for: String.self) { d, _ in over = nil; return move(d, before: id) }
                        isTargeted: { over = $0 ? id : (over == id ? nil : over) }
            }
        }
        .fixedSize()
        .help(settings.t("tipFilterDrag"))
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
