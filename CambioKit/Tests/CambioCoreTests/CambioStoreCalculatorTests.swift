import Testing
@testable import CambioCore

@MainActor
@Suite("Calculator wired into the total field")
struct CambioStoreCalculatorTests {
    private func makeStore(total: String = "") -> CambioStore {
        let store = CambioStore()
        if !total.isEmpty { store.setTotalText(total) }
        return store
    }

    private func tap(_ store: CambioStore, _ text: String) {
        for character in text { store.appendDigit(character) }
    }

    @Test("Prices add up into the total")
    func addsIntoTotal() {
        let store = makeStore()
        tap(store, "150")
        store.applyCalculatorOperation(.add)
        tap(store, "89")
        store.resolveCalculator()
        #expect(store.totalText == "239")
        #expect(store.totalCents == 239_00)
        #expect(store.calculatorDisplay == nil, "the expression is closed")
    }

    @Test("A chain closes each operator on the way")
    func chains() {
        let store = makeStore()
        tap(store, "150")
        store.applyCalculatorOperation(.add)
        tap(store, "89")
        store.applyCalculatorOperation(.add)
        #expect(store.calculatorDisplay == "239 +", "the first sum already happened")
        tap(store, "45")
        store.resolveCalculator()
        #expect(store.totalCents == 284_00)
    }

    @Test("An open expression leaves the total empty so no stale change shows")
    func openExpressionHoldsTheTotalEmpty() {
        let store = makeStore(total: "150")
        store.applyCalculatorOperation(.add)
        tap(store, "8")
        #expect(store.totalText == "", "half a sum is never an amount")
        #expect(store.totalCents == nil)
        #expect(store.calculatorDisplay == "150 + 8")
        #expect(store.isUnreadable(.total) == false, "typing an expression is not an error")
    }

    @Test("Double zero and backspace work on the operand")
    func keysFollowTheOperand() {
        let store = makeStore(total: "150")
        store.applyCalculatorOperation(.add)
        tap(store, "8")
        store.appendDoubleZero()
        #expect(store.calculatorDisplay == "150 + 800")
        store.deleteLastDigit()
        #expect(store.calculatorDisplay == "150 + 80")
        store.deleteLastDigit()
        store.deleteLastDigit()
        #expect(store.calculatorDisplay == "150 +", "an empty operand keeps the operator")
    }

    @Test("Trash closes the expression and clears the total")
    func trashClosesTheExpression() {
        let store = makeStore(total: "150")
        store.applyCalculatorOperation(.add)
        tap(store, "89")
        store.clearCurrentField()
        #expect(store.calculatorDisplay == nil)
        #expect(store.totalText == "")
        tap(store, "45")
        #expect(store.totalText == "45", "the keypad goes back to the plain field")
    }

    @Test("Equals stays off until the operand arrives")
    func equalsNeedsOperand() {
        let store = makeStore(total: "150")
        store.applyCalculatorOperation(.add)
        #expect(store.canResolveCalculation == false)
        store.resolveCalculator()
        #expect(store.calculatorDisplay == "150 +", "nothing happened, nothing was lost")
        tap(store, "7")
        #expect(store.canResolveCalculation)
        store.resolveCalculator()
        #expect(store.totalCents == 157_00)
    }

    @Test("A refused expression says why and writes nothing")
    func refusalKeepsTheTotal() {
        let store = makeStore(total: "150")
        store.applyCalculatorOperation(.divide)
        tap(store, "0")
        store.resolveCalculator()
        #expect(store.calculatorDisplay == CambioCopy.calculatorDivisionByZero)
        #expect(store.totalText == "", "a refused expression never becomes an amount")
        tap(store, "3")
        store.resolveCalculator()
        #expect(store.totalCents == 50_00, "the fix applies to the same expression")
    }

    @Test("The result can be extended with the keypad")
    func resultStaysEditable() {
        let store = makeStore(total: "150")
        store.applyCalculatorOperation(.add)
        tap(store, "89")
        store.resolveCalculator()
        tap(store, "0")
        #expect(store.totalText == "2390", "a cent-free result is written as plain digits")
    }

    @Test("Times and divide read the operand as a count")
    func countsForTimesAndDivide() {
        let store = makeStore(total: "150")
        store.applyCalculatorOperation(.multiply)
        tap(store, "3")
        store.resolveCalculator()
        #expect(store.totalCents == 450_00)

        let dividing = makeStore(total: "100")
        dividing.applyCalculatorOperation(.divide)
        tap(dividing, "3")
        dividing.resolveCalculator()
        #expect(dividing.totalText == "33.33", "centavos keep their two decimals")
        #expect(dividing.totalCents == 33_33)
    }

    @Test("The received field and the people never get a calculator")
    func otherFieldsAreUntouched() {
        let store = makeStore(total: "150")
        store.select(.received)
        #expect(store.isCalculatorAvailable == false)
        store.applyCalculatorOperation(.add)
        #expect(store.calculatorDisplay == nil, "no expression opens on the cash")
        tap(store, "200")
        #expect(store.receivedText == "200", "typing behaves exactly as before")

        store.setSplit(true)
        store.select(.person(0))
        #expect(store.isCalculatorAvailable == false)
        store.applyCalculatorOperation(.multiply)
        #expect(store.calculatorDisplay == nil)
        tap(store, "50")
        #expect(store.displayText(for: .person(0)) == "50")
    }

    @Test("A new operation drops any expression")
    func resetDropsTheExpression() {
        let store = makeStore(total: "150")
        store.applyCalculatorOperation(.add)
        tap(store, "89")
        store.resetOperation()
        #expect(store.calculatorDisplay == nil)
        #expect(store.totalText == "")
    }

    @Test("Opening an expression on a split bill invalidates the captures, like any total edit")
    func openingInvalidatesCaptures() {
        let store = makeStore(total: "150")
        store.setSplit(true)
        store.setPeopleCount(2)
        store.select(.person(0))
        tap(store, "75")
        store.select(.total)
        store.applyCalculatorOperation(.add)
        #expect(store.settledPeople.isEmpty)
        #expect(store.personTexts.isEmpty)
    }
}
