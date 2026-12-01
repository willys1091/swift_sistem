import SwiftUI

struct Wrap: Layout {
    var spacing: CGFloat = 0
    var runSpacing: CGFloat = 0
    var alignment: HorizontalAlignment = .leading

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var width: CGFloat = 0
        var height: CGFloat = 0
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = measure(subview, maxWidth)
            let needed = rowWidth == 0 ? size.width : rowWidth + spacing + size.width
            if needed > maxWidth && rowWidth > 0 {
                width = max(width, rowWidth)
                height += rowHeight + runSpacing
                rowWidth = size.width
                rowHeight = size.height
            } else {
                rowWidth = needed
                rowHeight = max(rowHeight, size.height)
            }
        }
        width = max(width, rowWidth)
        height += rowHeight
        return CGSize(width: proposal.width == nil ? width : min(width, maxWidth), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var rows: [[(Subviews.Element, CGSize)]] = [[]]
        var rowWidth: CGFloat = 0
        for subview in subviews {
            let size = measure(subview, bounds.width)
            let needed = rowWidth == 0 ? size.width : rowWidth + spacing + size.width
            if needed > bounds.width && rowWidth > 0 {
                rows.append([(subview, size)])
                rowWidth = size.width
            } else {
                rows[rows.count - 1].append((subview, size))
                rowWidth = needed
            }
        }
        var y = bounds.minY
        for row in rows where !row.isEmpty {
            let rowHeight = row.map { $0.1.height }.max() ?? 0
            let totalWidth = row.map { $0.1.width }.reduce(0, +) + spacing * CGFloat(row.count - 1)
            var x: CGFloat
            switch alignment {
            case .center: x = bounds.minX + (bounds.width - totalWidth) / 2
            case .trailing: x = bounds.maxX - totalWidth
            default: x = bounds.minX
            }
            for (subview, size) in row {
                subview.place(at: CGPoint(x: x, y: y + (rowHeight - size.height) / 2), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += rowHeight + runSpacing
        }
    }

    private func measure(_ subview: LayoutSubview, _ maxWidth: CGFloat) -> CGSize {
        let size = subview.sizeThatFits(.unspecified)
        if maxWidth.isFinite && size.width > maxWidth {
            return subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
        }
        return size
    }
}

struct ShrinkWrapHeight: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let ideal = child.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        let height = min(ideal.height, proposal.height ?? ideal.height)
        return CGSize(width: proposal.width ?? ideal.width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}
