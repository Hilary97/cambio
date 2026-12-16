import CambioCore
import SwiftUI

/// The whole watch app: the change to hand over on top, the two amounts being edited in the
/// middle, the keypad below. One screen, no scroll — a scroll view would take the Digital Crown
/// away from the amount, which is the one job the crown has here.
///
/// Everything it shows comes from `CambioCore`, including the wording: the watch has no opinions
/// about money of its own, so it can never disagree with the phone.
@MainActor
struct WatchRootView: View {
    @State private var store = CambioStore()
    /// A monotonic counter rather than the amount itself, so the crown can report *how far* it
    /// turned. Re-reading the amount on every detent would fight the keypad for the same field.
    @State private var crownTicks: Double = 0

    var body: some View {
        VStack(spacing: 5) {
            result
            amounts
            WatchKeypad(store: store)
                .frame(maxHeight: .infinity)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WatchStyle.canvas)
        .foregroundStyle(WatchStyle.text)
        .focusable()
        .digitalCrownRotation(
            $crownTicks,
            from: -1_000_000,
            through: 1_000_000,
            by: 1,
            sensitivity: .low,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
        .onChange(of: crownTicks) { previous, current in
            // The crown reports a position, not a gesture, so the step is the distance moved.
            // A fast turn arrives as several ticks at once and is applied as one write.
            applyCrown(steps: Int(current - previous))
        }
    }

    // MARK: - Readout

    private var result: some View {
        let panel = CambioCopy.panel(status: store.paymentStatus)
        return VStack(spacing: 0) {
            Text(panel.headline)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(WatchStyle.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(panel.amount)
                .font(.system(size: 27, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(amountColour)
                .lineLimit(1)
                .minimumScaleFactor(0.45)
            if let change = store.paymentStatus.change, change.hasDisclosure {
                Text(CambioCopy.inlineBreakdown(change))
                    .font(.system(size: 10, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(WatchStyle.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// The number has to read differently depending on what it is: change in hand, money still
    /// missing, or a refused amount. Never colour alone — the headline says it too.
    private var amountColour: Color {
        switch store.paymentStatus {
        case .waiting: WatchStyle.secondary
        case .invalid, .short: WatchStyle.brand
        case .ready: WatchStyle.success
        }
    }

    // MARK: - Amounts

    private var amounts: some View {
        VStack(spacing: 3) {
            amount(label: CambioCopy.total, target: .total, text: store.totalText)
            amount(label: CambioCopy.received, target: .received, text: store.receivedText)
        }
    }

    /// A row is not a field: tapping it only points the keypad here. `store.select` owns that
    /// pointer, so the highlight and the writer can never disagree.
    private func amount(label: String, target: KeypadTarget, text: String) -> some View {
        let isActive = store.target == target
        let shown = text.isEmpty ? "—" : Money.groupedInput(text)
        return Button {
            store.select(target)
        } label: {
            HStack(spacing: 3) {
                Text(label)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(isActive ? WatchStyle.active : WatchStyle.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 2)
                Text(shown)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(isActive ? WatchStyle.text : WatchStyle.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .padding(.horizontal, 5)
            .frame(maxWidth: .infinity, minHeight: 24)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(isActive ? WatchStyle.activeSurface : WatchStyle.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(isActive ? WatchStyle.active : WatchStyle.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(text.isEmpty ? "vacío" : text)
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
    }

    // MARK: - Digital Crown

    /// The crown moves the field the keypad points at, and nothing else. Every write goes through
    /// the store, so it obeys the same limits as a typed digit — including closing an expression
    /// on the total, which is the same rule a typed digit follows.
    private func applyCrown(steps: Int) {
        guard steps != 0 else { return }
        let delta = steps * WatchStyle.crownStepCents
        switch store.target {
        case .total:
            store.setTotalText(Money.editableInput(clamp((store.totalCents ?? 0) + delta)))
        case .received:
            store.setReceivedText(Money.editableInput(clamp((store.receivedCents ?? 0) + delta)))
        case .person:
            // The watch never points the keypad at a person: `Dividir cuenta` is iPhone-only, so
            // there is no share to move here.
            break
        }
    }

    /// Never below zero and never above what the domain accepts, so the crown cannot produce a
    /// field that the rest of the app would then have to refuse.
    private func clamp(_ cents: Int) -> Int {
        min(max(cents, 0), WatchStyle.maxCents)
    }
}
