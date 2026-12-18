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

    private func icon(_ f: F) -> String {
        ["line.3.horizontal.decrease.circle", "pencil", "circle.dashed", "number", "exclamationmark.triangle", "photo", "video"][f.rawValue]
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

    @State private var open = false

    var body: some View {
        HStack(spacing: 6) {
            Button { open.toggle() } label: { chipLabel(title(current), active: current != .all, chevron: true) }
                .buttonStyle(.plain)
                .help(settings.t("tipFilterMenu"))
                .popover(isPresented: $open, arrowEdge: .bottom) {
                    // в списке нет выбранного фильтра: он уже показан на чипе;
                    // «Фото» и «Видео» стоят отдельной группой
                    let rest = F.allCases.filter { $0 != current }
                    VStack(alignment: .leading, spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(rest.filter { $0 != .photo && $0 != .video }, id: \.self) { f in
                                FilterMenuRow(icon: icon(f), title: title(f)) { choose(f); open = false }
                            }
                        }
                        // «Фото» и «Видео» всегда в одной строке; выбранный остаётся в ней и подсвечен
                        HStack(spacing: 2) {
                            ForEach([F.photo, F.video], id: \.self) { f in
                                FilterMenuSegment(icon: icon(f), title: title(f), selected: current == f) { choose(f); open = false }
                            }
                        }
                        .padding(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: Metrics.rSmallCard, style: .continuous)
                            .fill(theme.chip.opacity(0.45)))
                        .overlay(RoundedRectangle(cornerRadius: Metrics.rSmallCard, style: .continuous)
                            .stroke(theme.border.opacity(0.35), lineWidth: 1))
                    }
                    .padding(8)
                    .frame(minWidth: 220)
                    .background(theme.card.opacity(0.86))
                }

            Divider().frame(height: 20)

            ForEach(1...6, id: \.self) { n in
                LabelDot(color: Labels.colors[n - 1], selected: state.labelFilter == n,
                         tip: settings.t("tipFilterLabel", settings.t("labelColor\(n)"))) {
                    state.labelFilter = state.labelFilter == n ? 0 : n
                }
            }
        }
        .fixedSize()
    }
}

/// Половина строки «Фото | Видео»: значок и название, выбранный пункт подсвечен
struct FilterMenuSegment: View {
    let icon: String
    let title: String
    let selected: Bool
    let action: () -> Void
    @Environment(\.theme) var theme
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 12, weight: .medium))
                Text(title).font(.system(size: 13, weight: .medium))
            }
            .foregroundColor(theme.text)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: Metrics.rButton, style: .continuous)
                .fill(selected ? theme.accent.opacity(0.28) : (hover ? theme.accent.opacity(0.14) : Color.clear)))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .onHover { hover = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hover)
    }
}

/// Пункт меню фильтров: значок в мягкой плитке слева, подсветка при наведении
struct FilterMenuRow: View {
    let icon: String
    let title: String
    let action: () -> Void
    @Environment(\.theme) var theme
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(theme.text)
                    .frame(width: 24, height: 24)
                    .background(RoundedRectangle(cornerRadius: Metrics.rButtonCompact, style: .continuous)
                        .fill(hover ? theme.accent.opacity(0.28) : theme.chip))
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(theme.text)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6).padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Metrics.rButton, style: .continuous)
                .fill(hover ? theme.accent.opacity(0.14) : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .onHover { hover = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hover)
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

    /// Слова (в единственном числе), которые встречаются больше limit раз в разных фразах
    static func repeatedStems(_ keywords: [String], limit: Int) -> Set<String> {
        var count: [String: Int] = [:]
        for kw in keywords {
            let words = Set(tokens(kw).filter { $0.word }.map { $0.text.lowercased() }
                .filter { !skip.contains($0) }.map(stem))
            for w in words { count[w, default: 0] += 1 }
        }
        return Set(count.filter { $0.value > limit }.map(\.key))
    }

    /// Фраза разбивается на слова и разделители (разделители нужны, чтобы собрать фразу обратно без потерь)
    static func tokens(_ s: String) -> [(text: String, word: Bool)] {
        var out: [(text: String, word: Bool)] = []
        var cur = ""
        var curWord = false
        for ch in s {
            let isWord = ch.isLetter || ch.isNumber
            if cur.isEmpty || isWord == curWord { cur.append(ch); curWord = isWord }
            else { out.append((cur, curWord)); cur = String(ch); curWord = isWord }
        }
        if !cur.isEmpty { out.append((cur, curWord)) }
        return out
    }

    /// Это слово из повторяющихся?
    static func isRepeated(_ word: String, in stems: Set<String>) -> Bool {
        let w = word.lowercased()
        return !skip.contains(w) && stems.contains(stem(w))
    }

    /// Есть ли в фразе хотя бы одно повторяющееся слово
    static func hasRepeated(_ phrase: String, in stems: Set<String>) -> Bool {
        !stems.isEmpty && tokens(phrase).contains { $0.word && isRepeated($0.text, in: stems) }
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
