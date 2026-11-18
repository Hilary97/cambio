import Testing
@testable import CambioCore

@Suite("Calculator: arithmetic on the amount being typed")
struct CalculatorTests {
    /// `150 + 89 =`
    private func addition() -> Int? {
        var calculator = Calculator(accumulatedCents: 150_00)
        calculator.apply(.add)
        calculator.appendDigit("8")
        calculator.appendDigit("9")
        return calculator.resolve()
    }

    @Test("Adding two whole peso amounts")
    func addsWholePesos() {
        #expect(addition() == 239_00, "150 + 89 is 239.00")
    }

    @Test("Each operator closes the previous one")
    func chainsOperations() {
        var calculator = Calculator(accumulatedCents: 150_00)
        calculator.apply(.add)
        calculator.appendDigit("8")
        calculator.appendDigit("9")
        calculator.apply(.add)
        #expect(calculator.accumulatedCents == 239_00, "the first addition already closed")
        #expect(calculator.operandText.isEmpty, "the operand starts over")
        calculator.appendDigit("4")
        calculator.appendDigit("5")
        #expect(calculator.resolve() == 284_00, "150 + 89 + 45 is 284.00")
    }

    @Test("Multiply and divide read the operand as a count, not as pesos")
    func countsForTimesAndDivide() {
        var times = Calculator(accumulatedCents: 150_00)
        times.apply(.multiply)
        times.appendDigit("3")
        #expect(times.resolve() == 450_00, "150 x 3 is 450.00, not 150.00 x 3.00")

        var divide = Calculator(accumulatedCents: 150_00)
        divide.apply(.divide)
        divide.appendDigit("3")
        #expect(divide.resolve() == 50_00, "150 / 3 is 50.00")
    }

    @Test("A division truncates down, like the change rounding")
    func divideTruncatesDown() {
        var calculator = Calculator(accumulatedCents: 100_00)
        calculator.apply(.divide)
        calculator.appendDigit("3")
        #expect(calculator.resolve() == 33_33, "100 / 3 is 33.33, the rest stays in the till")
    }

    @Test("Subtracting more than there is refuses instead of going negative")
    func negativeResultRefused() {
        var calculator = Calculator(accumulatedCents: 89_00)
        calculator.apply(.subtract)
        calculator.appendDigit("1")
        calculator.appendDigit("5")
        calculator.appendDigit("0")
        #expect(calculator.resolve() == nil)
        #expect(calculator.failure == .negative)
        #expect(calculator.accumulatedCents == 89_00, "a failed expression writes nothing")
    }

    @Test("Dividing by zero refuses instead of trapping")
    func divisionByZeroRefused() {
        var calculator = Calculator(accumulatedCents: 150_00)
        calculator.apply(.divide)
        calculator.appendDigit("0")
        #expect(calculator.resolve() == nil)
        #expect(calculator.failure == .divisionByZero)
        #expect(calculator.accumulatedCents == 150_00)
    }

    @Test("A result bigger than the amount field accepts is refused")
    func oversizedResultRefused() {
        var calculator = Calculator(accumulatedCents: 999_999_999_999_00)
        calculator.apply(.multiply)
        calculator.appendDigit("2")
        #expect(calculator.resolve() == nil)
        #expect(calculator.failure == .tooLarge)
    }

    @Test("The biggest amount the field accepts still multiplies by one")
    func biggestAmountStillReachable() {
        var calculator = Calculator(accumulatedCents: 999_999_999_999_00)
        calculator.apply(.multiply)
        calculator.appendDigit("1")
        #expect(calculator.resolve() == 999_999_999_999_00)
    }

    @Test("A second operator without an operand replaces the first")
    func secondOperatorReplaces() {
        var calculator = Calculator(accumulatedCents: 150_00)
        calculator.apply(.add)
        calculator.apply(.multiply)
        #expect(calculator.operation == .multiply)
        #expect(calculator.accumulatedCents == 150_00)
        #expect(calculator.operandText.isEmpty)
    }

    @Test("Equals waits for the operand instead of guessing")
    func resolveNeedsOperand() {
        var calculator = Calculator(accumulatedCents: 150_00)
        calculator.apply(.add)
        #expect(calculator.isReadyToResolve == false, "150 + needs its right side")
        #expect(calculator.resolve() == nil)
        #expect(calculator.failure == nil, "an unfinished expression is not an error")
        calculator.appendDigit("7")
        #expect(calculator.isReadyToResolve)
        #expect(calculator.resolve() == 157_00)
    }

    @Test("A failure steps aside on the next digit or erase")
    func failureStepsAside() {
        var calculator = Calculator(accumulatedCents: 150_00)
        calculator.apply(.divide)
        calculator.appendDigit("0")
        _ = calculator.resolve()
        #expect(calculator.failure == .divisionByZero)

        calculator.appendDigit("5")
        #expect(calculator.failure == nil, "typing starts a fresh operand")
        #expect(calculator.operandText == "5")

        calculator.deleteLastDigit()
        #expect(calculator.resolve() == nil)
        #expect(calculator.failure == nil, "erase leaves an unfinished expression, not a failure")
    }

    @Test("The right side holds as many digits as an amount does")
    func operandDigitCap() {
        var calculator = Calculator(accumulatedCents: 0)
        calculator.apply(.multiply)
        for _ in 1...20 { calculator.appendDigit("9") }
        #expect(calculator.operandText.count == Money.maxWholeDigits)
    }

    @Test("Double zero obeys the same cap as a single zero")
    func doubleZeroObeysCap() {
        var calculator = Calculator(accumulatedCents: 15_00)
        calculator.apply(.add)
        calculator.appendDigit("8")
        calculator.appendDoubleZero()
        #expect(calculator.operandText == "800", "08 becomes 800")
    }

    @Test("A result is written so the keypad can keep extending it")
    func resultStaysEditable() {
        #expect(Money.editableInput(450_00) == "450", "a cent-free result must stay plain digits")
        #expect(Money.parseAmount(Money.editableInput(450_00)) == 450_00)
        #expect(Money.editableInput(450_50) == "450.50", "centavos keep their two decimals")
        #expect(Money.parseAmount(Money.editableInput(450_50)) == 450_50)
        #expect(Money.editableInput(0) == "0")
    }
}
