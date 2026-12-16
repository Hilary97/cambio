import Foundation

/// The arithmetic behind the `+`, `−`, `×`, `÷` and `=` keys on the total.
///
/// A value type that owns one expression at a time. It never touches the store and never answers
/// a number it has not checked, so an expression that cannot be applied writes nothing at all:
/// the cashier sees why and fixes the operand instead of ending up with a wrong total.
public struct Calculator: Equatable, Sendable {
    public enum Operation: String, Equatable, Sendable {
        case add = "+"
        case subtract = "−"
        case multiply = "×"
        case divide = "÷"
    }

    /// Why an expression was refused. Every case is reported to the cashier; none of them writes.
    public enum Failure: Equatable, Sendable {
        case divisionByZero
        case negative
        case tooLarge
    }

    /// The largest amount `Money.parseAmount` reads back, which is what makes every accepted
    /// result writable into the total field. It is `Money`'s ceiling, not a second opinion about
    /// it: the two limits describe the same field, so they cannot disagree.
    public static let maxCents = Money.maxCents

    public private(set) var accumulatedCents: Int
    public private(set) var operation: Operation?
    public private(set) var operandText: String = ""
    public private(set) var failure: Failure?

    public init(accumulatedCents: Int) {
        self.accumulatedCents = accumulatedCents
    }

    /// Whether there is anything to close: an operator and a right side to apply it to.
    public var isReadyToResolve: Bool {
        operation != nil && !operandText.isEmpty && failure == nil
    }

    public mutating func appendDigit(_ digit: Character) {
        guard digit >= "0", digit <= "9" else { return }
        if failure != nil {
            failure = nil
            operandText = ""
        }
        guard operandText.count < Money.maxWholeDigits else { return }
        operandText.append(digit)
    }

    /// `00` on the right side, with the same cap as a single zero.
    public mutating func appendDoubleZero() {
        appendDigit("0")
        appendDigit("0")
    }

    public mutating func deleteLastDigit() {
        guard failure == nil else {
            failure = nil
            return
        }
        guard !operandText.isEmpty else { return }
        operandText.removeLast()
    }

    /// A new operator closes the one before it, so `150 + 89 +` already reads `239 +`. With no
    /// right side typed yet it only replaces the operator, and `150 + ×` stays `150 ×`.
    public mutating func apply(_ newOperation: Operation) {
        guard failure == nil else { return }
        if isReadyToResolve {
            guard let resolved = resolveOperand() else { return }
            accumulatedCents = resolved
            operandText = ""
        }
        operation = newOperation
    }

    /// Closes the expression and answers the result, or `nil` while it is unfinished or refused.
    /// A refusal leaves the accumulated amount and the operand in place, so the next digit or
    /// erase fixes it instead of starting over.
    public mutating func resolve() -> Int? {
        guard isReadyToResolve, let result = resolveOperand() else { return nil }
        accumulatedCents = result
        operation = nil
        operandText = ""
        return result
    }

    // MARK: - Private

    private mutating func resolveOperand() -> Int? {
        guard let operation, let operand = operandValue else { return nil }
        switch operation {
        case .add:
            let (sum, overflow) = accumulatedCents.addingReportingOverflow(operand)
            return accept(overflow ? nil : sum)
        case .subtract:
            let (difference, overflow) = accumulatedCents.subtractingReportingOverflow(operand)
            return accept(overflow ? nil : difference)
        case .multiply:
            let (product, overflow) = accumulatedCents.multipliedReportingOverflow(by: operand)
            return accept(overflow ? nil : product)
        case .divide:
            guard operand != 0 else {
                failure = .divisionByZero
                return nil
            }
            return accept(accumulatedCents / operand)
        }
    }

    /// A right side is pesos for `+` and `−`, because the keypad types pesos, and a count for `×`
    /// and `÷`: `150 × 300` is three hundred times the total, while reading `300` as three pesos
    /// would make the key useless.
    private var operandValue: Int? {
        guard !operandText.isEmpty, let units = Int(operandText) else { return nil }
        switch operation {
        case .add, .subtract: return units * 100
        case .multiply, .divide: return units
        case .none: return nil
        }
    }

    /// Refuses anything the amount field could not hold: `nil` from an overflow is too large, a
    /// negative amount has no written form, and above `maxCents` the keypad cannot read it back.
    private mutating func accept(_ result: Int?) -> Int? {
        guard let result else {
            failure = .tooLarge
            return nil
        }
        guard result >= 0 else {
            failure = .negative
            return nil
        }
        guard result <= Self.maxCents else {
            failure = .tooLarge
            return nil
        }
        return result
    }
}
