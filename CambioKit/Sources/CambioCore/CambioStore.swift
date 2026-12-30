import Foundation
import Observation

/// Which amount the keypad is writing to. Tapping a card only moves this pointer; the
/// keypad is the single writer, so the system keyboard never covers the screen.
public enum KeypadTarget: Hashable, Sendable {
    case total
    case received
    case person(Int)
}

/// What `Nueva operación` cleared, kept only long enough to take it back once. A struct instead of
/// a live capture so restoring cannot share mutable state with the operation it restores.
public struct OperationSnapshot: Equatable, Sendable {
    public let totalText: String
    public let receivedText: String
    public let personTexts: [Int: String]
    public let settledPeople: Set<Int>
    public let target: KeypadTarget
    public let isSplit: Bool
    public let peopleCount: Int
}

/// The whole screen state: what was typed, who is being edited, who has paid. The views
/// read it; only the methods here write it.
@MainActor
@Observable
public final class CambioStore {
    public var totalText: String = ""
    public var receivedText: String = ""
    public var isSplit: Bool = false
    public private(set) var peopleCount: Int = Split.minPeople
    public private(set) var target: KeypadTarget = .total
    public private(set) var personTexts: [Int: String] = [:]
    public private(set) var settledPeople: Set<Int> = []
    /// The operation `Nueva operación` cleared, while taking it back is still honest: one undo,
    /// and only until the cashier touches anything. `nil` the rest of the time.
    public private(set) var lastReset: OperationSnapshot?
    /// The expression the operator keys are composing on the total. It lives beside `totalText`
    /// and never inside it: the total stays a readable amount, so the payment status, the split
    /// and the change never read half a sum.
    public private(set) var calculator: Calculator?

    public init() {}

    // MARK: - Derived state

    public var totalCents: Int? { Money.parseAmount(totalText) }
    public var receivedCents: Int? { Money.parseAmount(receivedText) }

    public var paymentStatus: PaymentStatus {
        describePayment(totalInput: totalText, receivedInput: receivedText)
    }

    /// One share per person, adding up to the total.
    public var shares: [Int] {
        guard let totalCents else { return [] }
        return Split.splitEvenly(totalCents: totalCents, people: peopleCount)
    }

    /// A person's share, or nothing when that row no longer exists. SwiftUI keeps asking a
    /// `ForEach` for the content of rows it is removing — after `Nueva operación`, after the
    /// total is cleared, after the count drops — and those rows outlive the array, so this
    /// answer has to be total instead of trapping on a stale index.
    public func share(at index: Int) -> Int? {
        let shares = shares
        return shares.indices.contains(index) ? shares[index] : nil
    }

    public func personStatus(_ index: Int) -> PersonStatus {
        let shares = shares
        guard shares.indices.contains(index) else { return .empty }
        return describePersonPayment(shareCents: shares[index], receivedInput: personTexts[index] ?? "")
    }

    public var lines: [SplitLine] {
        shares.indices.map { SplitLine(settled: settledPeople.contains($0), status: personStatus($0)) }
    }

    public var splitSummary: SplitSummary { summarizeSplit(lines) }

    /// The amount the quick-cash chips act on: the cash that comes in. On a split bill each
    /// person pays their own share, so the chips follow the person under edit and never the
    /// total, which nobody hands over at once.
    public var cashCents: Int? {
        guard isSplit else { return totalCents }
        let shares = shares
        let index = personUnderEdit
        return shares.indices.contains(index) ? shares[index] : nil
    }

    /// Where the chips write: the received field, or the person under edit on a split bill.
    public var cashTarget: KeypadTarget {
        isSplit ? .person(personUnderEdit) : .received
    }

    public var quickCashOptions: [Int] {
        cashCents.map { Money.quickCashOptions(totalCents: $0) } ?? []
    }

    /// The rounds the montos card draws: the two nearest. The domain knows every round, but a
    /// cashier taps the closest one, and the card has to stay short enough for the breakdown to
    /// remain on screen without scrolling.
    public var quickCashChips: [Int] {
        Array(quickCashOptions.prefix(2))
    }

    public var exactCashValue: String? {
        cashCents.map { Money.toInputValue($0) }
    }

    /// A person is locked once they have paid enough; `Deshacer` is the only way back.
    public func isLocked(_ index: Int) -> Bool {
        settledPeople.contains(index) && personStatus(index).change != nil
    }

    /// The person the second pinned card shows on a split bill.
    public var personUnderEdit: Int {
        if case let .person(index) = target, shares.indices.contains(index) { return index }
        if let pending = shares.indices.first(where: { !settledPeople.contains($0) }) { return pending }
        return 0
    }

