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
        #expect(result == ChangeResult(changeCents: 0, shortfallCents: 0, rows: [], roundingCents: 0))
    }

    @Test("Six hundred fifty pesos come back as one note of each size")
    func sixHundredFifty() {
        let result = computeChange(totalCents: 135_000, receivedCents: 200_000)
        #expect(result.changeCents == 65_000)
        #expect(result.shortfallCents == 0)
        #expect(result.roundingCents == 0)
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
        #expect(result.roundingCents == 0)
    }

    @Test("Fifty centavos of change stay in the store, not in a peso coin")
    func fiftyCentavos() {
        let result = computeChange(totalCents: 100_000, receivedCents: 100_050)
        #expect(result.changeCents == 0)
        #expect(result.rows == [])
        #expect(result.roundingCents == -50, "the cents left behind stay in the store")
        #expect(result.exactChangeCents == 50, "the arithmetic still says fifty centavos")
    }

    @Test("Change below fifty centavos rounds away and says so")
    func roundingAway() {
        let result = computeChange(totalCents: 100_000, receivedCents: 100_003)
        #expect(result.changeCents == 0)
        #expect(result.rows == [])
        #expect(result.roundingCents == -3)
        #expect(result.exactChangeCents == 3)
    }

    @Test("Nothing is ever rounded up: the store keeps the cents")
    func roundsDownToPeso() {
        #expect(computeChange(totalCents: 100_000, receivedCents: 123_440).changeCents == 23_400)
        #expect(computeChange(totalCents: 100_000, receivedCents: 123_460).changeCents == 23_400,
                "a centavo over the peso used to round up to $235.00")
        #expect(computeChange(totalCents: 100_000, receivedCents: 123_499).changeCents == 23_400)
        #expect(computeChange(totalCents: 100_000, receivedCents: 123_500).changeCents == 23_500)
        #expect(computeChange(totalCents: 100_000, receivedCents: 100_090).roundingCents == -90)
    }

    @Test("The breakdown never asks for a coin smaller than a peso")
    func noSubPesoPieces() {
        let result = computeChange(totalCents: 100_000, receivedCents: 123_440)
        #expect(result.changeCents == 23_400)
        #expect(result.rows.allSatisfy { $0.cents >= 100 }, "no fifty, twenty, ten or five centavo coin")
        #expect(result.rows.reduce(0) { $0 + $1.cents * $1.count } == 23_400)
    }

    @Test("What the customer still owes is never rounded")
    func shortfallIsExact() {
        let result = computeChange(totalCents: 200_000, receivedCents: 100_030)
        #expect(result.shortfallCents == 99_970, "asking for less than owed would lose money")
        #expect(result.changeCents == 0)
    }

    @Test("A short payment reports what is missing instead of a negative change")
    func shortPayment() {
        let result = computeChange(totalCents: 100_000, receivedCents: 40_000)
        #expect(result.changeCents == 0)
        #expect(result.shortfallCents == 60_000)
        #expect(result.rows == [])
        #expect(result.roundingCents == 0)
    }

    @Test("The rows always add up to the change, and the change is whole pesos")
    func breakdownInvariant() {
        for change in [1, 49, 50, 99, 100, 1_250, 3_333, 45_678, 999_999] {
            let result = computeChange(totalCents: 0, receivedCents: change)
            let handed = result.rows.reduce(0) { $0 + $1.cents * $1.count }
            #expect(handed == result.changeCents, "change \(change)")
            #expect(result.changeCents % 100 == 0, "whole pesos only, change \(change)")
            #expect(result.roundingCents <= 0 && result.roundingCents > -100,
                    "never rounds up, and never moves a whole peso")
        }
    }

    @Test("A change with nothing to hand over still discloses the rounding")
    func disclosureSurvivesAnEmptyLadder() {
        let rounded = computeChange(totalCents: 100_000, receivedCents: 100_090)
        #expect(rounded.rows.isEmpty)
        #expect(rounded.hasDisclosure, "the cents went to the store, and the panel has to say so")

        #expect(computeChange(totalCents: 100_000, receivedCents: 100_005).hasDisclosure)
        #expect(!computeChange(totalCents: 100_000, receivedCents: 100_000).hasDisclosure,
                "an exact payment has nothing to disclose")
        #expect(computeChange(totalCents: 100_000, receivedCents: 123_400).hasDisclosure)
    }

    @Test("Negative amounts return the empty result")
    func negativeAmounts() {
        #expect(computeChange(totalCents: -1, receivedCents: 100) == .none)
        #expect(computeChange(totalCents: 100, receivedCents: -1) == .none)
    }
}
