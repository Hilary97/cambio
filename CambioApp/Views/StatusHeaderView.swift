import CambioCore
import SwiftUI

/// The thin status line above the amounts: the change at hand, or the split tally with the
/// change handed out so far. Kept small so the amounts stay the loudest thing on screen.
@MainActor
struct StatusHeaderView: View {
    let store: CambioStore

    var body: some View {
        let line = CambioCopy.statusLine(
            isSplit: store.isSplit,
            status: store.paymentStatus,
            summary: store.splitSummary
        )
        HStack(alignment: .top, spacing: 8) {            VStack(alignment: .leading, spacing: 1) {
                Text(CambioCopy.changeTitle)
                    .font(.footnote.weight(.bold))
                    .tracking(0.6)
                    .foregroundStyle(Theme.secondaryText)
                Text(CambioCopy.changeSubtitle)
                    .font(.caption2)
                    .foregroundStyle(Theme.mutedText)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 1) {
                Text(line.label.uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(0.8)
                    .foregroundStyle(labelColor(for: store.paymentStatus))
                Text(line.value)
                    .font(.headline.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(Theme.text)
            }
        }
        .accessibilityElement(children: .combine)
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
