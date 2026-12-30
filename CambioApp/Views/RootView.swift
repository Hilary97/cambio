import CambioCore
import SwiftUI

/// Everything on one screen: the amounts, the answer, one contextual strip and the keypad. The
/// result block takes whatever height is left, so nothing scrolls at the default text size; larger
/// type falls back to a scroll instead of clipping.
@MainActor
public struct RootView: View {
    @State private var store: CambioStore
    @State private var isSplitSheetShown = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {
        _store = State(initialValue: CambioStore())
    }

    public init(store: CambioStore) {
        _store = State(initialValue: store)
    }

    public var body: some View {
        GeometryReader { proxy in
            let layout = ScreenLayout(height: proxy.size.height)
            Group {
                if typeSize.isAccessibilitySize {
                    ScrollView { screen(layout) }
                } else {
                    ViewThatFits(in: .vertical) {
                        screen(layout)
                        ScrollView { screen(layout) }
                    }
                }
            }
            .frame(maxWidth: Metrics.screenMaxWidth)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .top) { undoToast }
        }
        .background { Theme.canvas.ignoresSafeArea() }
        .foregroundStyle(Theme.text)
        .sheet(isPresented: $isSplitSheetShown) {
            SplitSheet(store: store)
        }
    }

    private func screen(_ layout: ScreenLayout) -> some View {
        VStack(spacing: 0) {
            HeaderView(store: store) {
                // A refused expression keeps the screen on the total, where it says why.
                guard store.resolveOpenExpression() else { return }
                isSplitSheetShown = true
            }
            VStack(spacing: 2) {
                totalRow(layout)
                cashRow(layout)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(CambioCopy.amounts)
            if store.isSplit {
                PeopleStripView(store: store)
                    .padding(.top, 8)
            }
            ResultBlockView(store: store, layout: layout)
                .padding(.top, layout.resultTopSpacing)
                .padding(.bottom, layout.resultBottomSpacing)
            ContextStripView(store: store)
            KeypadView(store: store, keyHeight: layout.keyHeight)
                .padding(.top, 8)
        }
        .padding(.horizontal, Metrics.screenPadding)
        .padding(.bottom, 6)
    }

    private func totalRow(_ layout: ScreenLayout) -> some View {
        let expression = store.calculatorDisplay
        let amount = CambioCopy.displayAmount(store.totalText)
        return AmountRow(
            label: CambioCopy.total,
            text: expression ?? amount ?? "$0",
            spokenValue: CambioCopy.spokenValue(for: store.totalDisplayText, isExpression: expression != nil),
            isActive: store.target == .total,
            isEmpty: expression == nil && amount == nil,
            isInvalid: store.isUnreadable(.total) || store.isCalculatorFailure,
            minHeight: layout.rowHeight
        ) {
            store.select(.total)
        }
    }

    private func cashRow(_ layout: ScreenLayout) -> some View {
        let index = store.personUnderEdit
        let target = store.cashTarget
        let text = store.displayText(for: target)
        let amount = CambioCopy.displayAmount(text)
        let detail = store.isSplit
            ? store.share(at: index).map { CambioCopy.personPays(index: index, shareCents: $0) }
            : nil
        return AmountRow(
            label: store.isSplit ? CambioCopy.receivedShort : CambioCopy.received,
            detail: detail,
            spokenLabel: store.isSplit ? CambioCopy.received(forPerson: index) : CambioCopy.received,
            text: amount ?? "$0",
            spokenValue: CambioCopy.spokenValue(for: text),
            isActive: store.target == target,
            isEmpty: amount == nil,
            isInvalid: store.isUnreadable(target),
            minHeight: layout.rowHeight
        ) {
            store.focusCash()
        }
    }

    private var undoToast: some View {
        Group {
            if store.lastReset != nil {
                UndoToast(store: store)
                    .frame(maxWidth: Metrics.screenMaxWidth)
                    .padding(.horizontal, Metrics.screenPadding)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: store.lastReset != nil)
    }
}

/// The sizes that change with the screen: a short phone gives up height everywhere but the 44
/// point targets.
struct ScreenLayout {
    let isCompact: Bool

    init(height: CGFloat) {
        isCompact = height < 740
    }

    var rowHeight: CGFloat { isCompact ? 48 : 58 }
    var keyHeight: CGFloat { isCompact ? 50 : 60 }
    var resultMinHeight: CGFloat { isCompact ? 136 : 156 }
    var resultTopSpacing: CGFloat { isCompact ? 6 : 10 }
    var resultBottomSpacing: CGFloat { isCompact ? 8 : 12 }
    /// Largest first: the result block draws the first one that fits.
    var heroSizes: [CGFloat] { isCompact ? [50, 44, 38] : [92, 72, 56] }
    var noteHeight: CGFloat { isCompact ? 28 : 38 }
    var noteWidth: CGFloat { isCompact ? 48 : 58 }
    var coinSize: CGFloat { isCompact ? 30 : 40 }
}
