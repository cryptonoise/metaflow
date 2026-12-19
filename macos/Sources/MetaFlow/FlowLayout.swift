import SwiftUI

/// Раскладка «в строку с переносом» для блоков ключевых слов.
/// Размеры блоков измеряются один раз и хранятся в кэше: при прокрутке список не пересчитывает
/// сотни блоков при каждом проходе раскладки.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    struct Cache { var sizes: [CGSize] = [] }

    func makeCache(subviews: Subviews) -> Cache {
        Cache(sizes: subviews.map { $0.sizeThatFits(.unspecified) })
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        if cache.sizes.count != subviews.count { cache = makeCache(subviews: subviews) }
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, width: CGFloat = 0
        for size in cache.sizes {
            if x > 0 && x + size.width > maxW {
                y += rowH + spacing
                x = 0
                rowH = 0
            }
            x += size.width + spacing
            rowH = max(rowH, size.height)
            width = max(width, x - spacing)
        }
        return CGSize(width: proposal.width ?? width, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        if cache.sizes.count != subviews.count { cache = makeCache(subviews: subviews) }
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for (i, s) in subviews.enumerated() {
            let size = cache.sizes[i]
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowH + spacing
                rowH = 0
            }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowH = max(rowH, size.height)
        }
    }
}

/// Иконка дискеты для кнопки «Сохранить».
struct FloppyShape: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height
        var p = Path()
        // корпус со срезанным углом
        p.move(to: CGPoint(x: r.minX + 0.06 * w, y: r.minY + 0.06 * h))
        p.addLine(to: CGPoint(x: r.minX + 0.78 * w, y: r.minY + 0.06 * h))
        p.addLine(to: CGPoint(x: r.minX + 0.94 * w, y: r.minY + 0.22 * h))
        p.addLine(to: CGPoint(x: r.minX + 0.94 * w, y: r.minY + 0.94 * h))
        p.addLine(to: CGPoint(x: r.minX + 0.06 * w, y: r.minY + 0.94 * h))
        p.closeSubpath()
        // шторка
        p.addRect(CGRect(x: r.minX + 0.26 * w, y: r.minY + 0.06 * h, width: 0.44 * w, height: 0.28 * h))
        // этикетка
        p.addRect(CGRect(x: r.minX + 0.2 * w, y: r.minY + 0.56 * h, width: 0.6 * w, height: 0.38 * h))
        return p
    }
}
