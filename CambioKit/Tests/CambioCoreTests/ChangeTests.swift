import Testing
@testable import CambioCore

@Suite("Denomination ladder and change breakdown")
struct ChangeTests {
    @Test("The ladder descends with the twenty peso note before the coin")
    func ladderOrder() {
        #expect(
            mxnDenominations.filter { $0.kind == .billete }.map(\.cents)
                == [100_000, 50_000, 20_000, 10_000, 5_000, 2_000]
        )
        #expect(
            mxnDenominations.filter { $0.kind == .moneda }.map(\.cents)
                == [2_000, 1_000, 500, 200, 100, 50, 20, 10, 5]
        )
        #expect(mxnDenominations.count == 15)
    }

    @Test("Denomination labels use the currency format")
    func labels() {
        #expect(denominationLabel(Denomination(cents: 100_000, kind: .billete)) == "$1,000.00")
        #expect(denominationLabel(Denomination(cents: 50, kind: .moneda)) == "$0.50")
    }

    @Test("An exact payment has no change and no rows")
    func exactPayment() {
        let result = computeChange(totalCents: 150_000, receivedCents: 150_000)
        #expect(result == ChangeResult(changeCents: 0, shortfallCents: 0, rows: [], remainderCents: 0))
    }

    @Test("Six hundred fifty pesos come back as one note of each size")
    func sixHundredFifty() {
        let result = computeChange(totalCents: 135_000, receivedCents: 200_000)
        #expect(result.changeCents == 65_000)
        #expect(result.shortfallCents == 0)
        #expect(result.remainderCents == 0)
        #expect(
            result.rows
                == [
                    ChangeRow(cents: 50_000, count: 1),
                    ChangeRow(cents: 10_000, count: 1),
                    ChangeRow(cents: 5_000, count: 1)
                ]
        )
    }

    @Test("Greedy repeats the largest note")
    func repeatedNote() {
        let result = computeChange(totalCents: 200_000, receivedCents: 500_000)
        #expect(result.rows == [ChangeRow(cents: 100_000, count: 3)])
    }

    @Test("A single twenty peso coin covers a zero total")
    func twentyPesoCoin() {
        let result = computeChange(totalCents: 0, receivedCents: 2_000)
        #expect(result.rows == [ChangeRow(cents: 2_000, count: 1)])
        #expect(result.remainderCents == 0)
    }

    @Test("The fifty centavo coin is the only piece for fifty centavos")
    func fiftyCentavos() {
        let result = computeChange(totalCents: 100_000, receivedCents: 100_050)
        #expect(result.changeCents == 50)
        #expect(result.rows == [ChangeRow(cents: 50, count: 1)])
    }

    @Test("Change below the smallest coin becomes a remainder")
    func remainderBelowSmallestCoin() {
        let result = computeChange(totalCents: 100_000, receivedCents: 100_003)
        #expect(result.changeCents == 3)
        #expect(result.rows == [])
        #expect(result.remainderCents == 3)
    }

    @Test("A short payment reports what is missing instead of a negative change")
    func shortPayment() {
        let result = computeChange(totalCents: 100_000, receivedCents: 40_000)
        #expect(result.changeCents == 0)
        #expect(result.shortfallCents == 60_000)
        #expect(result.rows == [])
        #expect(result.remainderCents == 0)
    }

    @Test("Rows plus remainder always equal the change")
    func breakdownInvariant() {
        for change in [1, 99, 100, 1_250, 3_333, 45_678, 999_999] {
            let result = computeChange(totalCents: 0, receivedCents: change)
            let handed = result.rows.reduce(0) { $0 + $1.cents * $1.count }
            #expect(handed + result.remainderCents == result.changeCents, "change \(change)")
            #expect(result.remainderCents >= 0)
            #expect(result.remainderCents < 5)
        }
    }

    @Test("Negative amounts return the empty result")
    func negativeAmounts() {
        #expect(computeChange(totalCents: -1, receivedCents: 100) == .none)
        #expect(computeChange(totalCents: 100, receivedCents: -1) == .none)
    }
}
