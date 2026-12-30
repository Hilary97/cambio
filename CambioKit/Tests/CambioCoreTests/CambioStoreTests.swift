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

    @Test("A typed amount reads with its thousands grouped")
    func groupedInput() {
        #expect(Money.groupedInput("999") == "999")
        #expect(Money.groupedInput("1000") == "1,000")
        #expect(Money.groupedInput("1500") == "1,500")
        #expect(Money.groupedInput("15000") == "15,000")
        #expect(Money.groupedInput("1234567") == "1,234,567")
    }

    @Test("Grouping keeps the separator and the fraction as typed")
    func groupedInputKeepsFraction() {
        #expect(Money.groupedInput("1500.00") == "1,500.00")
        #expect(Money.groupedInput("1500.5") == "1,500.5")
        #expect(Money.groupedInput("1500.") == "1,500.")
        #expect(Money.groupedInput("0.") == "0.")
        #expect(Money.groupedInput("") == "")
    }

    @Test("Grouping leaves text it does not own alone")
    func groupedInputLeavesForeignText() {
        #expect(Money.groupedInput("1,234.50") == "1,234.50", "already carries its own grouping")
        #expect(Money.groupedInput("12,5,") == "12,5,")
        #expect(Money.groupedInput("abc") == "abc")
    }

    @Test("Grouping never changes the amount it reads as")
    func groupedInputPreservesValue() {
        for typed in ["1000", "1500", "15000", "1234567", "1500.00", "1500.5"] {
            #expect(Money.parseAmount(Money.groupedInput(typed)) == Money.parseAmount(typed),
                    "\(typed) must parse the same before and after grouping")
        }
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

    @Test("The 00 key writes two zeros through the same limits as two taps")
    func doubleZero() {
        let store = CambioStore()
        store.setTotalText("15")
        store.appendDoubleZero()
        #expect(store.totalText == "1500")

        store.clearCurrentField()
        store.appendDoubleZero()
        #expect(store.totalText == "00", "two taps on an empty field write two zeros")

        store.setTotalText("1.5")
        store.appendDoubleZero()
        #expect(store.totalText == "1.50", "the fraction stops at two digits")

        store.setTotalText("123456789012")
        store.appendDoubleZero()
        #expect(store.totalText == "123456789012", "twelve digits are still the most")
    }

    @Test("The 00 key cannot write into a charged row")
    func doubleZeroOnLockedRow() {
        let store = CambioStore()
        store.setTotalText("1400")
        store.setSplit(true)
        store.setPeopleCount(2)
        store.setPersonText("700", at: 0)
        store.charge(person: 0)

        store.appendDoubleZero()
        #expect(store.personTexts[0] == "700", "a charged row keeps its amount")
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

    @Test("The fixed bills add onto the cash received")
    func fixedBillsAdd() {
        let store = CambioStore()
        store.addCash(50_000)
        #expect(store.receivedText == "500.00")
        store.addCash(50_000)
        #expect(store.receivedText == "1000.00", "a fixed bill adds, it does not replace")
        #expect(store.target == .received, "the keypad lands on the cash it just grew")

        store.setReceivedText("abc")
        store.addCash(50_000)
        #expect(store.receivedText == "500.00", "unreadable text is dropped, not added to")
    }

    @Test("A fixed bill never writes a person's share, only the cash received")
    func fixedBillsIgnoreSplit() {
        let store = CambioStore()
        store.setTotalText("1400")
        store.setSplit(true)
        store.setPeopleCount(2)

        store.addCash(50_000)
        #expect(store.personTexts[0] == nil, "each person pays their own share")
        #expect(store.receivedText == "500.00")
    }

    @Test("The montos card shows the two nearest rounds, so the breakdown stays on screen")
    func quickCashChipsAreTheTwoNearest() {
        let store = CambioStore()
        store.setTotalText("1350")
        #expect(store.quickCashOptions == [140_000, 150_000, 200_000], "the domain still knows every round")
        #expect(store.quickCashChips == [140_000, 150_000])
        #expect(store.quickCashChips == Array(store.quickCashOptions.prefix(2)))

        store.setTotalText("800")
        #expect(store.quickCashChips == [100_000], "one round is one chip")

        store.setTotalText("")
        #expect(store.quickCashChips.isEmpty)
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

    @Test("Cobrar from the keypad charges the person under edit and moves on")
    func chargeCurrentPerson() {
        let store = CambioStore()
        store.setTotalText("1400")
        store.setSplit(true)
        store.setPeopleCount(2)
        store.setPersonText("700", at: 0)

        store.chargeCurrentPerson()
        #expect(store.settledPeople == [0])
        #expect(store.target == .person(1), "the keypad lands on the next account")

        store.setPersonText("750", at: 1)
        store.chargeCurrentPerson()
        #expect(store.settledPeople == [0, 1])
        #expect(store.splitSummary.settledCount == 2)
    }

    @Test("Cobrar from the keypad refuses a person who has not covered the share")
    func chargeCurrentPersonNeedsCoverage() {
        let store = CambioStore()
        store.setTotalText("1400")
        store.setSplit(true)
        store.setPeopleCount(2)

        store.chargeCurrentPerson()
        #expect(store.settledPeople.isEmpty, "nobody is marked paid without cash")

        store.setPersonText("500", at: 0)
        store.chargeCurrentPerson()
        #expect(store.settledPeople.isEmpty, "a short person is not charged")
    }

    @Test("Charging out of order hands the keypad to the pending account, never to the total")
    func chargingOutOfOrderWraps() {
        let store = CambioStore()
        store.setTotalText("1400")
        store.setSplit(true)
        store.setPeopleCount(2)
        store.setPersonText("800", at: 1)

        store.charge(person: 1)
        #expect(store.target == .person(0), "person 1 is charged, person 0 is still pending")

        store.appendDigit("7")
        #expect(store.personTexts[0] == "7")
        #expect(store.settledPeople == [1], "typing must not clear the row that was just charged")
        #expect(store.totalText == "1400", "the total was not being edited")
    }

    @Test("Charging the last pending account leaves the keypad off the total")
    func chargingLastPendingStaysPut() {
        let store = CambioStore()
        store.setTotalText("500")
        store.setSplit(true)
        store.setPeopleCount(1)
        store.setPersonText("500", at: 0)

        store.charge(person: 0)
        #expect(store.target == .person(0), "nobody is pending, so the keypad stays on the row")

        store.appendDigit("9")
        #expect(store.totalText == "500", "a digit must never land in the total")
        #expect(store.settledPeople == [0])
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
        #expect(store.target == .person(1), "nobody is pending, and the total is never the fallback")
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

    @Test("Nueva operación clears the amounts and goes back to one person")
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
        #expect(!store.isSplit, "the next sale is not split by accident")
        #expect(store.peopleCount == Split.minPeople)
    }

    @Test("Nueva operación keeps what it cleared for exactly one undo")
    func resetUndoRestores() {
        let store = CambioStore()
        store.setTotalText("1400")
        store.setSplit(true)
        store.setPeopleCount(2)
        store.setPersonText("700", at: 0)
        store.charge(person: 0)

        store.resetOperation()
        #expect(store.totalText == "")
        #expect(store.lastReset != nil)

        store.undoReset()
        #expect(store.totalText == "1400")
        #expect(store.isSplit)
        #expect(store.peopleCount == 2)
        #expect(store.personTexts[0] == "700")
        #expect(store.settledPeople == [0])
        #expect(store.lastReset == nil, "the undo is good exactly once")

        store.undoReset()
        #expect(store.totalText == "1400", "a second undo changes nothing")
    }

    @Test("Typing after Nueva operación throws the undo away")
    func resetUndoIsDiscardedByTyping() {
        let store = CambioStore()
        store.setTotalText("500")
        store.resetOperation()

        store.appendDigit("2")
        #expect(store.lastReset == nil, "undoing now would throw away what was just typed")

        store.undoReset()
        #expect(store.totalText == "2", "the new operation survives")
    }

    @Test("Changing the split configuration throws the undo away too")
    func resetUndoIsDiscardedByConfiguration() {
        let store = CambioStore()
        store.setTotalText("500")
        store.resetOperation()

        store.setPeopleCount(4)
        #expect(store.lastReset == nil)
        #expect(store.peopleCount == 4)
    }

    @Test("The undo window closes on its own")
    func resetUndoWindowCloses() {
        let store = CambioStore()
        store.setTotalText("500")
        store.resetOperation()

        store.dismissResetUndo()
        #expect(store.lastReset == nil)

        store.undoReset()
        #expect(store.totalText == "", "five seconds later the cleared operation stays cleared")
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

    @Test("A share is read by index, and a row that does not exist has none")
    func shareAtIsTotal() {
        let store = CambioStore()
        store.setTotalText("1000")
        store.setSplit(true)
        store.setPeopleCount(3)
        #expect(store.share(at: 0) == 33_334)
        #expect(store.share(at: 2) == 33_333)
        #expect(store.share(at: 3) == nil, "there is no fourth person")
        #expect(store.share(at: -1) == nil)
    }

    @Test("Nueva operación leaves no row to draw instead of a stale index")
    func resetOperationLeavesNoStaleShares() {
        let store = CambioStore()
        store.setTotalText("1000")
        store.setSplit(true)
        store.setPeopleCount(3)
        store.setPersonText("500", at: 0)
        store.charge(person: 0)
        store.resetOperation()
        #expect(store.shares.isEmpty)
        #expect(store.share(at: 2) == nil, "SwiftUI still asks for the row it is removing")
        #expect(store.personStatus(2) == .empty)
    }

    @Test("Removing people leaves the rows that are gone without a share")
    func fewerPeopleLeaveNoStaleShares() {
        let store = CambioStore()
        store.setTotalText("1000")
        store.setSplit(true)
        store.setPeopleCount(3)
        store.setPeopleCount(1)
        #expect(store.share(at: 0) == 100_000)
        #expect(store.share(at: 2) == nil)
    }

    @Test("Clearing the total leaves no stale share either")
    func clearingTotalLeavesNoStaleShares() {
        let store = CambioStore()
        store.setTotalText("1000")
        store.setSplit(true)
        store.setPeopleCount(2)
        store.setTotalText("")
        #expect(store.share(at: 0) == nil)
        #expect(store.shares.isEmpty)
    }
}
