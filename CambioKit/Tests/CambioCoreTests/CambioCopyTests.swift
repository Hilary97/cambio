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
        #expect(ready == StatusLine(label: "Cambio", value: "$650.00"))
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
        #expect(waiting == StatusLine(label: "Cambio", value: "—"))
    }
    @Test("The split status line is the change of the person under edit")
    func splitStatusLineFollowsThePerson() {
        let summary = SplitSummary(count: 3, settledCount: 1, changeCents: 30_000)
        func line(_ input: String) -> StatusLine {
            CambioCopy.statusLine(
                isSplit: true,
                status: .waiting,
                summary: summary,
                personIndex: 1,
                personStatus: describePersonPayment(shareCents: 40_000, receivedInput: input)
            )
        }
        #expect(line("500") == StatusLine(label: "Cambio · Persona 2", value: "$100.00"))
        #expect(line("100") == StatusLine(label: "Faltan · Persona 2", value: "$300.00"))
        #expect(line("") == StatusLine(label: "Cambio · Persona 2", value: "—"))
        #expect(line("abc") == StatusLine(label: "Monto no válido", value: "—"))
    }

    @Test("A split bill with everyone charged ends on the change handed out")
    func splitStatusLineEndsOnTheHandedChange() {
        let line = CambioCopy.statusLine(
            isSplit: true,
            status: .waiting,
            summary: SplitSummary(count: 2, settledCount: 2, changeCents: 30_000),
            personIndex: 0,
            personStatus: describePersonPayment(shareCents: 40_000, receivedInput: "500")
        )
        #expect(line == StatusLine(label: "CAMBIO ENTREGADO", value: "$300.00"))
    }

    @Test("A split bill without a total has nothing to read yet")
    func splitStatusLineWithoutTotal() {
        let line = CambioCopy.statusLine(
            isSplit: true,
            status: .waiting,
            summary: SplitSummary(count: 0, settledCount: 0, changeCents: 0)
        )
        #expect(line == StatusLine(label: "Cambio", value: "—"))
    }

    @Test("The subtitle under the loud number is the tally on a split bill")
    func subtitleCarriesTheTally() {
        #expect(
            CambioCopy.statusSubtitle(
                isSplit: true,
                summary: SplitSummary(count: 3, settledCount: 1, changeCents: 0)
            ) == "Cobradas 1 de 3"
        )
        #expect(
            CambioCopy.statusSubtitle(
                isSplit: true,
                summary: SplitSummary(count: 0, settledCount: 0, changeCents: 0)
            ) == CambioCopy.changeSubtitle
        )
        #expect(
            CambioCopy.statusSubtitle(
                isSplit: false,
                summary: SplitSummary(count: 3, settledCount: 1, changeCents: 0)
            ) == CambioCopy.changeSubtitle
        )
    }

    @Test("The split panel shows the change handed out, not a label without a number")
    func splitPanelShowsTheHandedChange() {
        #expect(
            CambioCopy.splitPanel(summary: SplitSummary(count: 3, settledCount: 1, changeCents: 30_000))
                == PanelPresentation(
                    headline: "CAMBIO ENTREGADO",
                    amount: "$300.00",
                    body: "Faltan cobrar 2 personas."
                )
        )
        #expect(
            CambioCopy.splitPanel(summary: SplitSummary(count: 2, settledCount: 2, changeCents: 15_000))
                == PanelPresentation(
                    headline: "CAMBIO ENTREGADO",
                    amount: "$150.00",
                    body: CambioCopy.splitComplete
                )
        )
        #expect(
            CambioCopy.splitPanel(summary: SplitSummary(count: 0, settledCount: 0, changeCents: 0))
                == PanelPresentation(
                    headline: "CAMBIO ENTREGADO",
                    amount: "—",
                    body: CambioCopy.splitPrompt
                )
        )
    }
    @Test("The panel headlines each payment state")
    func panels() {
        #expect(
            CambioCopy.panel(status: .waiting)
                == PanelPresentation(
                    headline: "Cambio",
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
                    headline: "Cambio",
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
        #expect(CambioCopy.spokenValue(for: "1500") == "$1,500")
        #expect(CambioCopy.spokenValue(for: "333.34") == "$333.34")
        #expect(CambioCopy.spokenValue(for: "") == "Vacío")
        #expect(CambioCopy.spokenValue(for: "   ") == "Vacío")
        #expect(CambioCopy.spokenValue(for: "abc") == "Monto no válido")
    }
}
