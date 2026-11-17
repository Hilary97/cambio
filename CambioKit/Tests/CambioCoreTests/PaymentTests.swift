import Testing
@testable import CambioCore

@Suite("Payment status shared by every readout")
struct PaymentTests {
    @Test("Blank fields wait instead of complaining")
    func blankWaits() {
        #expect(describePayment(totalInput: "", receivedInput: "") == .waiting)
        #expect(describePayment(totalInput: "   ", receivedInput: "") == .waiting)
    }

    @Test("Unreadable text is invalid even when the other field is blank")
    func unreadableIsInvalid() {
        #expect(describePayment(totalInput: "abc", receivedInput: "") == .invalid)
        #expect(describePayment(totalInput: "1500", receivedInput: "1.2345") == .invalid)
    }

    @Test("A short payment carries the missing amount")
    func shortCarriesMissing() {
        #expect(describePayment(totalInput: "1000", receivedInput: "400") == .short(missingCents: 60_000))
    }

    @Test("Ready carries the change and includes the exact payment")
    func readyCarriesChange() {
        let paid = describePayment(totalInput: "1350", receivedInput: "2000")
        #expect(paid.change?.changeCents == 65_000)
        #expect(
            paid.change?.rows
                == [
                    ChangeRow(cents: 50_000, count: 1),
                    ChangeRow(cents: 10_000, count: 1),
                    ChangeRow(cents: 5_000, count: 1)
                ]
        )
        #expect(describePayment(totalInput: "250", receivedInput: "250") == .ready(change: .none))
    }

    @Test("A person who paid nothing is empty, not invalid")
    func emptyPerson() {
        #expect(describePersonPayment(shareCents: 33_334, receivedInput: "") == .empty)
        #expect(describePersonPayment(shareCents: 33_334, receivedInput: "   ") == .empty)
    }

    @Test("A person with unreadable text is invalid")
    func invalidPerson() {
        #expect(describePersonPayment(shareCents: 33_334, receivedInput: "abc") == .invalid)
    }

    @Test("A person short payment carries the missing amount")
    func shortPerson() {
        #expect(
            describePersonPayment(shareCents: 40_000, receivedInput: "100")
                == .short(missingCents: 30_000)
        )
    }

    @Test("A person change is broken down for that person")
    func personBreakdown() {
        let status = describePersonPayment(shareCents: 40_000, receivedInput: "500")
        #expect(status.change?.changeCents == 10_000)
        #expect(status.change?.rows == [ChangeRow(cents: 10_000, count: 1)])
    }

    @Test("The summary counts every person and only hands out settled change")
    func summary() {
        let lines = [
            SplitLine(settled: true, status: describePersonPayment(shareCents: 40_000, receivedInput: "500")),
            SplitLine(settled: false, status: describePersonPayment(shareCents: 40_000, receivedInput: "500")),
            SplitLine(settled: true, status: describePersonPayment(shareCents: 40_000, receivedInput: "400"))
        ]
        let summary = summarizeSplit(lines)
        #expect(summary.count == 3)
        #expect(summary.settledCount == 2, "an exact payment still counts as settled")
        #expect(summary.changeCents == 10_000)
    }

    @Test("A settled row without a readable payment is not counted")
    func settledWithoutPayment() {
        let lines = [SplitLine(settled: true, status: .empty)]
        #expect(summarizeSplit(lines) == SplitSummary(count: 1, settledCount: 0, changeCents: 0))
    }
}
