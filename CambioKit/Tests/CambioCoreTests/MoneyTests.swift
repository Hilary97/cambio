import Testing
@testable import CambioCore

@Suite("Money parsing and formatting")
struct MoneyTests {
    @Test("Every accepted written form becomes centavos")
    func acceptedForms() {
        let cases: [(input: String, expected: Int, reason: String)] = [
            ("1500", 150_000, "plain pesos"),
            (" $ 1,500 ", 150_000, "spaces and symbol are ignored"),
            ("1,500", 150_000, "grouped thousands"),
            ("1,234,567", 123_456_700, "two groups"),
            ("1500.5", 150_050, "one decimal digit"),
            ("1,500.50", 150_050, "grouped with decimals"),
            ("1,234,567.89", 123_456_789, "grouped with both separators"),
            ("1.500", 150_000, "lone separator with three digits groups thousands"),
            ("1,50", 150, "lone separator with two digits is decimal"),
            ("0.05", 5, "five centavos"),
            ("0.", 0, "trailing separator"),
            ("1500.", 150_000, "trailing separator after pesos"),
            ("12,5,", 1_250, "double trailing separator")
        ]
        for testCase in cases {
            #expect(
                Money.parseAmount(testCase.input) == testCase.expected,
                "parseAmount(\(testCase.input)): \(testCase.reason)"
            )
        }
    }

    @Test("Unreadable text is rejected instead of guessed")
    func rejectedForms() {
        for input in ["", "   ", "abc", "-100", "1.2345", "1,,500", "12,3456", ".", "10 000.5.5"] {
            #expect(Money.parseAmount(input) == nil, "parseAmount(\(input)) must be nil")
        }
    }

    @Test("The whole part is limited to twelve significant digits")
    func wholeDigitLimit() {
        #expect(Money.parseAmount("123456789012") == 12_345_678_901_200)
        #expect(Money.parseAmount("1234567890123") == nil)
        #expect(Money.parseAmount("0000000000001") == 100, "leading zeros do not count")
    }

    @Test("Formatting keeps the symbol, the grouping and two decimals")
    func formatting() {
        #expect(Money.formatCents(0) == "$0.00")
        #expect(Money.formatCents(150_000) == "$1,500.00")
        #expect(Money.formatCents(150_050) == "$1,500.50")
        #expect(Money.formatCents(5) == "$0.05")
        #expect(Money.formatCents(123_456_789) == "$1,234,567.89")
        #expect(Money.formatCents(-150_000) == "-$1,500.00", "the sign goes before the symbol")
    }

    @Test("The editing value carries no symbol and no grouping")
    func editingValue() {
        #expect(Money.toInputValue(150_000) == "1500.00")
        #expect(Money.toInputValue(5) == "0.05")
        #expect(Money.toInputValue(0) == "0.00")
    }

    @Test("Rounds go up to the next multiple and a non-positive step is a no-op")
    func rounds() {
        #expect(Money.nextMultiple(of: 80_000, step: 10_000) == 80_000)
        #expect(Money.nextMultiple(of: 135_000, step: 10_000) == 140_000)
        #expect(Money.nextMultiple(of: 135_000, step: 0) == 135_000)
    }

    @Test("The change rounds down to the whole peso, and the cents stay in the store")
    func roundDownToPeso() {
        #expect(Money.roundDownToPeso(0) == 0)
        #expect(Money.roundDownToPeso(49) == 0)
        #expect(Money.roundDownToPeso(50) == 0, "half a peso never rounds up for the customer")
        #expect(Money.roundDownToPeso(99) == 0)
        #expect(Money.roundDownToPeso(100) == 100, "a whole peso is already round")
        #expect(Money.roundDownToPeso(12_340) == 12_300)
        #expect(Money.roundDownToPeso(12_399) == 12_300)
        #expect(Money.roundDownToPeso(12_400) == 12_400)
        #expect(Money.roundDownToPeso(-150) == -200, "a negative amount floors away from zero")
        #expect(Money.roundDownToPeso(-100) == -100, "a whole peso is already round, either sign")
    }

    @Test("Quick cash offers only rounds strictly above the total")
    func quickCash() {
        #expect(Money.quickCashOptions(totalCents: 135_000) == [140_000, 150_000, 200_000])
        #expect(Money.quickCashOptions(totalCents: 80_000) == [100_000])
        #expect(Money.quickCashOptions(totalCents: 0) == [])
        #expect(Money.quickCashOptions(totalCents: -100) == [])
    }
}
