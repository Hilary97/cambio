import CambioCore
import SwiftUI

/// `Exacto`, the rounds that cover the total, and the bills to add onto what was received.
@MainActor
struct QuickCashView: View {
    let store: CambioStore

    private static let billSteps = [5_000, 10_000, 20_000, 50_000]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(CambioCopy.quickCash).sectionTitle()

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8)
                ],
                spacing: 8
            ) {
                ChipButton(title: CambioCopy.exactCash, style: .primary) {
                    store.fillExactCash()
                }
                .disabled(store.totalCents == nil)

                ForEach(store.quickCashOptions, id: \.self) { cents in
                    ChipButton(title: Money.formatCents(cents)) {
                        store.applyQuickCash(cents)
                    }
                }
            }

            Text(CambioCopy.addBills).sectionTitle()

            HStack(spacing: 8) {
                ForEach(Self.billSteps, id: \.self) { cents in
                    ChipButton(title: CambioCopy.addBillLabel(cents)) {
                        store.addCash(cents)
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

    var body: some View {
        Button(action: action) {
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
        .buttonStyle(.plain)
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
