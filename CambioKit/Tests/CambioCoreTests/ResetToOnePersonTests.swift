import Testing
@testable import CambioCore

@MainActor
@Suite("Nueva operación: one person, and one honest undo")
struct ResetToOnePersonTests {
    private func tap(_ store: CambioStore, _ text: String) {
        for character in text { store.appendDigit(character) }
    }

    /// 1000 between three; the first two are charged and the third has covered their share.
    private func chargedStore() -> CambioStore {
        let store = CambioStore()
        tap(store, "1000")
        store.focusCash()
        store.setSplitCount(3)
        for cash in ["500", "600"] {
            tap(store, cash)
            store.pressPrimaryKey()
        }
        tap(store, "400")
        store.pressPrimaryKey()
        return store
    }

    @Test("Nueva operación leaves the split and undo brings all of it back")
    func undoRestoresSplit() {
        let store = chargedStore()
        #expect(store.primaryKey == .newOperation)
        let target = store.target
        let lines = store.lines
        store.pressPrimaryKey()
        #expect(!store.isSplit)
        #expect(store.peopleCount == 1)
        #expect(store.splitCount == 1)
        #expect(store.target == .total)
        #expect(store.primaryKey == .receive(enabled: false))

        store.undoReset()
        #expect(store.isSplit)
        #expect(store.splitCount == 3)
        #expect(store.totalText == "1000")
        #expect(store.settledPeople == [0, 1, 2])
        #expect(store.lines == lines)
        #expect(store.target == target)
        #expect(store.primaryKey == .newOperation)
        #expect(store.lastReset == nil, "only one undo")
    }

    @Test("Undo restores a single bill with its cash and the field under edit")
    func undoRestoresSingleBill() {
        let store = CambioStore()
        tap(store, "368")
        store.focusCash()
        tap(store, "500")
        store.pressPrimaryKey()
        store.focusCash()
        #expect(store.lastReset != nil, "looking at the cash is not an edit")
        store.undoReset()
        #expect(store.totalText == "368")
        #expect(store.receivedText == "500")
        #expect(store.target == .received)
    }

    @Test("Every edit closes the undo", arguments: 0..<6)
    func editsDismissUndo(edit: Int) {
        let store = chargedStore()
        store.pressPrimaryKey()
        #expect(store.lastReset != nil)
        switch edit {
        case 0: store.appendDigit("5")
        case 1: store.appendDoubleZero()
        case 2: store.clearCurrentField()
        case 3: store.applyCalculatorOperation(.add)
        case 4: store.setSplitCount(2)
        default: store.addCash(5_000)
        }
        #expect(store.lastReset == nil)
        let total = store.totalText
        store.undoReset()
        #expect(store.totalText == total, "a closed undo does nothing")
    }

    @Test("The sale after a split one is a single bill")
    func nextSaleIsNotSplit() {
        let store = chargedStore()
        store.pressPrimaryKey()
        tap(store, "368")
        store.pressPrimaryKey()
        #expect(store.target == .received)
        tap(store, "500")
        #expect(store.currentStatus.change?.changeCents == 13_200)
        #expect(store.primaryKey == .newOperation)
    }

    @Test("Charging out of order moves to the next pending person, wrapping")
    func outOfOrder() {
        let store = CambioStore()
        store.setTotalText("900")
        store.setSplitCount(3)
        store.selectPerson(2)
        tap(store, "300")
        #expect(store.primaryKey == .charge(person: 2))
        store.pressPrimaryKey()
        #expect(store.target == .person(0))
    }
}
