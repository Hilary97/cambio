import Testing
@testable import CambioCore

@Suite("Splitting the bill")
struct SplitTests {
    @Test("Clamping keeps the count between one and fifty")
    func clamping() {
        #expect(Split.clampPeopleCount(1) == 1)
        #expect(Split.clampPeopleCount(2) == 2)
        #expect(Split.clampPeopleCount(50) == 50)
        #expect(Split.clampPeopleCount(0) == 1)
        #expect(Split.clampPeopleCount(-4) == 1)
        #expect(Split.clampPeopleCount(51) == 50)
    }

    @Test("Clamping rounds and rejects non-finite counts")
    func clampingFromDoubles() {
        #expect(Split.clampPeopleCount(2.4) == 2)
        #expect(Split.clampPeopleCount(2.6) == 3)
        #expect(Split.clampPeopleCount(Double.nan) == 1)
        #expect(Split.clampPeopleCount(Double.infinity) == 1)
    }

    @Test("Clean divisions give equal shares")
    func cleanShares() {
        #expect(Split.splitEvenly(totalCents: 40_000, people: 2) == [20_000, 20_000])
        #expect(Split.splitEvenly(totalCents: 30_000, people: 3) == [10_000, 10_000, 10_000])
    }

    @Test("Leftover centavos go to the first people")
    func leftoverGoesFirst() {
        #expect(Split.splitEvenly(totalCents: 100_000, people: 3) == [33_334, 33_333, 33_333])
        #expect(Split.splitEvenly(totalCents: 5, people: 3) == [2, 2, 1])
    }

    @Test("A single person pays the whole bill")
    func singlePerson() {
        #expect(Split.splitEvenly(totalCents: 135_050, people: 1) == [135_050])
    }

    @Test("Shares always add up to the total")
    func sharesAddUp() {
        let cases: [(total: Int, people: Int)] = [
            (0, 4), (1, 3), (99_999, 7), (135_050, 6), (2_000_000, 50)
        ]
        for testCase in cases {
            let shares = Split.splitEvenly(totalCents: testCase.total, people: testCase.people)
            #expect(shares.count == testCase.people, "people \(testCase.people)")
            #expect(
                shares.reduce(0, +) == testCase.total,
                "total \(testCase.total) split between \(testCase.people)"
            )
        }
    }

    @Test("Impossible splits return no shares")
    func impossibleSplits() {
        #expect(Split.splitEvenly(totalCents: 1_000, people: 0) == [])
        #expect(Split.splitEvenly(totalCents: 1_000, people: -2) == [])
        #expect(Split.splitEvenly(totalCents: -1_000, people: 2) == [])
    }
}