    public func displayText(for target: KeypadTarget) -> String {
        switch target {
        case .total: totalText
        case .received: receivedText
        case let .person(index): personTexts[index] ?? ""
        }
    }

    /// Text that is neither blank nor readable is the only thing that deserves an error.
    public func isUnreadable(_ target: KeypadTarget) -> Bool {
        switch target {
        case .total:
            return !isBlank(totalText) && Money.parseAmount(totalText) == nil
        case .received:
            return !isBlank(receivedText) && Money.parseAmount(receivedText) == nil
        case let .person(index):
            return personStatus(index) == .invalid
        }
    }

    // MARK: - Keypad

    public func select(_ newTarget: KeypadTarget) {
        if case let .person(index) = newTarget, isLocked(index) { return }
        target = newTarget
    }

    public func appendDigit(_ digit: Character) {
        guard isDigit(digit) else { return }
        if isCalculatorEditing {
            calculator?.appendDigit(digit)
            return
        }
        var current = keyableText()
        guard current.filter({ isDigit($0) }).count < Money.maxWholeDigits else { return }
        if let separator = current.lastIndex(where: { $0 == "." || $0 == "," }) {
            let fraction = current[current.index(after: separator)...]
            if fraction.allSatisfy({ isDigit($0) }), fraction.count >= 2 { return }
        }
        current.append(digit)
        write(current)
    }

    /// `00`: the two zeros that turn a typed `15` into `1500` in one tap. Each zero obeys the
    /// same guards as a single key, so the twelve digit and two fraction limits still hold, and a
    /// charged row still refuses both.
    public func appendDoubleZero() {
        appendDigit("0")
        appendDigit("0")
    }

    public func appendDecimalSeparator() {
        // The right side of an expression is a whole peso count, so there is no decimal to add:
        // ignoring the key keeps the expression instead of quietly replacing it.
        guard !isCalculatorEditing else { return }
        var current = displayText(for: target)
        guard !current.contains("."), !current.contains(",") else { return }
        if current.isEmpty { current = "0" }
        current.append(".")
        write(current)
    }

    public func deleteLastDigit() {
        if isCalculatorEditing {
            calculator?.deleteLastDigit()
            return
        }
        var current = keyableText()
        guard !current.isEmpty else { return }
        // Centavos go all at once: the keypad has no way to type them back one by one.
        if let dot = current.firstIndex(of: ".") {
            current.removeSubrange(dot...)
        } else {
            current.removeLast()
        }
        write(current)
    }

    /// `Borrar todo` clears the field the keypad points at, not the whole operation. On the total it
    /// also closes an open expression, which is the way back out of one.
    public func clearCurrentField() {
        if isCalculatorAvailable { calculator = nil }
        write("")
    }

    // MARK: - Moving between amounts

    /// Closes an open expression before the keypad leaves the total. `false` means it was refused:
    /// the refusal stays on screen and the keypad stays where it is.
    @discardableResult
    public func resolveOpenExpression() -> Bool {
        guard var open = calculator else { return true }
        guard open.failure == nil else { return false }
        let isDangling = !open.isReadyToResolve
        if !isDangling, open.resolve() == nil {
            calculator = open
            return false
        }
        let cents = open.accumulatedCents
        setTotalText(isDangling && cents == 0 ? "" : Money.editableInput(cents))
        return true
    }

    /// Points the keypad at the cash: the received field, or the person under edit.
    public func focusCash() {
        guard resolveOpenExpression() else { return }
        target = cashTarget
    }

    /// Unlike `select`, this reaches a charged person, so their change can be read again and the
    /// charge undone. Every write to a locked row is still refused.
    public func selectPerson(_ index: Int) {
        guard resolveOpenExpression(), isSplit, shares.indices.contains(index) else { return }
        target = .person(index)
    }

    // MARK: - Primary key

    /// The payment the screen is about: the whole bill, or the person under edit's share.
    public var currentStatus: PaymentStatus {
        guard isSplit else { return paymentStatus }
        switch personStatus(personUnderEdit) {
        case .empty: return .waiting
        case .invalid: return .invalid
        case let .short(missingCents): return .short(missingCents: missingCents)
        case let .ready(change): return .ready(change: change)
        }
    }

    public var primaryKey: PrimaryKey {
        if target == .total {
            return .receive(enabled: calculator != nil || totalCents != nil)
        }
        if isSplit {
            guard !shares.isEmpty else { return .needsTotal }
            if shares.indices.allSatisfy({ isLocked($0) }) { return .newOperation }
            if isLocked(personUnderEdit) { return .nextPerson(after: personUnderEdit) }
        }
        switch currentStatus {
        case .ready: return isSplit ? .charge(person: personUnderEdit) : .newOperation
        case let .short(missingCents): return .short(missingCents: missingCents)
        case .invalid: return .invalid
        case .waiting: return totalCents == nil ? .needsTotal : .needsCash
        }
    }

