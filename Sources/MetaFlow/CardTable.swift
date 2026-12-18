import SwiftUI
import AppKit

/// Список карточек на NSTableView: строки переиспользуются, прокрутка системная
struct CardTable: NSViewRepresentable {
    let state: AppState
    let settings: AppSettings
    let theme: Theme
    let items: [MediaItem]
    let scrollTo: UUID?

    final class Cell: NSTableCellView {
        let host = NSHostingView(rootView: AnyView(EmptyView()))
        override init(frame: NSRect) {
            super.init(frame: frame)
            host.translatesAutoresizingMaskIntoConstraints = false
            addSubview(host)
            NSLayoutConstraint.activate([
                host.leadingAnchor.constraint(equalTo: leadingAnchor), host.trailingAnchor.constraint(equalTo: trailingAnchor),
                host.topAnchor.constraint(equalTo: topAnchor), host.bottomAnchor.constraint(equalTo: bottomAnchor)])
        }
        required init?(coder: NSCoder) { fatalError() }
    }

    /// Поля ввода внутри строк получают фокус с первого клика
    final class Table: NSTableView {
        override func validateProposedFirstResponder(_ responder: NSResponder, for event: NSEvent?) -> Bool { true }
    }

    final class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate {
        var parent: CardTable
        var ids: [UUID] = []
        var themeID = ""
        var scrolled: UUID?
        init(_ p: CardTable) { parent = p }

        func numberOfRows(in tableView: NSTableView) -> Int { parent.items.count }

        @MainActor
        func tableView(_ table: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
            let id = NSUserInterfaceItemIdentifier("card")
            let cell = table.makeView(withIdentifier: id, owner: nil) as? Cell ?? Cell(frame: .zero)
            cell.identifier = id
            let item = parent.items[row]
            cell.host.rootView = AnyView(MediaRowView(item: item)
                .id(item.id)
                .padding(.horizontal, Metrics.listPadding)
                .environmentObject(parent.state)
                .environmentObject(parent.settings)
                .environment(\.theme, parent.theme))
            return cell
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let table = Table()
        table.addTableColumn(NSTableColumn(identifier: .init("main")))
        table.headerView = nil
        table.style = .plain
        table.backgroundColor = .clear
        table.selectionHighlightStyle = .none
        table.intercellSpacing = NSSize(width: 0, height: 12)
        table.usesAutomaticRowHeights = true
        table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        table.dataSource = context.coordinator
        table.delegate = context.coordinator
        let probe = NSHostingView(rootView: SmoothScrollEnabler())
        probe.frame = NSRect(x: 0, y: 0, width: 1, height: 1)
        table.addSubview(probe)
        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        let c = context.coordinator
        c.parent = self
        guard let table = scroll.documentView as? NSTableView else { return }
        let ids = items.map(\.id)
        if ids != c.ids || settings.themeID != c.themeID {
            let diff = ids.difference(from: c.ids)
            let animate = settings.themeID == c.themeID && !c.ids.isEmpty && diff.count < 150
            c.ids = ids
            c.themeID = settings.themeID
            if animate {
                table.beginUpdates()
                for change in diff {
                    switch change {
                    case .remove(let at, _, _): table.removeRows(at: IndexSet(integer: at), withAnimation: .effectFade)
                    case .insert(let at, _, _): table.insertRows(at: IndexSet(integer: at), withAnimation: .effectFade)
                    }
                }
                table.endUpdates()
            } else {
                table.reloadData()
            }
            table.sizeLastColumnToFit()
        }
        if let target = scrollTo, target != c.scrolled, let row = ids.firstIndex(of: target) {
            c.scrolled = target
            table.scrollRowToVisible(row)
            // сбрасываем запрос, чтобы повторный клик по той же папке снова прокрутил список
            DispatchQueue.main.async { [state] in state.scrollRequest = nil; c.scrolled = nil }
        }
    }
}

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
