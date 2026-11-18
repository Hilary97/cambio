import Testing
@testable import CambioCore

/// The corners the main suites leave open: the field never carrying half a sum, every refusal
/// announced from the store, the boundaries of what the field can hold, and the two keys that
/// could quietly reach an expression they do not own.
@MainActor
@Suite("Calculator: display, refusals and boundaries")
struct CalculatorRegressionTests {
    private func makeStore(total: String = "") -> CambioStore {
        let store = CambioStore()
        if !total.isEmpty { store.setTotalText(total) }
        return store
    }

    private func tap(_ store: CambioStore, _ text: String) {
        for character in text { store.appendDigit(character) }
    }

    @Test("An open expression never leaks into the total")
    func displayNeverLeaksIntoTheField() {
        let store = makeStore(total: "150")
        let steps: [() -> Void] = [
            { store.applyCalculatorOperation(.add) },
            { self.tap(store, "89") },
            { store.applyCalculatorOperation(.divide) },
            { self.tap(store, "0"); store.resolveCalculator() },
            { self.tap(store, "3"); store.resolveCalculator() },
            { store.setTotalText("77") },
            { store.applyCalculatorOperation(.add); self.tap(store, "3"); store.clearCurrentField() }
        ]
        for step in steps {
            step()
            if store.calculatorDisplay != nil {
                #expect(store.totalText == "", "an open expression is never an amount")
                #expect(store.totalCents == nil)
                #expect(store.paymentStatus.change == nil, "no change off a stale total")
            } else {
                #expect(store.totalDisplayText == store.totalText)
            }
        }
    }

    @Test("Every refusal names itself and writes nothing")
    func refusalsFromTheStore() {
        let negative = makeStore(total: "89")
        negative.applyCalculatorOperation(.subtract)
        tap(negative, "150")
        negative.resolveCalculator()
        #expect(negative.totalDisplayText == CambioCopy.calculatorNegative)
        #expect(negative.totalText.isEmpty)
        #expect(negative.isCalculatorFailure)

        let byZero = makeStore(total: "150")
        byZero.applyCalculatorOperation(.divide)
        tap(byZero, "0")
        byZero.resolveCalculator()
        #expect(byZero.totalDisplayText == CambioCopy.calculatorDivisionByZero)
        #expect(byZero.totalCents == nil)

        let tooLarge = makeStore(total: "999999999999.99")
        tooLarge.applyCalculatorOperation(.add)
        tap(tooLarge, "1")
        tooLarge.resolveCalculator()
        #expect(tooLarge.totalDisplayText == CambioCopy.calculatorTooLarge)
        #expect(tooLarge.totalCents == nil)

        #expect(makeStore(total: "150").isCalculatorFailure == false, "no expression, no error")
    }

    @Test("The biggest acceptable amount survives the round trip")
    func biggestResultRoundTrips() {
        #expect(Money.parseAmount("999999999999.99") == Calculator.maxCents)
        let store = makeStore(total: "999999999999.99")
        store.applyCalculatorOperation(.multiply)
        tap(store, "1")
        store.resolveCalculator()
        #expect(store.totalText == "999999999999.99")
        #expect(store.totalCents == Calculator.maxCents)
    }

    @Test("A twelve digit operand is all the right side holds")
    func operandCapKeepsTheArithmeticSafe() {
        var calculator = Calculator(accumulatedCents: 0)
        calculator.apply(.add)
        for _ in 1...20 { calculator.appendDigit("9") }
        #expect(calculator.operandText.count == Money.maxWholeDigits)
        #expect(calculator.resolve() == 999_999_999_999_00, "units times one hundred stays inside Int")
        #expect(Money.parseAmount(Money.editableInput(999_999_999_999_00)) == 999_999_999_999_00)
    }

    @Test("An open expression waits while the keypad is on the cash or a person")
    func expressionWaitsForTheTotal() {
        let store = makeStore(total: "150")
        store.applyCalculatorOperation(.add)
        tap(store, "8")
        store.select(.received)
        store.applyCalculatorOperation(.multiply)
        tap(store, "200")
        #expect(store.receivedText == "200", "the cash field types exactly as before")
        #expect(store.calculatorDisplay == "150 + 8", "no operator opens or closes off the total")
        store.setSplit(true)
        #expect(store.isCalculatorAvailable == false)
        store.setSplit(false)
        store.select(.total)
        tap(store, "7")
        store.resolveCalculator()
        #expect(store.totalCents == 237_00)
    }

    @Test("The line shows the closed chain and replaces a repeated operator")
    func chainLineAndReplacement() {
        let store = makeStore(total: "150")
        store.applyCalculatorOperation(.add)
        tap(store, "89")
        store.applyCalculatorOperation(.add)
        #expect(store.totalDisplayText == "239 +")
        store.applyCalculatorOperation(.multiply)
        #expect(store.totalDisplayText == "239 ×")
        store.applyCalculatorOperation(.add)
        tap(store, "45")
        store.resolveCalculator()
        #expect(store.totalCents == 284_00)
    }

    @Test("Equals and the decimal separator cannot reach an expression they do not own")
    func keysStayInsideTheTotal() {
        let store = makeStore(total: "150")
        store.applyCalculatorOperation(.add)
        tap(store, "8")

        store.appendDecimalSeparator()
        #expect(store.calculatorDisplay == "150 + 8", "the separator neither enters nor drops it")
        #expect(store.totalText == "")

        store.select(.received)
        #expect(store.canResolveCalculation == false, "the row is off, so the key is off too")
        store.resolveCalculator()
        #expect(store.calculatorDisplay == "150 + 8", "equals does nothing off the total")
    }
}
