import Testing

@testable import CambioCore

/// `Money.maxCents` stopped being a literal and became derived from `maxWholeDigits`, because the
/// same number has to exist on a 32-bit watch. These pin the 64-bit value so the derivation can
/// never quietly move the ceiling the phone already relied on.
@Suite("Money ceiling")
struct MoneyCeilingTests {
    @Test("The derived ceiling is the number the old literal held")
    func derivedCeilingIsTheOldLiteral() {
        // The 12-digit rule belongs to a 64-bit Int; arm64_32 has its own, smaller one.
        #expect(MemoryLayout<Int>.size == 8, "this pins the 64-bit ceiling")
        #expect(Money.maxWholeDigits == 12)
        #expect(Money.maxCents == 99_999_999_999_999)
        #expect(Calculator.maxCents == Money.maxCents)
        #expect(Money.parseAmount("999999999999.99") == 99_999_999_999_999)
    }

    @Test("Thirteen whole digits are refused, twelve are not")
    func twelveDigitsIsTheBoundary() {
        #expect(Money.parseAmount("999999999999") == 99_999_999_999_900)
        #expect(Money.parseAmount("1000000000000") == nil)
        #expect(Money.parseAmount("1000000000000.99") == nil)
        #expect(Money.parseAmount("000000000000999999999999.99") == 99_999_999_999_999)
        #expect(Money.editableInput(Money.maxCents) == "999999999999.99")
    }
}
