import CambioCore
import SwiftUI

/// One row per person: their share, their own cash, their own change, and the `Cobrar` /
/// `Deshacer` pair that locks and reopens the row.
@MainActor
struct SplitBillView: View {
    let store: CambioStore

    /// Counts charges so the card can answer each one with a success tap.
    @State private var chargeTick = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            peopleStepper
            Text(CambioCopy.peopleHint)
                .font(.caption)
                .foregroundStyle(Theme.mutedText)
                .fixedSize(horizontal: false, vertical: true)

            if store.shares.isEmpty {
                Text(CambioCopy.splitEmpty)
                    .font(.footnote)
                    .foregroundStyle(Theme.mutedText)
            } else {
                VStack(spacing: 8) {
                    ForEach(store.shares.indices, id: \.self) { index in
                        personRow(index)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Metrics.cardRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Metrics.cardRadius).strokeBorder(Theme.cardBorder)
        }
        .sensoryFeedback(.success, trigger: chargeTick)
    }

    private var peopleStepper: some View {
        HStack(spacing: 10) {
            Text(CambioCopy.people)
                .sectionTitle()
            Spacer(minLength: 8)
            StepperButton(symbol: "minus", label: "Menos personas") {
                store.decrementPeople()
            }
            .disabled(store.peopleCount <= Split.minPeople)

            Text("\(store.peopleCount)")
                .font(.title2.weight(.heavy))
                .monospacedDigit()
                .foregroundStyle(Theme.text)
                .frame(width: 52)
                .accessibilityLabel("Personas")

            StepperButton(symbol: "plus", label: "Más personas") {
                store.incrementPeople()
            }
            .disabled(store.peopleCount >= Split.maxPeople)
        }
    }

    @ViewBuilder
    private func personRow(_ index: Int) -> some View {
        if store.settledPeople.contains(index) {
            settledPersonRow(index)
        } else {
            pendingPersonRow(index)
        }
    }

    /// A charged person collapses to one compact row so the result panel stays on screen
    /// even with many people. A pending row keeps its own rendering untouched. A row whose
    /// share no longer exists draws nothing: it is on its way out.
    @ViewBuilder
    private func settledPersonRow(_ index: Int) -> some View {
        if let share = store.share(at: index) {
            let status = store.personStatus(index)
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(CambioCopy.personLabel(index: index, shareCents: share))
                            .font(.subheadline.weight(.semibold))
                            .strikethrough()
                            .foregroundStyle(Theme.success)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(Money.groupedInput(personCashText(index)))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Theme.success)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    Text(CambioCopy.personFeedback(status: status, settled: true))
                        .font(.footnote)
                        .foregroundStyle(feedbackColor(status, isSettled: true))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if let change = status.change, !change.rows.isEmpty {
                        Text(CambioCopy.inlineBreakdown(change))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(Theme.mutedText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
                Spacer(minLength: 8)
                undoButton(index)
            }
            .padding(10)
            .background(Theme.successSurface)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.innerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.innerRadius).strokeBorder(Theme.successBorder)
            }
        }
    }

    private func undoButton(_ index: Int) -> some View {
        Button {
            store.undo(person: index)
        } label: {
            Text(CambioCopy.undo)
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.successButtonText)
                .padding(.horizontal, 12)
                .frame(minHeight: Metrics.touchTarget)
                .background(Theme.success)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.chipRadius))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Deshacer cobro de persona \(index + 1)")
    }

    @ViewBuilder
    private func pendingPersonRow(_ index: Int) -> some View {
        if let share = store.share(at: index) {
            let status = store.personStatus(index)
            let isSettled = store.settledPeople.contains(index)
            let isLocked = store.isLocked(index)

            VStack(alignment: .leading, spacing: 8) {
                Text(CambioCopy.personLabel(index: index, shareCents: share))
                    .font(.subheadline.weight(.semibold))
                    .strikethrough(isLocked)
                    .foregroundStyle(isLocked ? Theme.success : Theme.text)

                Button {
                    store.select(.person(index))
                } label: {
                    HStack(spacing: 8) {
                        Text(Money.groupedInput(personCashText(index)))
                            .font(.title3.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(store.personTexts[index] == nil ? Theme.disabledText : Theme.text)
                        Spacer(minLength: 8)
                        Text(isSettled ? CambioCopy.charged : CambioCopy.edit)
                            .font(.caption2.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(isSettled ? Theme.success : Theme.mutedText)
                    }
                    .frame(minHeight: Metrics.touchTarget)
                    .padding(.horizontal, 10)
                    .background(Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: Metrics.chipRadius))
                    .overlay {
                        RoundedRectangle(cornerRadius: Metrics.chipRadius)
                            .strokeBorder(
                                store.target == .person(index) ? Theme.activeBorder : Theme.cardBorder,
                                lineWidth: store.target == .person(index) ? 2 : 1
                            )
                    }
                }
                .buttonStyle(PressableStyle())
                .disabled(isLocked)
                .accessibilityLabel("Editar recibido de persona \(index + 1)")

                Text(CambioCopy.personFeedback(status: status, settled: isSettled))
                    .font(.footnote)
                    .foregroundStyle(feedbackColor(status, isSettled: isSettled))

                if let change = status.change, !change.rows.isEmpty {
                    Text(CambioCopy.inlineBreakdown(change))
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(Theme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button {
                    if isSettled {
                        store.undo(person: index)
                    } else {
                        chargeTick += 1
                        store.charge(person: index)
                    }
                } label: {
                    Text(isSettled ? CambioCopy.undo : CambioCopy.charge)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isSettled ? Theme.primaryButtonText : Theme.primaryButtonText)
                        .frame(maxWidth: .infinity, minHeight: Metrics.touchTarget)
                        .background(chargeBackground(isSettled: isSettled, status: status))
                        .clipShape(RoundedRectangle(cornerRadius: Metrics.chipRadius))
                }
                .buttonStyle(PressableStyle())
                .disabled(!isSettled && status.change == nil)
            }
            .padding(12)
            .background(isLocked ? Theme.successSurface : Theme.canvas)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.innerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.innerRadius)
                    .strokeBorder(isLocked ? Theme.successBorder : Theme.cardBorder)
            }
        }
    }

    private func personCashText(_ index: Int) -> String {
        guard let text = store.personTexts[index], !text.isEmpty else { return "—" }
        return text
    }

    private func chargeBackground(isSettled: Bool, status: PersonStatus) -> Color {
        if isSettled { return Theme.mutedText }
        guard status.change != nil else { return Theme.disabledSurface }
        return Theme.success
    }

    private func feedbackColor(_ status: PersonStatus, isSettled: Bool) -> Color {
        switch status {
        case .empty: return Theme.mutedText
        case .invalid: return Theme.danger
        case .short: return Theme.brand
        case .ready: return Theme.success
        }
    }
}

@MainActor
struct StepperButton: View {
    let symbol: String
    let label: String
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.headline.weight(.bold))
                .foregroundStyle(isEnabled ? Theme.text : Theme.disabledText)
                .frame(width: Metrics.touchTarget, height: Metrics.touchTarget)
                .background(Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.chipRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: Metrics.chipRadius)
                        .strokeBorder(Theme.cardBorder)
                }
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }
}
