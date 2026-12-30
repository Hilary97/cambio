import CambioCore
import SwiftUI

/// The answer, drawn once: the change as the loudest number and the notes and coins that make it,
/// or what is still missing. It takes whatever height the rest of the screen leaves.
@MainActor
struct ResultBlockView: View {
    let store: CambioStore
    let layout: ScreenLayout

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric private var textScale: CGFloat = 1

    var body: some View {
        let status = store.currentStatus
        let panel = CambioCopy.resultPanel(status: status, hasTotal: store.totalCents != nil)
        Group {
            if typeSize.isAccessibilitySize {
                content(panel, status: status, heroSize: layout.heroSizes.last ?? 38)
            } else {
                // The ideal height is the minimum, so the screen is measured against it and the
                // block then picks the largest number that fits what it was actually given.
                ViewThatFits(in: .vertical) {
                    ForEach(layout.heroSizes, id: \.self) { size in
                        content(panel, status: status, heroSize: size)
                    }
                }
                .frame(
                    minHeight: layout.resultMinHeight * textScale,
                    idealHeight: layout.resultMinHeight * textScale,
                    maxHeight: .infinity
                )
            }
        }
        .foregroundStyle(foreground(status))
        .background(background(status))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.blockRadius))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: status.change != nil)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CambioCopy.result)
        .onChange(of: announcement(panel)) { _, spoken in
            guard !spoken.isEmpty else { return }
            AccessibilityNotification.Announcement(spoken).post()
        }
    }

    /// What VoiceOver says when the answer changes: only an answer with an amount is worth it.
    private func announcement(_ panel: PanelPresentation) -> String {
        panel.amount.isEmpty ? "" : "\(panel.headline) \(panel.amount)"
    }

    /// Side by side, or stacked at the accessibility sizes, where the word alone fills the line.
    private var headlineLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 10))
    }

    private func content(_ panel: PanelPresentation, status: PaymentStatus, heroSize: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: layout.isCompact ? 4 : 8) {
            headlineLayout {
                Text(panel.headline)
                    .font(.headline)
                    .lineLimit(2)
                    // The word says what the number is, so the number is the one that shrinks.
                    .fixedSize(horizontal: !panel.amount.isEmpty, vertical: false)
                if !typeSize.isAccessibilitySize {
                    Spacer(minLength: 0)
                }
                if !panel.amount.isEmpty {
                    Text(panel.amount)
                        .font(.system(size: heroSize, weight: .bold))
                        .tracking(-1)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.3)
                }
            }
            .frame(maxHeight: .infinity)
            .accessibilityElement(children: .combine)

            if let change = status.change {
                pieces(change, exactNote: panel.body)
            } else {
                Text(panel.body)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, layout.isCompact ? 6 : 12)
        .padding(.bottom, layout.isCompact ? 10 : 14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func pieces(_ change: ChangeResult, exactNote: String) -> some View {
        FlowLayout(spacing: 7) {
            ForEach(change.rows, id: \.cents) { row in
                piece(row)
            }
            if change.rows.isEmpty {
                Text(CambioCopy.nothingToHandOver)
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: layout.noteHeight)
            }
            if !exactNote.isEmpty {
                Text(exactNote)
                    .font(.footnote.weight(.medium))
                    .frame(minHeight: layout.noteHeight)
                    .accessibilityLabel(CambioCopy.roundingKeptNote(cents: -change.roundingCents))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CambioCopy.piecesToHandOver)
    }

    /// A note is a rounded rectangle and a coin a circle, so the two read apart without colour.
    private func piece(_ row: ChangeRow) -> some View {
        let isCoin = mxnDenominations.first { $0.cents == row.cents }?.kind == .moneda
        let value = Text(Money.compactFormatCents(row.cents))
            .font(.callout.weight(.bold))
            .monospacedDigit()
            .foregroundStyle(Theme.pieceText)
        return HStack(spacing: 3) {
            if isCoin {
                value
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 2)
                    .frame(width: layout.coinSize * textScale, height: layout.coinSize * textScale)
                    .background(Theme.piece)
                    .clipShape(Circle())
            } else {
                value
                    .padding(.horizontal, 7)
                    .frame(minWidth: layout.noteWidth, minHeight: layout.noteHeight)
                    // Without this the count beside it squeezes a wide note into "$1,…".
                    .fixedSize()
                    .background(Theme.piece)
                    .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            if row.count > 1 {
                Text("×\(row.count)")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CambioCopy.pieceLabel(row))
    }

    private func background(_ status: PaymentStatus) -> Color {
        switch status {
        case .ready: Theme.success
        case .short: Theme.dangerSurface
        case .waiting, .invalid: Theme.soft
        }
    }

    private func foreground(_ status: PaymentStatus) -> Color {
        switch status {
        case .ready: Theme.successButtonText
        case .short, .invalid: Theme.danger
        case .waiting: Theme.secondaryText
        }
    }
}

/// Left to right, wrapping onto as many lines as the pieces need.
struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = arrange(width: bounds.width, subviews: subviews).frames
        for (subview, frame) in zip(subviews, frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (frames: [CGRect], size: CGSize) {
        var rows: [[CGSize]] = [[]]
        var rowWidth: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if !rows[rows.count - 1].isEmpty, rowWidth + spacing + size.width > width {
                rows.append([])
                rowWidth = 0
            }
            rowWidth += (rows[rows.count - 1].isEmpty ? 0 : spacing) + size.width
            rows[rows.count - 1].append(size)
        }

        var frames: [CGRect] = []
        var y: CGFloat = 0
        var widest: CGFloat = 0
        for row in rows where !row.isEmpty {
            let height = row.map(\.height).max() ?? 0
            var x: CGFloat = 0
            for size in row {
                frames.append(CGRect(origin: CGPoint(x: x, y: y + (height - size.height) / 2), size: size))
                x += size.width + spacing
            }
            widest = max(widest, x - spacing)
            y += height + spacing
        }
        return (frames, CGSize(width: widest, height: max(0, y - spacing)))
    }
}
