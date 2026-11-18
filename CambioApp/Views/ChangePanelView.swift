import CambioCore
import SwiftUI

/// The result panel: the change as the loudest number, the full breakdown, and the split
/// tally when the bill is divided.
@MainActor
struct ChangePanelView: View {
    let store: CambioStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if store.isSplit {
                splitPanel
            } else {
                singlePanel
            }

            Button {
                store.resetOperation()
            } label: {
                Text(CambioCopy.newOperation)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.primaryButtonText)
                    .frame(maxWidth: .infinity, minHeight: Metrics.touchTarget + 4)
                    .background(Theme.primaryButton)
                    .clipShape(RoundedRectangle(cornerRadius: Metrics.innerRadius))
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Metrics.cardRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Metrics.cardRadius).strokeBorder(Theme.cardBorder)
        }
    }

    // MARK: - Single payment

    private var singlePanel: some View {
        let presentation = CambioCopy.panel(status: store.paymentStatus)
        return VStack(alignment: .leading, spacing: 6) {
            Text(presentation.headline.uppercased())
                .sectionTitle()
            Text(presentation.amount)
                .font(.system(size: Metrics.heroSize, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(heroColor)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            if !presentation.body.isEmpty {
                Text(presentation.body)
                    .font(.footnote)
                    .foregroundStyle(Theme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let change = store.paymentStatus.change, !change.rows.isEmpty {
                breakdown(change)
                footerTotal(change)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var heroColor: Color {
        switch store.paymentStatus {
        case .invalid: return Theme.danger
        case .short: return Theme.brand
        case .ready: return Theme.success
        case .waiting: return Theme.mutedText
        }
    }

    @ViewBuilder
    private func breakdown(_ change: ChangeResult) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(CambioCopy.breakdown)
                .sectionTitle()
                .padding(.top, 4)
            ForEach(change.rows.indices, id: \.self) { index in
                let row = change.rows[index]
                HStack(spacing: 8) {
                    Text(Money.formatCents(row.cents))
                        .monospacedDigit()
                        .foregroundStyle(Theme.text)
                    Spacer(minLength: 8)
                    Text("× \(row.count)")
                        .monospacedDigit()
                        .foregroundStyle(Theme.mutedText)
                }
                .font(.subheadline)
            }
            if change.roundingCents != 0 {
                Text(CambioCopy.roundingNote(exactCents: change.exactChangeCents))
                    .font(.footnote)
                    .foregroundStyle(Theme.warning)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Billetes y monedas a entregar")
    }

    private func footerTotal(_ change: ChangeResult) -> some View {
        HStack {
            Text(CambioCopy.totalFooter)
                .sectionTitle()
            Spacer(minLength: 8)
            Text(Money.formatCents(change.changeCents))
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(Theme.text)
        }
        .padding(.top, 2)
    }

    // MARK: - Split bill

    private var splitPanel: some View {
        let summary = store.splitSummary
        return VStack(alignment: .leading, spacing: 6) {
            Text(CambioCopy.handedChange)
                .sectionTitle()
            Text(Money.formatCents(summary.changeCents))
                .font(.system(size: Metrics.heroSize, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(Theme.success)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(
                summary.count == 0
                    ? CambioCopy.splitPrompt
                    : CambioCopy.pendingCopy(count: summary.count, settled: summary.settledCount)
            )
            .font(.footnote)
            .foregroundStyle(Theme.mutedText)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
