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
            .buttonStyle(PressableStyle())

            if store.lastReset != nil {
                undoBanner
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Metrics.cardRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Metrics.cardRadius).strokeBorder(Theme.cardBorder)
        }
    }

    /// `Nueva operación` clears at once —a cashier must not wait for a confirmation— and the way
    /// back stays visible for five seconds and then forgets itself. Any edit closes it sooner,
    /// because undoing after starting the next sale would throw the new numbers away.
    private var undoBanner: some View {
        Button {
            store.undoReset()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.uturn.backward")
                Text(CambioCopy.operationCleared)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Theme.mutedText)
                Spacer(minLength: 8)
                Text(CambioCopy.undo)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.brand)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: Metrics.touchTarget)
            .background(Theme.disabledSurface)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.innerRadius))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(CambioCopy.operationCleared). \(CambioCopy.undo)")
        .task {
            try? await Task.sleep(for: .seconds(5))
            store.dismissResetUndo()
        }
    }

    // MARK: - Single payment

    private var singlePanel: some View {
        let presentation = CambioCopy.panel(status: store.paymentStatus)
        return VStack(alignment: .leading, spacing: 6) {
            Text(presentation.headline.uppercased())
                .sectionTitle()
            if !presentation.body.isEmpty {
                Text(presentation.body)
                    .font(.footnote)
                    .foregroundStyle(Theme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let change = store.paymentStatus.change, showsBreakdown(change) {
                breakdown(change)
                footerTotal(change)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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

    /// A change rounded down to zero has no rows left, but it still moved money: the disclosure
    /// must outlive the ladder, or the panel would call it an exact payment.
    private func showsBreakdown(_ change: ChangeResult) -> Bool {
        !change.rows.isEmpty || change.roundingCents != 0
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