    public func pressPrimaryKey() {
        switch primaryKey {
        case .receive(enabled: true): focusCash()
        case .newOperation: resetOperation()
        // Charging an already charged person changes nothing and moves to the next pending one.
        case let .charge(index), let .nextPerson(index): charge(person: index)
        case .receive, .short, .needsCash, .needsTotal, .invalid: break
        }
    }

    // MARK: - Calculator

    /// The operators act on the total and nothing else: a split bill gives each person one share,
    /// and the cash received is a single number the cashier reads off the bills.
    public var isCalculatorAvailable: Bool {
        if case .total = target { return true }
        return false
    }

    /// What the total card shows: the live expression while one is open, the typed amount
    /// otherwise. The field still holds a readable amount; this is only what is drawn.
    public var totalDisplayText: String { calculatorDisplay ?? totalText }

    /// The expression on screen, or why it was refused, or `nil` when no expression is open.
    public var calculatorDisplay: String? {
        guard let calculator else { return nil }
        guard let failure = calculator.failure else { return CambioCopy.calculatorLine(calculator) }
        return CambioCopy.calculatorFailure(failure)
    }

    /// `=` answers only with a right side to apply, so the key fades instead of guessing. Like the
    /// operator keys, it lives on the total and nowhere else.
    public var canResolveCalculation: Bool {
        isCalculatorAvailable && calculator?.isReadyToResolve == true
    }

    /// Whether the line on the total card is a refusal rather than an expression, so the card can
    /// draw it as the error it is.
    public var isCalculatorFailure: Bool { calculator?.failure != nil }

    /// A green operator key: opens the expression on the first tap, and closes the previous
    /// operation on every later one.
    public func applyCalculatorOperation(_ operation: Calculator.Operation) {
        guard isCalculatorAvailable, !isUnreadable(.total) else { return }
        if calculator == nil {
            let start = totalCents ?? 0
            // The total is about to be replaced by its own sum, so it stops being an amount for as
            // long as the expression is open (see `calculator`).
            setTotalText("")
            calculator = Calculator(accumulatedCents: start)
        }
        calculator?.apply(operation)
    }

    /// `=`: writes the result into the total and closes the expression. A refused expression writes
    /// nothing and keeps its operands, so the next digit fixes it.
    public func resolveCalculator() {
        guard isCalculatorAvailable, let result = calculator?.resolve() else { return }
        calculator = nil
        setTotalText(Money.editableInput(result))
    }

    /// An expression on the total is a total edit, so any direct write closes it: there is no state
    /// where a stale expression and a fresh total disagree on screen.
    private var isCalculatorEditing: Bool {
        calculator != nil && isCalculatorAvailable
    }

    // MARK: - Amounts

    /// Editing the total invalidates every capture: each share has changed. It also closes any
    /// expression, because the written value and the expression can never both be the truth.
    public func setTotalText(_ value: String) {
        totalText = value
        calculator = nil
        personTexts.removeAll()
        settledPeople.removeAll()
        lastReset = nil
    }

    public func setReceivedText(_ value: String) {
        receivedText = value
        lastReset = nil
    }

    public func setPersonText(_ value: String, at index: Int) {
        guard !isLocked(index) else { return }
        personTexts[index] = value
        lastReset = nil
    }

    /// `Exacto`: the customer hands over the amount, no change at all. On a split bill that is
    /// the person's own share.
    public func fillExactCash() {
        guard let cashCents else { return }
        writeCash(cashCents)
    }

    /// A quick cash round replaces the active cash field; it never adds, so a mis-tap is one
    /// more tap away from correct.
    public func applyQuickCash(_ cents: Int) {
        writeCash(cents)
    }

    /// `+$N`: the bills the customer hands over on top of what was already received, so they
    /// accumulate. Unreadable text is discarded instead of added to garbage.
    public func addCash(_ cents: Int) {
        setReceivedText(Money.toInputValue((receivedCents ?? 0) + cents))
        target = .received
    }

    // MARK: - Split bill

    public func setSplit(_ enabled: Bool) {
        guard enabled != isSplit else { return }
        lastReset = nil
        isSplit = enabled
        if enabled, !isPersonTarget {
            target = .person(personUnderEdit)
        } else if !enabled, isPersonTarget {
            target = .received
        }
    }

    public func setPeopleCount(_ count: Int) {
        let clamped = Split.clampPeopleCount(count)
        guard clamped != peopleCount else { return }
        lastReset = nil
        peopleCount = clamped
        personTexts.removeAll()
        settledPeople.removeAll()
        if case let .person(index) = target, index >= clamped { target = .received }
    }

