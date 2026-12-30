import Testing
@testable import CambioCore

@Suite("Single screen wording")
struct SingleScreenCopyTests {
    @Test("The compact format drops only zero centavos")
    func compactFormat() {
        #expect(Money.compactFormatCents(0) == "$0")
        #expect(Money.compactFormatCents(36_800) == "$368")
        #expect(Money.compactFormatCents(36_850) == "$368.50")
        #expect(Money.compactFormatCents(5) == "$0.05")
        #expect(Money.compactFormatCents(150_000) == "$1,500")
        #expect(Money.compactFormatCents(-150_000) == "-$1,500")
        #expect(Money.formatCents(36_800) == "$368.00", "the long format is unchanged")
    }

    @Test("A typed field reads compactly, and nothing typed has no amount")
    func displayAmount() {
        #expect(CambioCopy.displayAmount("") == nil)
        #expect(CambioCopy.displayAmount("500") == "$500")
        #expect(CambioCopy.displayAmount("1350.00") == "$1,350")
        #expect(CambioCopy.displayAmount("333.34") == "$333.34")
        #expect(CambioCopy.displayAmount("abc") == "abc")
    }

    @Test("The split sheet says what each person pays, leftover centavos included")
    func shareSummary() {
        #expect(CambioCopy.splitShareSummary(totalCents: 36_800, people: 1) == "Paga una sola persona.")
        #expect(
            CambioCopy.splitShareSummary(totalCents: nil, people: 3)
                == "Ingresa el total para ver cuánto paga cada persona."
        )
        #expect(CambioCopy.splitShareSummary(totalCents: 40_000, people: 2) == "Cada persona paga $200.")
        #expect(
            CambioCopy.splitShareSummary(totalCents: 100_000, people: 3)
                == "Cada persona paga $333.33. La primera paga $333.34."
        )
        #expect(
            CambioCopy.splitShareSummary(totalCents: 20_000, people: 3)
                == "Cada persona paga $66.66. Las primeras 2 pagan $66.67."
        )
        #expect(CambioCopy.personPays(index: 1, shareCents: 33_333) == "Persona 2 paga $333.33")
    }

    @Test("The result block has a headline, an amount and a sentence for every state")
    func resultBlock() {
        func panel(_ total: String, _ cash: String) -> PanelPresentation {
            CambioCopy.resultPanel(
                status: describePayment(totalInput: total, receivedInput: cash),
                hasTotal: Money.parseAmount(total) != nil
            )
        }
        #expect(panel("368", "500") == PanelPresentation(headline: "Cambio", amount: "$132", body: ""))
        #expect(panel("250", "250") == PanelPresentation(headline: "Pago justo", amount: "$0", body: ""))
        #expect(
            panel("1000", "1000.90") == PanelPresentation(headline: "Cambio", amount: "$0", body: "Exacto: $0.90"),
            "a change rounded down to zero is not an exact payment"
        )
        #expect(
            panel("1000", "400")
                == PanelPresentation(headline: "Faltan", amount: "$600", body: "El efectivo todavía no alcanza.")
        )
        #expect(
            panel("", "") == PanelPresentation(headline: "Cambio", amount: "", body: "Escribe el total a cobrar.")
        )
        #expect(
            panel("100", "") == PanelPresentation(
                headline: "Cambio", amount: "", body: "Escribe con cuánto pagan, o toca un monto rápido."
            )
        )
        #expect(
            panel("abc", "")
                == PanelPresentation(headline: "Monto no válido", amount: "", body: CambioCopy.invalidBody)
        )
    }

    @Test("The primary key is titled by its state")
    func keyTitles() {
        #expect(CambioCopy.primaryKeyTitle(.receive(enabled: true)) == "Recibido")
        #expect(CambioCopy.primaryKeyTitle(.newOperation) == "Nueva operación")
        #expect(CambioCopy.primaryKeyTitle(.charge(person: 1)) == "Cobrar persona 2")
        #expect(CambioCopy.primaryKeyTitle(.nextPerson(after: 0)) == "Siguiente persona")
        #expect(CambioCopy.primaryKeyTitle(.short(missingCents: 4_800)) == "Faltan $48")
        #expect(CambioCopy.primaryKeyTitle(.needsCash) == "Falta el efectivo")
        #expect(CambioCopy.primaryKeyTitle(.needsTotal) == "Falta el total")
        #expect(CambioCopy.primaryKeyTitle(.invalid) == "Monto no válido")
    }

    @Test("Change is called Cambio everywhere")
    func changeWording() {
        #expect(CambioCopy.change == "Cambio")
        #expect(CambioCopy.changeSubtitle == "Cambio en efectivo")
        #expect(CambioCopy.handedChange == "CAMBIO ENTREGADO")
    }
}

