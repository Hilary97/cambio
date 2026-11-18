import Testing
@testable import CambioCore

@MainActor
@Suite("Keypad and screen state")
struct CambioStoreTests {
    @Test("The keypad starts on the total and appends digits there")
    func typesIntoTotal() {
        let store = CambioStore()
        store.appendDigit("5")
        store.appendDigit("0")
        store.appendDigit("0")
        #expect(store.totalText == "500")
        #expect(store.totalCents == 50_000)
        #expect(store.displayText(for: .total) == "500")
    }

    @Test("The decimal separator on an empty field writes 0. and only once")
    func decimalSeparator() {
        let store = CambioStore()
        store.appendDecimalSeparator()
        #expect(store.totalText == "0.")
        store.appendDigit("5")
        store.appendDecimalSeparator()
        #expect(store.totalText == "0.5", "a second separator is ignored")
    }

    @Test("The fraction stops at two digits")
    func fractionLimit() {
        let store = CambioStore()
        for token in ["1", "0", ".", "5", "0", "9"] {
            if token == "." {
                store.appendDecimalSeparator()
            } else {
                store.appendDigit(Character(token))
            }
        }
        #expect(store.totalText == "10.50", "the third fraction digit is refused")
    }

    @Test("Twelve digits are the most the keypad accepts")
    func digitLimit() {
        let store = CambioStore()
        for digit in "1234567890123" { store.appendDigit(digit) }
        #expect(store.totalText == "123456789012")
    }

    @Test("Backspace removes one character and Borrar todo clears the field")
    func deleting() {
        let store = CambioStore()
        for digit in "500" { store.appendDigit(digit) }
        store.deleteLastDigit()
        #expect(store.totalText == "50")
        store.clearCurrentField()
        #expect(store.totalText == "")
    }

    @Test("Tapping another card moves the keypad without touching the value")
    func retargeting() {
        let store = CambioStore()
        store.appendDigit("5")
        store.select(.received)
        store.appendDigit("9")
        #expect(store.totalText == "5")
        #expect(store.receivedText == "9")
    }

    @Test("Exacto writes the total as the cash received")
    func exacto() {
        let store = CambioStore()
        store.setTotalText("1350")
        store.fillExactCash()
        #expect(store.receivedText == "1350.00")
        #expect(store.target == .received)
        #expect(store.paymentStatus == .ready(change: .none))
    }

    @Test("Exacto does nothing without a readable total")
    func exactoWithoutTotal() {
        let store = CambioStore()
        store.fillExactCash()
        #expect(store.receivedText == "")
        #expect(store.target == .total)
    }

    @Test("A quick cash round replaces the received amount")
    func quickCash() {
        let store = CambioStore()
        store.setTotalText("1350")
        store.applyQuickCash(140_000)
        #expect(store.receivedText == "1400.00")
        store.applyQuickCash(200_000)
        #expect(store.receivedText == "2000.00", "the round replaces, it does not add")
    }

