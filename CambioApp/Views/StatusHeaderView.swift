import CambioCore
import SwiftUI

/// The thin status line above the amounts: the change at hand, or on a split bill the change of
/// the person the keypad points at, with the tally under it. The amount is the loudest thing on
/// screen and it never scrolls away, so the cashier reads the answer without leaving the keypad.
@MainActor
struct StatusHeaderView: View {
    let store: CambioStore

    var body: some View {
        let summary = store.splitSummary
        let person = store.personUnderEdit
        let personStatus = store.personStatus(person)
        let line = CambioCopy.statusLine(
            isSplit: store.isSplit,
            status: store.paymentStatus,
            summary: summary,
            personIndex: person,
            personStatus: personStatus
        )
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(CambioCopy.changeTitle)
                    .font(.footnote.weight(.bold))
                    .tracking(0.6)
                    .foregroundStyle(Theme.secondaryText)
                Text(CambioCopy.statusSubtitle(isSplit: store.isSplit, summary: summary))
                    .font(.caption2)
                    .foregroundStyle(Theme.mutedText)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 0) {
                Text(line.label.uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(0.8)
                    .foregroundStyle(color(personStatus: personStatus, summary: summary))
                Text(line.value)
                    .font(.system(size: Metrics.heroSize, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(color(personStatus: personStatus, summary: summary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The amount keeps the colour that tells its state apart: emerald for cash to hand over,
    /// red for what is missing, red for an unreadable amount.
    private func color(personStatus: PersonStatus, summary: SplitSummary) -> Color {
        guard store.isSplit else { return singleColor }
        // Everyone charged: the loud number is the change handed out, which is green like any
        // change the cashier has to give.
        if summary.count > 0, summary.settledCount == summary.count { return Theme.success }
        switch personStatus {
        case .empty: return Theme.mutedText
        case .invalid: return Theme.danger
        case .short: return Theme.brand
        case .ready: return Theme.success
        }
    }

    private var singleColor: Color {
        switch store.paymentStatus {
        case .ready: return Theme.success
        case .invalid: return Theme.danger
        case .short: return Theme.brand
        case .waiting: return Theme.mutedText
        }
    }
}
