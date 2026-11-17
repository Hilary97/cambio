import Foundation
import Observation

/// Which amount the keypad is writing to. Tapping a card only moves this pointer; the
/// keypad is the single writer, so the system keyboard never covers the screen.
public enum KeypadTarget: Hashable, Sendable {
    case total
    case received
    case person(Int)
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

    public func personStatus(_ index: Int) -> PersonStatus {
        let shares = shares
        guard shares.indices.contains(index) else { return .empty }
        return describePersonPayment(shareCents: shares[index], receivedInput: personTexts[index] ?? "")
    }

    public var lines: [SplitLine] {
        shares.indices.map { SplitLine(settled: settledPeople.contains($0), status: personStatus($0)) }
    }

    public var splitSummary: SplitSummary { summarizeSplit(lines) }

    public var quickCashOptions: [Int] {
        totalCents.map { Money.quickCashOptions(totalCents: $0) } ?? []
    }

    public var exactCashValue: String? {
        totalCents.map { Money.toInputValue($0) }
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
        var current = editableText()
        guard current.filter({ isDigit($0) }).count < Money.maxWholeDigits else { return }
        if let separator = current.lastIndex(where: { $0 == "." || $0 == "," }) {
            let fraction = current[current.index(after: separator)...]
            if fraction.allSatisfy({ isDigit($0) }), fraction.count >= 2 { return }
        }
        current.append(digit)
        write(current)
    }

    public func appendDecimalSeparator() {
        var current = editableText()
        guard !current.contains("."), !current.contains(",") else { return }
        if current.isEmpty { current = "0" }
        current.append(".")
        write(current)
    }

    public func deleteLastDigit() {
        var current = editableText()
        guard !current.isEmpty else { return }
        current.removeLast()
        write(current)
    }

    /// `Borrar todo` clears the field the keypad points at, not the whole operation.
    public func clearCurrentField() {
        write("")
    }

    // MARK: - Amounts

    /// Editing the total invalidates every capture: each share has changed.
    public func setTotalText(_ value: String) {
        totalText = value
        personTexts.removeAll()
        settledPeople.removeAll()
    }

    public func setReceivedText(_ value: String) {
        receivedText = value
    }

    public func setPersonText(_ value: String, at index: Int) {
        guard !isLocked(index) else { return }
        personTexts[index] = value
    }

    /// `Exacto`: the customer hands over the total, no change at all.
    public func fillExactCash() {
        guard let totalCents else { return }
        setReceivedText(Money.toInputValue(totalCents))
        target = .received
    }

    public func applyQuickCash(_ cents: Int) {
        setReceivedText(Money.toInputValue(cents))
        target = .received
    }

    /// `+$N`: unreadable text is discarded instead of added to garbage.
    public func addCash(_ cents: Int) {
        setReceivedText(Money.toInputValue((receivedCents ?? 0) + cents))
        target = .received
    }

    // MARK: - Split bill

    public func setSplit(_ enabled: Bool) {
        guard enabled != isSplit else { return }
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
        peopleCount = clamped
        personTexts.removeAll()
        settledPeople.removeAll()
        if case let .person(index) = target, index >= clamped { target = .received }
    }

    public func incrementPeople() { setPeopleCount(peopleCount + 1) }
    public func decrementPeople() { setPeopleCount(peopleCount - 1) }

    /// `Cobrar`: locks the row and moves the keypad to the next person still pending.
    public func charge(person index: Int) {
        guard shares.indices.contains(index), personStatus(index).change != nil else { return }
        settledPeople.insert(index)
        target = nextPendingPerson(after: index).map { KeypadTarget.person($0) } ?? .total
    }

    /// `Deshacer`: reopens the row and points the keypad back at it.
    public func undo(person index: Int) {
        settledPeople.remove(index)
        target = .person(index)
    }

    /// `Nueva operación` keeps the split configuration and clears the amounts.
    public func resetOperation() {
        totalText = ""
        receivedText = ""
        personTexts.removeAll()
        settledPeople.removeAll()
        target = .total
    }

    // MARK: - Private

    private var isPersonTarget: Bool {
        if case .person = target { return true }
        return false
    }

    private func nextPendingPerson(after index: Int) -> Int? {
        shares.indices.first { $0 > index && !settledPeople.contains($0) }
    }

    private func editableText() -> String {
        displayText(for: target)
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
