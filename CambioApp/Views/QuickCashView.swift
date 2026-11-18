import CambioCore
import SwiftUI

/// `Exacto`, the two nearest rounds, and the fixed bills to add onto what was received. On a
/// split bill the amount is the person under edit's share, so the same chips charge one person
/// at a time; the fixed bills stay behind, because each person pays their own share and never
/// the whole bill. One row per group: the card must leave the breakdown visible below it.
@MainActor
struct QuickCashView: View {
    let store: CambioStore

    private static let billSteps = [5_000, 10_000, 20_000, 50_000]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(CambioCopy.quickCash).sectionTitle()

            HStack(spacing: 8) {
                ChipButton(title: CambioCopy.exactCash, style: .primary) {
                    store.fillExactCash()
                }
                .disabled(store.cashCents == nil)

                ForEach(store.quickCashChips, id: \.self) { cents in
                    ChipButton(title: Money.formatCents(cents)) {
                        store.applyQuickCash(cents)
                    }
                }
            }

            if !store.isSplit {
                Text(CambioCopy.addBills).sectionTitle()

                HStack(spacing: 8) {
                    ForEach(Self.billSteps, id: \.self) { cents in
                        ChipButton(title: CambioCopy.addBillLabel(cents)) {
                            store.addCash(cents)
                        }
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
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CambioCopy.quickCash.capitalized)
    }
}

@MainActor
struct ChipButton: View {
    enum Style {
        case primary
        case plain
    }

    let title: String
    var style: Style = .plain
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled
    @State private var pressTick = 0

    var body: some View {
        Button {
            pressTick += 1
            action()
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(style == .primary ? Theme.primaryButtonText : Theme.text)
                .frame(maxWidth: .infinity, minHeight: Metrics.touchTarget)
                .background(style == .primary ? Theme.primaryButton : Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.chipRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: Metrics.chipRadius)
                        .strokeBorder(style == .primary ? Theme.primaryButton : Theme.cardBorder)
                }
                .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(PressableStyle())
        .sensoryFeedback(.impact(weight: .light), trigger: pressTick)
    }
}

extension View {
    /// The small uppercase label that introduces a block.
    func sectionTitle() -> some View {
        self
            .font(.caption.weight(.bold))
            .tracking(0.8)
            .foregroundStyle(Theme.mutedText)
    }
}
