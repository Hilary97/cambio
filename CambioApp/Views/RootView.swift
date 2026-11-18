import CambioCore
import SwiftUI

/// A full-height shell: the status line and the amounts stay pinned at the top, the keypad
/// stays pinned at the bottom, and only the configuration, the people and the breakdown
/// scroll. The number being typed and the keys are always on screen together.
@MainActor
public struct RootView: View {
    @State private var store: CambioStore

    public init() {
        _store = State(initialValue: CambioStore())
    }

    public init(store: CambioStore) {
        _store = State(initialValue: store)
    }

    public var body: some View {
        VStack(spacing: 0) {
            pinnedHeader
            scrollingMiddle
            pinnedKeypad
        }
        .background { Theme.canvas.ignoresSafeArea() }
        .foregroundStyle(Theme.text)
    }

    // MARK: - Pinned regions

    private var pinnedHeader: some View {
        VStack(spacing: 8) {
            StatusHeaderView(store: store)
            HStack(spacing: 8) {
                AmountCard(
                    label: CambioCopy.total,
                    text: store.totalDisplayText,
                    isActive: store.target == .total,
                    isInvalid: store.isUnreadable(.total) || store.isCalculatorFailure,
                    isExpression: store.calculatorDisplay != nil
                ) {
                    store.select(.total)
                }
                secondAmountCard
            }
            pinnedBreakdown
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .background(Theme.canvas)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.cardBorder)
                .frame(height: 1)
        }
    }

    /// What to hand over, in one pinned line: the bills themselves, not just their total, so the
    /// breakdown never needs a scroll after a keystroke.
    @ViewBuilder
    private var pinnedBreakdown: some View {
        if !store.isSplit,
           let change = store.paymentStatus.change,
           change.hasDisclosure {
            Text(CambioCopy.inlineBreakdown(change))
                .font(.caption.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(CambioCopy.inlineBreakdown(change))
        }
    }

    @ViewBuilder
    private var secondAmountCard: some View {
        if store.isSplit {
            let index = store.personUnderEdit
            AmountCard(
                label: CambioCopy.received(forPerson: index),
                text: store.personTexts[index] ?? "",
                isActive: store.target == .person(index),
                isInvalid: store.isUnreadable(.person(index))
            ) {
                store.select(.person(index))
            }
        } else {
            AmountCard(
                label: CambioCopy.received,
                text: store.receivedText,
                isActive: store.target == .received,
                isInvalid: store.isUnreadable(.received)
            ) {
                store.select(.received)
            }
        }
    }

    private var scrollingMiddle: some View {
        ScrollView {
            VStack(spacing: 12) {
                splitToggle
                if store.isSplit {
                    SplitBillView(store: store)
                }
                QuickCashView(store: store)
                ChangePanelView(store: store)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
        }
        .scrollIndicators(.hidden)
    }

    private var pinnedKeypad: some View {
        KeypadView(store: store)
            .frame(maxWidth: Metrics.keypadMaxWidth)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 6)
            .background(Theme.canvas)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(Theme.cardBorder)
                    .frame(height: 1)
            }
    }

    // MARK: - Configuration

    private var splitToggle: some View {
        Toggle(
            isOn: Binding(
                get: { store.isSplit },
                set: { store.setSplit($0) }
            )
        ) {
            Text(CambioCopy.splitToggle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.text)
        }
        .toggleStyle(.switch)
        .tint(Theme.primaryButton)
        .padding(.horizontal, 12)
        .frame(minHeight: Metrics.touchTarget + 8)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Metrics.cardRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Metrics.cardRadius).strokeBorder(Theme.cardBorder)
        }
    }
}
