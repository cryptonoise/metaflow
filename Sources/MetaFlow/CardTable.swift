import SwiftUI
import AppKit

/// Быстрые фильтры над списком
struct FilterChips: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @Environment(\.theme) var theme

    private enum F: Int, CaseIterable { case all, modified, empty, noKeywords, over, photo, video }

    private var current: F {
        switch state.searchScope {
        case .empty: return .empty
        case .photo: return .photo
        case .video: return .video
        default: return [F.all, .modified, .noKeywords, .over][state.quickFilter]
        }
    }

    private func title(_ f: F) -> String {
        settings.t(["filterAll", "filterModified", "filterEmpty", "filterNoKeywordsFull", "filterOver", "filterPhoto", "filterVideo"][f.rawValue])
    }

    private func choose(_ f: F) {
        state.searchScope = [.empty: .empty, .photo: .photo, .video: .video][f] ?? .all
        state.quickFilter = [F.modified: 1, .noKeywords: 2, .over: 3][f] ?? 0
    }

    private func chipLabel(_ text: String, active: Bool, chevron: Bool = false) -> some View {
        HStack(spacing: 4) {
            Text(text)
            if chevron { Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold)) }
        }
        .font(.system(size: 12, weight: .semibold))
        .padding(.horizontal, 10).padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 6).fill(active ? theme.accent.opacity(0.25) : theme.chip))
    }

    private func quick(_ f: F, short: String) -> some View {
        Button { choose(current == f ? .all : f) } label: { chipLabel(short, active: current == f) }
            .buttonStyle(.plain)
            .help(settings.t("tipFilterQuick"))
    }

    var body: some View {
        HStack(spacing: 6) {
            let inMenu: [F] = [.all, .empty, .photo, .video]
            Menu {
                ForEach(F.allCases, id: \.self) { f in
                    Button { choose(f) } label: {
                        if current == f { Label(title(f), systemImage: "checkmark") } else { Text(title(f)) }
                    }
                }
            } label: {
                chipLabel(inMenu.contains(current) ? title(current) : title(.all), active: inMenu.contains(current), chevron: true)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help(settings.t("tipFilterMenu"))

            quick(.modified, short: settings.t("filterModified"))
            quick(.noKeywords, short: settings.t("filterNoKeywords"))
            quick(.over, short: settings.t("filterOver"))

            Divider().frame(height: 20)

            ForEach(1...6, id: \.self) { n in
                Button { state.labelFilter = state.labelFilter == n ? 0 : n } label: {
                    Circle().fill(Labels.colors[n - 1]).frame(width: 14, height: 14)
                        .overlay(Circle().stroke(theme.text, lineWidth: state.labelFilter == n ? 2 : 0))
                }
                .buttonStyle(.plain)
                .help(settings.t("tipFilterLabel", settings.t("labelColor\(n)")))
            }
        }
        .fixedSize()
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
