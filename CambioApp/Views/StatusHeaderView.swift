import CambioCore
import SwiftUI

/// The thin status line above the amounts: the change at hand, or the split tally with the
/// change handed out so far. The amount is the loudest thing on screen and it never scrolls
/// away, so the cashier reads the answer without leaving the keypad.
@MainActor
struct StatusHeaderView: View {
    let store: CambioStore

    var body: some View {
        let line = CambioCopy.statusLine(
            isSplit: store.isSplit,
            status: store.paymentStatus,
            summary: store.splitSummary
        )
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(CambioCopy.changeTitle)
                    .font(.footnote.weight(.bold))
                    .tracking(0.6)
                    .foregroundStyle(Theme.secondaryText)
                Text(CambioCopy.changeSubtitle)
                    .font(.caption2)
                    .foregroundStyle(Theme.mutedText)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 0) {
                Text(line.label.uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(0.8)
                    .foregroundStyle(labelColor(for: store.paymentStatus))
                Text(line.value)
                    .font(.system(size: Metrics.heroSize, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(valueColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The amount keeps the colour that tells its state apart: emerald for cash to hand over,
    /// red for what is missing, red for an unreadable amount.
    private var valueColor: Color {
        if store.isSplit { return Theme.success }
        switch store.paymentStatus {
        case .ready: return Theme.success
        case .invalid: return Theme.danger
        case .short: return Theme.brand
        case .waiting: return Theme.mutedText
        }
    }

    private func labelColor(for status: PaymentStatus) -> Color {
        switch status {
        case .invalid: return Theme.danger
        case .short: return Theme.brand
        case .ready: return Theme.success
        case .waiting: return Theme.mutedText
        }
    }
}