@MainActor
@Suite("Single screen state")
struct SingleScreenStoreTests {
    private func tap(_ store: CambioStore, _ text: String) {
        for character in text { store.appendDigit(character) }
    }

    private func splitStore(total: String = "1000", people: Int = 2) -> CambioStore {
        let store = CambioStore()
        store.setTotalText(total)
        store.setSplitCount(people)
        return store
    }

    @Test("On the total the key is Recibido, off until there is something to receive for")
    func receiveKey() {
        let store = CambioStore()
        #expect(store.primaryKey == .receive(enabled: false))
        #expect(!store.primaryKey.isEnabled)
        store.applyCalculatorOperation(.add)
        #expect(store.primaryKey == .receive(enabled: true), "an open expression can be resolved")
        store.clearCurrentField()
        tap(store, "368")
        #expect(store.primaryKey == .receive(enabled: true))
        #expect(store.primaryKey.isEnabled)
        store.pressPrimaryKey()
        #expect(store.target == .received)
    }

    @Test("Recibido resolves an open expression before moving to the cash")
    func receiveResolves() {
        let store = CambioStore()
        tap(store, "150")
        store.applyCalculatorOperation(.add)
        tap(store, "89")
        store.pressPrimaryKey()
        #expect(store.totalText == "239")
        #expect(store.calculatorDisplay == nil)
        #expect(store.target == .received)
    }

    @Test("A refused expression keeps the keypad on the total and shows why")
    func receiveRefused() {
        let store = CambioStore()
        tap(store, "150")
        store.applyCalculatorOperation(.divide)
        tap(store, "0")
        store.pressPrimaryKey()
        #expect(store.target == .total)
        #expect(store.calculatorDisplay == CambioCopy.calculatorDivisionByZero)
        #expect(store.totalText == "")
        store.focusCash()
        #expect(store.target == .total, "tapping the cash row is refused too")
    }

    @Test("An operator with no right side closes on the amount it had")
    func danglingOperator() {
        let store = CambioStore()
        tap(store, "150")
        store.applyCalculatorOperation(.add)
        store.focusCash()
        #expect(store.totalText == "150")
        #expect(store.target == .received)

        let empty = CambioStore()
        empty.applyCalculatorOperation(.add)
        #expect(empty.resolveOpenExpression())
        #expect(empty.totalText == "", "nothing typed stays nothing")
        #expect(empty.calculator == nil)
    }

    @Test("On the cash of a single bill the key follows the payment")
    func singleBillKey() {
        let store = CambioStore()
        store.select(.received)
        #expect(store.primaryKey == .needsTotal)
        #expect(!store.primaryKey.isEnabled)
        store.setTotalText("368")
        #expect(store.primaryKey == .needsCash)
        #expect(!store.primaryKey.isEnabled)
        store.setReceivedText("320")
        #expect(store.primaryKey == .short(missingCents: 4_800))
        #expect(!store.primaryKey.isEnabled)
        store.pressPrimaryKey()
        #expect(store.receivedText == "320", "a disabled key does nothing")
        store.setReceivedText("500")
        #expect(store.primaryKey == .newOperation)
        #expect(store.primaryKey.isEnabled)
        store.pressPrimaryKey()
        #expect(store.totalText == "")
        #expect(store.receivedText == "")
        #expect(store.target == .total)
        #expect(store.lastReset != nil)
    }

    @Test("The split count is the only switch between one bill and several")
    func splitCount() {
        let store = CambioStore()
        #expect(store.splitCount == 1)
        store.setTotalText("1000")
        store.setSplitCount(3)
        #expect(store.isSplit)
        #expect(store.peopleCount == 3)
        #expect(store.splitCount == 3)
        #expect(store.target == .person(0))
        store.setSplitCount(99)
        #expect(store.splitCount == 50)
        store.setSplitCount(0)
        #expect(!store.isSplit)
        #expect(store.splitCount == 1)
        #expect(store.target == .received)
    }

