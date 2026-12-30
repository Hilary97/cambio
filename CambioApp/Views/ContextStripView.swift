import CambioCore
import SwiftUI

/// The one strip above the keypad, holding only what applies right now: the operators on the
/// total, the quick amounts on the cash, or the way to undo a charged person.
@MainActor
struct ContextStripView: View {
    let store: CambioStore

    /// Left to right, so the thinnest operation sits under the right thumb's reach: divide, times,
    /// minus, plus. Reading order is the one a calculator has always had.
    private static let operations: [Calculator.Operation] = [.divide, .multiply, .subtract, .add]
    private static let billSteps = [5_000, 10_000, 20_000, 50_000]

    var body: some View {
        Group {
            if store.target == .total {
                operatorStrip
            } else if store.isSplit, store.isLocked(store.personUnderEdit) {
                undoStrip(store.personUnderEdit)
            } else {
                cashStrip
            }
        }
        .frame(minHeight: Metrics.stripHeight)
    }

    private var operatorStrip: some View {
        HStack(spacing: 8) {
            ForEach(Self.operations, id: \.rawValue) { operation in
                ChipButton(title: operation.rawValue, font: .title2.weight(.medium), tint: Theme.operation, fills: true) {
                    store.applyCalculatorOperation(operation)
                }
                .accessibilityLabel(CambioCopy.operatorLabel(operation))
            }
            ChipButton(title: "=", font: .title2.weight(.medium), tint: Theme.operation, fills: true) {
                store.resolveCalculator()
            }
            .disabled(!store.canResolveCalculation)
            .accessibilityLabel(CambioCopy.equalsKey)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CambioCopy.totalCalculator)
    }

    private var cashStrip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ChipButton(title: CambioCopy.exactCash, isProminent: store.currentStatus.change == nil) {
                    store.fillExactCash()
                }
                .disabled(store.cashCents == nil)

                ForEach(store.quickCashChips, id: \.self) { cents in
                    ChipButton(title: Money.compactFormatCents(cents)) {
                        store.applyQuickCash(cents)
                    }
                    .accessibilityLabel(CambioCopy.quickCashLabel(cents))
                }

                // Fixed bills stay off a split bill: each person pays their own share, never the
                // whole bill, and these always write the single received amount.
                if !store.isSplit {
                    ForEach(Self.billSteps, id: \.self) { cents in
                        ChipButton(title: CambioCopy.addBillLabel(cents)) {
                            store.addCash(cents)
                        }
                        .accessibilityLabel(CambioCopy.addBillAccessibility(cents))
                    }
                }
            }
            .padding(.horizontal, Metrics.screenPadding)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Metrics.screenPadding)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CambioCopy.quickAmounts)
    }

    private func undoStrip(_ index: Int) -> some View {
        ChipButton(title: CambioCopy.undoCharge(person: index), fills: true) {
            store.undo(person: index)
        }
    }
}

@MainActor
struct ChipButton: View {
    let title: String
    var font: Font = .callout.weight(.semibold)
    var tint: Color = Theme.text
    var isProminent = false
    /// Stretches to share the strip instead of hugging its title.
    var fills = false
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled
    @State private var pressTick = 0

    var body: some View {
        Button {
            pressTick += 1
            action()
        } label: {
            Text(title)
                .font(font)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(isProminent ? Theme.onInk : tint)
                .padding(.horizontal, fills ? 2 : 13)
                .frame(minWidth: 48, maxWidth: fills ? .infinity : nil, minHeight: Metrics.stripHeight)
                .background(isProminent ? Theme.ink : Theme.soft)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.innerRadius))
                .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(PressableStyle())
        .sensoryFeedback(.impact(weight: .light), trigger: pressTick)
    }
}