    /// How many people pay: one is a bill that is not split.
    public var splitCount: Int { isSplit ? peopleCount : 1 }

    /// The single split control: more than one person splits the bill. A new count invalidates
    /// every capture, because each share has changed.
    public func setSplitCount(_ count: Int) {
        let count = Split.clampPeopleCount(count)
        guard count != splitCount else { return }
        setPeopleCount(count)
        setSplit(count > 1)
        personTexts.removeAll()
        settledPeople.removeAll()
        lastReset = nil
        if totalCents == nil {
            target = .total
        } else {
            target = isSplit ? .person(0) : .received
        }
    }

    public func incrementPeople() { setPeopleCount(peopleCount + 1) }
    public func decrementPeople() { setPeopleCount(peopleCount - 1) }

    /// `Cobrar`: locks the row and hands the keypad to the next account still pending. Charging
    /// out of order must never drop the keypad on the total, because a digit typed there calls
    /// `setTotalText`, which clears every row that was just charged; it wraps to the first pending
    /// row instead, and stays on the charged one when nobody is left.
    public func charge(person index: Int) {
        guard shares.indices.contains(index), personStatus(index).change != nil else { return }
        settledPeople.insert(index)
        target = nextPendingTarget(after: index) ?? .person(index)
    }

    /// The green key under the keypad charges the account the cashier is looking at: the person
    /// under edit, or the first one still pending. A short person is refused, so the key can never
    /// mark an account paid that has not handed over its share.
    public func chargeCurrentPerson() {
        charge(person: personUnderEdit)
    }

    /// `Deshacer`: reopens the row and points the keypad back at it.
    public func undo(person index: Int) {
        lastReset = nil
        settledPeople.remove(index)
        target = .person(index)
    }

    /// `Nueva operación` clears the amounts and goes back to one person, so the next sale is never
    /// split by accident. It remembers what it cleared so the tap can be taken back once.
    public func resetOperation() {
        let cleared = snapshot()
        totalText = ""
        receivedText = ""
        calculator = nil
        personTexts.removeAll()
        settledPeople.removeAll()
        isSplit = false
        peopleCount = Split.minPeople
        target = .total
        lastReset = cleared
    }

    /// Takes back the last `Nueva operación`, once. After this, or after any edit, there is
    /// nothing left to take back.
    public func undoReset() {
        guard let snapshot = lastReset else { return }
        totalText = snapshot.totalText
        receivedText = snapshot.receivedText
        personTexts = snapshot.personTexts
        settledPeople = snapshot.settledPeople
        isSplit = snapshot.isSplit
        peopleCount = snapshot.peopleCount
        target = snapshot.target
        lastReset = nil
    }

    /// Closes the undo window when its seconds run out.
    public func dismissResetUndo() {
        lastReset = nil
    }

    // MARK: - Private

    private func snapshot() -> OperationSnapshot {
        OperationSnapshot(
            totalText: totalText,
            receivedText: receivedText,
            personTexts: personTexts,
            settledPeople: settledPeople,
            target: target,
            isSplit: isSplit,
            peopleCount: peopleCount
        )
    }

    private var isPersonTarget: Bool {
        if case .person = target { return true }
        return false
    }

    /// The row the keypad should point at after a charge: the next one ahead, else the first one
    /// still pending anywhere, because charge order is not row order.
    private func nextPendingTarget(after index: Int) -> KeypadTarget? {
        let ahead = shares.indices.first { $0 > index && !settledPeople.contains($0) }
        guard let pending = ahead ?? shares.indices.first(where: { !settledPeople.contains($0) }) else {
            return nil
        }
        return .person(pending)
    }

    /// The field as the keys see it: zero centavos are not drawn, so `Exacto`'s `1350.00` is
    /// edited as the `1350` on screen.
    private func keyableText() -> String {
        let text = displayText(for: target)
        return text.hasSuffix(".00") ? String(text.dropLast(3)) : text
    }

    /// Writes a chip's amount into the cash field the keypad can reach, and points the keypad
    /// at it. A locked row refuses both, so a charged person keeps its amount.
    private func writeCash(_ cents: Int) {
        let destination = cashTarget
        select(destination)
        guard target == destination else { return }
        write(Money.toInputValue(cents))
    }

    private func write(_ value: String) {
        switch target {
        case .total: setTotalText(value)
        case .received: setReceivedText(value)
        case let .person(index): setPersonText(value, at: index)
        }
    }

    private func isBlank(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func isDigit(_ character: Character) -> Bool {
        character >= "0" && character <= "9"
    }
}
