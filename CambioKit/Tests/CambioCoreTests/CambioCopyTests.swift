import Testing
import CambioCore
@Suite("Wording shared by the status line and the panels")
struct CambioCopyTests {
    @Test("The status line of a single payment follows the payment state")
    func singleStatusLine() {
        let ready = CambioCopy.statusLine(
            isSplit: false,
            status: describePayment(totalInput: "1350", receivedInput: "2000"),
            summary: SplitSummary(count: 0, settledCount: 0, changeCents: 0)
        )
        #expect(ready == StatusLine(label: "Vuelto", value: "$650.00"))
        let short = CambioCopy.statusLine(
            isSplit: false,
            status: describePayment(totalInput: "1000", receivedInput: "400"),
            summary: SplitSummary(count: 0, settledCount: 0, changeCents: 0)
        )
        #expect(short == StatusLine(label: "Faltan", value: "$600.00"))
        let invalid = CambioCopy.statusLine(
            isSplit: false,
            status: describePayment(totalInput: "abc", receivedInput: ""),
            summary: SplitSummary(count: 0, settledCount: 0, changeCents: 0)
        )
        #expect(invalid == StatusLine(label: "Monto no válido", value: "—"))
        let waiting = CambioCopy.statusLine(
            isSplit: false,
            status: .waiting,
            summary: SplitSummary(count: 0, settledCount: 0, changeCents: 0)
        )
        #expect(waiting == StatusLine(label: "Vuelto", value: "—"))
    }
    @Test("The status line of a split bill is the tally plus the change handed out")
    func splitStatusLine() {
        let line = CambioCopy.statusLine(
            isSplit: true,
            status: .waiting,
            summary: SplitSummary(count: 2, settledCount: 1, changeCents: 30_000)
        )
        #expect(line == StatusLine(label: "Cobradas 1 de 2", value: "$300.00"))
    }
    @Test("The panel headlines each payment state")
    func panels() {
        #expect(
            CambioCopy.panel(status: .waiting)
                == PanelPresentation(
                    headline: "Vuelto",
                    amount: "—",
                    body: CambioCopy.waitingBody
                )
        )
        #expect(
            CambioCopy.panel(status: describePayment(totalInput: "1000", receivedInput: "400"))
                == PanelPresentation(headline: "Faltan", amount: "$600.00", body: CambioCopy.shortBody)
        )
        #expect(
            CambioCopy.panel(status: describePayment(totalInput: "250", receivedInput: "250"))
                == PanelPresentation(headline: "Pago justo", amount: "$0.00", body: CambioCopy.exactBody)
        )
        #expect(
            CambioCopy.panel(status: describePayment(totalInput: "1000", receivedInput: "1000.90"))
                == PanelPresentation(
                    headline: "Vuelto",
                    amount: "$0.00",
                    body: "Los $0.90 de centavos se quedan en caja."
                ),
            "a change rounded down to zero is not an exact payment"
        )
        #expect(
            CambioCopy.panel(status: .invalid)
                == PanelPresentation(headline: "Monto no válido", amount: "—", body: CambioCopy.invalidBody)
        )
    }
    @Test("A person row speaks about that person only")
    func personRows() {
        #expect(CambioCopy.personFeedback(status: .empty, settled: false) == "Ingresa el monto recibido.")
        #expect(CambioCopy.personFeedback(status: .invalid, settled: false) == "Monto inválido.")
        #expect(
            CambioCopy.personFeedback(status: .short(missingCents: 10_000), settled: false)
                == "Faltan $100.00."
        )
        let ready = describePersonPayment(shareCents: 40_000, receivedInput: "500")
        #expect(CambioCopy.personFeedback(status: ready, settled: false) == "Cambio: $100.00")
        #expect(CambioCopy.personFeedback(status: ready, settled: true) == "Cobrada · Cambio: $100.00")
    }
    @Test("The inline breakdown lists the pieces of that person's change")
    func inlineBreakdown() {
        let change = computeChange(totalCents: 40_000, receivedCents: 70_000)
        #expect(CambioCopy.inlineBreakdown(change) == "$200.00 × 1 · $100.00 × 1")
    }

    @Test("The inline breakdown discloses a rounded change")
    func inlineBreakdownRounding() {
        let change = computeChange(totalCents: 40_000, receivedCents: 70_030)
        #expect(CambioCopy.inlineBreakdown(change)
            == "$200.00 × 1 · $100.00 × 1 · Redondeado desde $300.30.")
    }
    @Test("Labels compose with the amounts they describe")
    func composedLabels() {
        #expect(CambioCopy.received(forPerson: 0) == "Recibido de persona 1")
        #expect(CambioCopy.personLabel(index: 0, shareCents: 33_334) == "Persona 1 · $333.34")
        #expect(CambioCopy.tally(settled: 0, count: 3) == "Cobradas 0 de 3")
        #expect(CambioCopy.roundingNote(exactCents: 12_340) == "Redondeado desde $123.40.")
        #expect(CambioCopy.addBillLabel(5_000) == "+$50")
        #expect(CambioCopy.addBillLabel(50_000) == "+$500")
    }
    @Test("Pending copy counts the people still to charge")
    func pendingCopy() {
        #expect(CambioCopy.pendingCopy(count: 2, settled: 2) == CambioCopy.splitComplete)
        #expect(CambioCopy.pendingCopy(count: 2, settled: 1) == "Falta cobrar 1 persona.")
        #expect(CambioCopy.pendingCopy(count: 3, settled: 1) == "Faltan cobrar 2 personas.")
    }
    @Test("A card speaks the amount, the emptiness or the error")
    func spokenValues() {
        #expect(CambioCopy.spokenValue(for: "1500") == "$1,500.00")
        #expect(CambioCopy.spokenValue(for: "") == "Vacío")
        #expect(CambioCopy.spokenValue(for: "   ") == "Vacío")
        #expect(CambioCopy.spokenValue(for: "abc") == "Monto no válido")
    }
}