    @Test("Changing the count clears charges; repeating it does not")
    func splitCountCaptures() {
        let store = splitStore()
        store.setPersonText("500", at: 0)
        store.charge(person: 0)
        store.setSplitCount(2)
        #expect(store.settledPeople == [0])
        store.setSplitCount(3)
        #expect(store.settledPeople.isEmpty)
        #expect(store.personTexts.isEmpty)
        #expect(store.target == .person(0))
    }

    @Test("Splitting without a total leaves the keypad on the total")
    func splitWithoutTotal() {
        let store = CambioStore()
        store.setSplitCount(4)
        #expect(store.target == .total)
        tap(store, "400")
        #expect(store.totalText == "400")
    }

    @Test("Each pending person is charged in turn, then the operation ends")
    func splitKey() {
        let store = splitStore()
        #expect(store.primaryKey == .needsCash)
        store.setPersonText("400", at: 0)
        #expect(store.primaryKey == .short(missingCents: 10_000))
        store.setPersonText("600", at: 0)
        #expect(store.primaryKey == .charge(person: 0))
        #expect(store.currentStatus.change?.changeCents == 10_000)
        store.pressPrimaryKey()
        #expect(store.settledPeople == [0])
        #expect(store.target == .person(1))
        store.setPersonText("500", at: 1)
        store.pressPrimaryKey()
        #expect(store.settledPeople == [0, 1])
        #expect(store.primaryKey == .newOperation)
        store.pressPrimaryKey()
        #expect(store.totalText == "")
        #expect(!store.isSplit, "the next sale starts with one person")
        store.select(.received)
        #expect(store.primaryKey == .needsTotal)
        #expect(store.currentStatus == .waiting)
    }

    @Test("A charged person can be selected, and no key edits the amount")
    func chargedPersonIsReadOnly() {
        let store = splitStore()
        store.setPersonText("600", at: 0)
        store.charge(person: 0)

        store.selectPerson(0)
        #expect(store.target == .person(0))
        #expect(store.personUnderEdit == 0)
        #expect(store.currentStatus.change?.changeCents == 10_000)
        #expect(store.primaryKey == .nextPerson(after: 0))

        tap(store, "9")
        store.appendDoubleZero()
        store.appendDecimalSeparator()
        store.deleteLastDigit()
        store.clearCurrentField()
        store.fillExactCash()
        store.applyQuickCash(100_000)
        store.applyCalculatorOperation(.add)
        #expect(store.personTexts[0] == "600")
        #expect(store.settledPeople == [0])
        #expect(store.totalText == "1000")
        #expect(store.receivedText == "")

        store.pressPrimaryKey()
        #expect(store.target == .person(1))
        #expect(store.settledPeople == [0])

        store.selectPerson(0)
        store.undo(person: 0)
        #expect(store.settledPeople.isEmpty)
        #expect(store.target == .person(0))
    }

    @Test("The cash row stays reachable when the pending person is the first one")
    func focusCashOnSplit() {
        let store = splitStore()
        store.select(.total)
        store.focusCash()
        #expect(store.target == .person(0))
    }

    @Test("A person outside the bill cannot be selected")
    func selectMissingPerson() {
        let store = splitStore()
        store.selectPerson(7)
        #expect(store.target == .person(0))
    }

    @Test("Keys treat an amount with zero centavos as the whole pesos on screen")
    func zeroCentavosEditing() {
        let store = CambioStore()
        store.setTotalText("1000")
        store.fillExactCash()
        store.deleteLastDigit()
        #expect(store.receivedText == "100")
        store.fillExactCash()
        tap(store, "5")
        #expect(store.receivedText == "10005")
        store.fillExactCash()
        store.appendDoubleZero()
        #expect(store.receivedText == "100000")
    }

    @Test("Erase drops the centavos of a fraction in one tap")
    func eraseCentavos() {
        let store = CambioStore()
        store.setTotalText("333.34")
        store.deleteLastDigit()
        #expect(store.totalText == "333")
        store.deleteLastDigit()
        #expect(store.totalText == "33")
    }
}