    @Test("On a split bill the quick cash rounds follow the person's share, not the total")
    func quickCashOnSplitFollowsShare() {
        let store = CambioStore()
        store.setTotalText("1400")
        store.setSplit(true)
        store.setPeopleCount(2)
        #expect(store.shares == [70_000, 70_000])
        #expect(store.quickCashOptions == Money.quickCashOptions(totalCents: 70_000))
        #expect(store.quickCashOptions != Money.quickCashOptions(totalCents: 140_000),
                "the total's rounds would be four times the cash each person hands over")
    }

    @Test("On a split bill a quick cash round writes the person under edit and points the keypad there")
    func quickCashOnSplitWritesPerson() {
        let store = CambioStore()
        store.setTotalText("1400")
        store.setSplit(true)
        store.setPeopleCount(2)
        store.applyQuickCash(75_000)
        #expect(store.personTexts[0] == "750.00")
        #expect(store.target == .person(0))
        #expect(store.receivedText == "", "the simple-mode field stays untouched")
    }

    @Test("Exacto on a split bill charges the person's own share")
    func exactoOnSplitFillsShare() {
        let store = CambioStore()
        store.setTotalText("1400")
        store.setSplit(true)
        store.setPeopleCount(2)
        store.fillExactCash()
        #expect(store.personTexts[0] == "700.00")
        #expect(store.target == .person(0))
        #expect(store.exactCashValue == "700.00")
    }

    @Test("A charged row keeps its amount: the rounds move to the next pending person")
    func quickCashFollowsPendingPerson() {
        let store = CambioStore()
        store.setTotalText("1400")
        store.setSplit(true)
        store.setPeopleCount(2)
        store.applyQuickCash(70_000)
        store.charge(person: 0)
        #expect(store.target == .person(1))

        store.applyQuickCash(100_000)
        #expect(store.personTexts[0] == "700.00", "the charged row is not touched")
        #expect(store.personTexts[1] == "1000.00")
    }

    @Test("Editing the total invalidates every capture")
    func totalEditInvalidates() {
        let store = CambioStore()
        store.setTotalText("800")
        store.setSplit(true)
        store.setPeopleCount(2)
        store.setPersonText("400", at: 0)
        store.charge(person: 0)
        #expect(store.settledPeople == [0])

        store.setTotalText("1000")
        #expect(store.personTexts.isEmpty)
        #expect(store.settledPeople.isEmpty)
        #expect(store.splitSummary.settledCount == 0)
    }

    @Test("Changing the number of people invalidates every capture")
    func peopleEditInvalidates() {
        let store = CambioStore()
        store.setTotalText("800")
        store.setSplit(true)
        store.setPersonText("400", at: 0)
        store.setPeopleCount(2)
        #expect(store.personTexts.isEmpty)
        #expect(store.shares == [40_000, 40_000])
    }

    @Test("Cobrar locks the row and moves the keypad to the next person")
    func chargingMovesForward() {
        let store = CambioStore()
        store.setTotalText("1000")
        store.setSplit(true)
        store.setPeopleCount(2)
        store.setPersonText("500", at: 0)
        store.setPersonText("500", at: 1)

        store.charge(person: 0)
        #expect(store.settledPeople == [0])
        #expect(store.target == .person(1))
        #expect(store.splitSummary.settledCount == 1)
        #expect(store.splitSummary.changeCents == 0)

        store.charge(person: 1)
        #expect(store.settledPeople == [0, 1])
        #expect(store.target == .total, "no pending person is left")
        #expect(store.splitSummary.settledCount == 2)
    }

    @Test("Cobrar is refused while the person has not covered the share")
    func chargeNeedsCoverage() {
        let store = CambioStore()
        store.setTotalText("1000")
        store.setSplit(true)
        store.setPeopleCount(2)
        store.setPersonText("100", at: 0)
        store.charge(person: 0)
        #expect(store.settledPeople.isEmpty)
    }

    @Test("A locked row ignores edits and cannot be re-targeted")
    func lockedRow() {
        let store = CambioStore()
        store.setTotalText("1000")
        store.setSplit(true)
        store.setPeopleCount(2)
        store.setPersonText("500", at: 0)
        #expect(store.isLocked(0) == false)

        store.charge(person: 0)
        #expect(store.isLocked(0))
        store.setPersonText("999", at: 0)
        #expect(store.personTexts[0] == "500")

        store.select(.person(1))
        store.select(.person(0))
        #expect(store.target == .person(1), "the locked row is not re-targeted")
    }

    @Test("Deshacer reopens the row and points the keypad back at it")
    func undoReopens() {
        let store = CambioStore()
        store.setTotalText("1000")
        store.setSplit(true)
        store.setPeopleCount(2)
        store.setPersonText("500", at: 0)
        store.charge(person: 0)

        store.undo(person: 0)
        #expect(store.settledPeople.isEmpty)
        #expect(store.target == .person(0))
        #expect(store.isLocked(0) == false)
        #expect(store.personTexts[0] == "500", "the amount survives")
    }

    @Test("The number of people stays inside one and fifty")
    func peopleBounds() {
        let store = CambioStore()
        store.decrementPeople()
        #expect(store.peopleCount == 1)
        store.setPeopleCount(50)
        store.incrementPeople()
        #expect(store.peopleCount == 50)
        store.setPeopleCount(-3)
        #expect(store.peopleCount == 1)
    }

    @Test("Splitting points the keypad at a person and coming back points at the cash")
    func splitToggle() {
        let store = CambioStore()
        store.setSplit(true)
        #expect(store.target == .person(0))
        store.setSplit(false)
        #expect(store.target == .received)
    }

    @Test("The person under edit is the keypad target, else the first pending person")
    func personUnderEdit() {
        let store = CambioStore()
        store.setTotalText("1000")
        store.setSplit(true)
        store.setPeopleCount(2)
        #expect(store.personUnderEdit == 0)

        store.select(.person(1))
        #expect(store.personUnderEdit == 1)

        store.setPersonText("500", at: 0)
        store.charge(person: 0)
        #expect(store.personUnderEdit == 1)
    }

    @Test("Nueva operación keeps the split configuration and clears the amounts")
    func resetOperation() {
        let store = CambioStore()
        store.setTotalText("800")
        store.setSplit(true)
        store.setPeopleCount(2)
        store.setPersonText("400", at: 0)
        store.setReceivedText("900")

        store.resetOperation()
        #expect(store.totalText == "")
        #expect(store.receivedText == "")
        #expect(store.personTexts.isEmpty)
        #expect(store.settledPeople.isEmpty)
        #expect(store.target == .total)
        #expect(store.isSplit, "the split stays on")
        #expect(store.peopleCount == 2, "the count stays")
    }

    @Test("Quick cash options follow the total the keypad is writing")
    func quickCashOptionsFollowTotal() {
        let store = CambioStore()
        #expect(store.quickCashOptions.isEmpty)
        store.setTotalText("1350")
        #expect(store.quickCashOptions == [140_000, 150_000, 200_000])
        #expect(store.exactCashValue == "1350.00")
    }

    @Test("Only unreadable text is flagged for the red border")
    func unreadableFlag() {
        let store = CambioStore()
        #expect(store.isUnreadable(.total) == false)
        store.setTotalText("   ")
        #expect(store.isUnreadable(.total) == false, "blank is not an error")
        store.setTotalText("abc")
        #expect(store.isUnreadable(.total))
    }
}
