import Foundation

/// One label and one value. The status line and the panels share these shapes so the same
/// wording cannot drift between screens.
public struct StatusLine: Equatable, Sendable {
    public let label: String
    public let value: String

    public init(label: String, value: String) {
        self.label = label
        self.value = value
    }
}

public struct PanelPresentation: Equatable, Sendable {
    public let headline: String
    public let amount: String
    public let body: String

    public init(headline: String, amount: String, body: String) {
        self.headline = headline
        self.amount = amount
        self.body = body
    }
}

/// Every user-facing string, in one place. The wording matches the reference app.
public enum CambioCopy {
    // MARK: - Titles
    public static let changeSubtitle = "Cambio en efectivo"
    public static let total = "Total a cobrar"
    public static let received = "Efectivo recibido"
    public static let splitBill = "Dividir cuenta"
    public static let handedChange = "CAMBIO ENTREGADO"
    public static let newOperation = "Nueva operación"
    public static let operationCleared = "Operación borrada"
    public static let exactCash = "Exacto"
    public static let charge = "Cobrar"
    /// The same key while the total is being typed: it hands the keypad to the cash field, which is the
    /// next thing to type.
    public static let receivedKey = "Recibido"
    public static let undo = "Deshacer"
    public static let clearAll = "Borrar todo"
    public static let deleteLast = "Borrar último dígito"
    public static let appTitle = "Cambio"
    public static let done = "Listo"
    public static let people = "Personas"
    public static let fewerPeople = "Menos personas"
    public static let morePeople = "Más personas"
    public static let quickAmounts = "Montos rápidos"
    public static let totalCalculator = "Calculadora del total"
    public static let amounts = "Montos"
    public static let result = "Resultado"
    public static let keypad = "Teclado numérico"
    public static let doubleZero = "Doble cero"
    public static let piecesToHandOver = "Billetes y monedas a entregar"
    public static let nothingToHandOver = "No hay nada que entregar."
    public static let nextPerson = "Siguiente persona"
    public static let needsCash = "Falta el efectivo"
    public static let needsTotal = "Falta el total"
    /// The received row on a split bill, where the person is named underneath.
    public static let receivedShort = "Recibido"

    // MARK: - States
    public static let invalid = "Monto no válido"
    public static let missing = "Faltan"
    public static let change = "Cambio"
    public static let exact = "Pago justo"

    // MARK: - Bodies
    public static let waitingBody = "Ingresa el total y el efectivo recibido para ver el desglose."
    public static let shortBody = "El efectivo recibido todavía no alcanza el total."
    public static let invalidBody = "Revisa los montos: solo números y hasta dos decimales."
    public static let exactBody = "No hace falta entregar billetes ni monedas."
    public static let personWaiting = "Ingresa el monto recibido."
    public static let personInvalid = "Monto inválido."
    public static let waitingForTotal = "Escribe el total a cobrar."
    public static let waitingForCash = "Escribe con cuánto pagan, o toca un monto rápido."
    public static let shortResult = "El efectivo todavía no alcanza."
    public static let splitPrompt = "Elige cuántas personas para repartir la cuenta."
    public static let splitComplete = "Cuenta completa: todas las personas están cobradas."

    // MARK: - Composed strings
    public static func received(forPerson index: Int) -> String {
        "Recibido de persona \(index + 1)"
    }

    public static func personLabel(index: Int, shareCents: Int) -> String {
        "Persona \(index + 1) · \(Money.formatCents(shareCents))"
    }

    public static func tally(settled: Int, count: Int) -> String {
        "Cobradas \(settled) de \(count)"
    }

    /// The loud number on a split bill is one person's change, so its label has to name that
    /// person: without the name the cashier cannot tell whose `$150.00` is on screen.
    public static func personChangeLabel(index: Int) -> String {
        "\(change) · Persona \(index + 1)"
    }

    public static func personMissingLabel(index: Int) -> String {
        "\(missing) · Persona \(index + 1)"
    }

    /// The change came back rounded, so say what it came from instead of hiding the fraction.
    public static func roundingNote(exactCents: Int) -> String {
        "Redondeado desde \(Money.formatCents(exactCents))."
    }

    /// The rounded-away cents are not lost, they stay with the business, and the cashier is the
    /// one who has to be able to say where they went.
    public static func roundingKeptNote(cents: Int) -> String {
        "Los \(Money.formatCents(cents)) de centavos se quedan en caja."
    }

    /// `+$50`, `+$100`: the peso amount without the cents that are always zero.
    public static func addBillLabel(_ cents: Int) -> String {
        "+" + Money.formatCents(cents).replacingOccurrences(of: ".00", with: "")
    }

    public static func personShort(_ cents: Int) -> String {
        "Faltan \(Money.formatCents(cents))."
    }

    public static func personChange(_ cents: Int, settled: Bool) -> String {
        let amount = Money.formatCents(cents)
        return settled ? "Cobrada · Cambio: \(amount)" : "Cambio: \(amount)"
    }

    public static func pendingCopy(count: Int, settled: Int) -> String {
        let pending = max(0, count - settled)
        switch pending {
        case 0: return splitComplete
        case 1: return "Falta cobrar 1 persona."
        default: return "Faltan cobrar \(pending) personas."
        }
    }

    /// The inline breakdown under a settled person: `$200.00 × 1 · $100.00 × 1`.
    public static func inlineBreakdown(_ change: ChangeResult) -> String {
        var pieces = change.rows.map { "\(Money.formatCents($0.cents)) × \($0.count)" }
        if change.roundingCents != 0 {
            pieces.append(roundingNote(exactCents: change.exactChangeCents))
        }
        return pieces.joined(separator: " · ")
    }

    public static func personFeedback(status: PersonStatus, settled: Bool) -> String {
        switch status {
        case .empty: return personWaiting
        case .invalid: return personInvalid
        case let .short(missingCents): return personShort(missingCents)
        case let .ready(change): return personChange(change.changeCents, settled: settled)
        }
    }

    public static let equalsKey = "Igual"

    /// What a screen reader says for an operator key: the symbol alone reads as punctuation.
    public static func operatorLabel(_ operation: Calculator.Operation) -> String {
        switch operation {
        case .add: return "Sumar"
        case .subtract: return "Restar"
        case .multiply: return "Multiplicar"
        case .divide: return "Dividir"
        }
    }

    // MARK: - Calculator

    /// The line the total card shows while an expression is open: the left side, the operator and
    /// the right side being typed. The left side is grouped like any other amount so a long total
    /// stays readable; the right side is shown exactly as the keys wrote it.
    public static func calculatorLine(_ calculator: Calculator) -> String {
        let left = Money.groupedInput(Money.editableInput(calculator.accumulatedCents))
        guard let operation = calculator.operation else { return left }
        guard !calculator.operandText.isEmpty else { return "\(left) \(operation.rawValue)" }
        return "\(left) \(operation.rawValue) \(calculator.operandText)"
    }

    /// Why an expression could not be applied. Every one of them leaves the total untouched.
    public static func calculatorFailure(_ failure: Calculator.Failure) -> String {
        switch failure {
        case .divisionByZero: return calculatorDivisionByZero
        case .negative: return calculatorNegative
        case .tooLarge: return calculatorTooLarge
        }
    }

    public static let calculatorDivisionByZero = "No se puede dividir entre cero."
    public static let calculatorNegative = "El resultado no puede ser negativo."
    public static let calculatorTooLarge = "El resultado es demasiado grande."

    /// What a screen reader says for an amount card: the amount, the emptiness or the error. A
    /// line the keypad is composing is read out exactly as it stands, because it is already text
    /// and not an amount.
    public static func spokenValue(for text: String, isExpression: Bool = false) -> String {
        if isExpression { return text }
        if let cents = Money.parseAmount(text) { return Money.compactFormatCents(cents) }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Vacío" : invalid
    }

    // MARK: - Single screen

    /// An amount field as the screen draws it, or `nil` when nothing is typed. Text that cannot be
    /// read stays as written.
    public static func displayAmount(_ text: String) -> String? {
        if let cents = Money.parseAmount(text) { return Money.compactFormatCents(cents) }
        return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
    }

    public static func primaryKeyTitle(_ key: PrimaryKey) -> String {
        switch key {
        case .receive: return receivedKey
        case .newOperation: return newOperation
        case let .charge(index): return "\(charge) persona \(index + 1)"
        case .nextPerson: return nextPerson
        case let .short(missingCents): return "\(missing) \(Money.compactFormatCents(missingCents))"
        case .needsCash: return needsCash
        case .needsTotal: return needsTotal
        case .invalid: return invalid
        }
    }

    /// What the split sheet says each person pays, naming who covers the leftover centavos.
    public static func splitShareSummary(totalCents: Int?, people: Int) -> String {
        guard people > Split.minPeople else { return "Paga una sola persona." }
        guard let totalCents, totalCents > 0 else {
            return "Ingresa el total para ver cuánto paga cada persona."
        }
        let shares = Split.splitEvenly(totalCents: totalCents, people: people)
        let base = shares[people - 1]
        let summary = "Cada persona paga \(Money.compactFormatCents(base))."
        let leftover = totalCents % people
        guard leftover > 0 else { return summary }
        let first = Money.compactFormatCents(base + 1)
        if leftover == 1 { return "\(summary) La primera paga \(first)." }
        return "\(summary) Las primeras \(leftover) pagan \(first)."
    }

    public static func personPays(index: Int, shareCents: Int) -> String {
        "Persona \(index + 1) paga \(Money.compactFormatCents(shareCents))"
    }

    public static func personAccessibility(index: Int, isCharged: Bool) -> String {
        isCharged ? "Persona \(index + 1), cobrada" : "Persona \(index + 1)"
    }

    public static func undoCharge(person index: Int) -> String {
        "\(undo) cobro de persona \(index + 1)"
    }

    public static func splitButton(people: Int) -> String {
        people > Split.minPeople ? "Entre \(people)" : splitBill
    }

    /// What the change came from before rounding down.
    public static func exactChange(cents: Int) -> String {
        "Exacto: \(Money.compactFormatCents(cents))"
    }

    public static func quickCashLabel(_ cents: Int) -> String {
        "Recibió \(Money.compactFormatCents(cents))"
    }

    public static func addBillAccessibility(_ cents: Int) -> String {
        "Sumar billete de \(Money.compactFormatCents(cents))"
    }

    /// One row of the breakdown as a screen reader says it.
    public static func pieceLabel(_ row: ChangeRow) -> String {
        let kind = mxnDenominations.first { $0.cents == row.cents }?.kind == .moneda ? "Moneda" : "Billete"
        return "\(kind) de \(Money.compactFormatCents(row.cents)), \(row.count)"
    }

    /// The result block: headline, loud amount and the line under it. A part with nothing to say
    /// is empty.
    public static func resultPanel(status: PaymentStatus, hasTotal: Bool) -> PanelPresentation {
        switch status {
        case .waiting:
            return PanelPresentation(
                headline: change,
                amount: "",
                body: hasTotal ? waitingForCash : waitingForTotal
            )
        case .invalid:
            return PanelPresentation(headline: invalid, amount: "", body: invalidBody)
        case let .short(missingCents):
            return PanelPresentation(
                headline: missing,
                amount: Money.compactFormatCents(missingCents),
                body: shortResult
            )
        case let .ready(result):
            let isExact = result.changeCents == 0 && result.roundingCents == 0
            return PanelPresentation(
                headline: isExact ? exact : change,
                amount: Money.compactFormatCents(result.changeCents),
                body: result.roundingCents == 0 ? "" : exactChange(cents: result.exactChangeCents)
            )
        }
    }

    // MARK: - Status line
    public static func statusLine(
        isSplit: Bool,
        status: PaymentStatus,
        summary: SplitSummary,
        personIndex: Int = 0,
        personStatus: PersonStatus = .empty
    ) -> StatusLine {
        if isSplit {
            // Nothing to split yet: no person exists, so there is nothing to attribute.
            guard summary.count > 0 else { return StatusLine(label: change, value: "—") }
            // Everyone is charged, so the number that still matters is what left the drawer.
            if summary.settledCount == summary.count {
                return StatusLine(label: handedChange, value: Money.formatCents(summary.changeCents))
            }
            switch personStatus {
            case .empty:
                return StatusLine(label: personChangeLabel(index: personIndex), value: "—")
            case .invalid:
                return StatusLine(label: invalid, value: "—")
            case let .short(missingCents):
                return StatusLine(
                    label: personMissingLabel(index: personIndex),
                    value: Money.formatCents(missingCents)
                )
            case let .ready(change):
                return StatusLine(
                    label: personChangeLabel(index: personIndex),
                    value: Money.formatCents(change.changeCents)
                )
            }
        }
        switch status {
        case .waiting:
            return StatusLine(label: change, value: "—")
        case .invalid:
            return StatusLine(label: invalid, value: "—")
        case let .short(missingCents):
            return StatusLine(label: missing, value: Money.formatCents(missingCents))
        case let .ready(change):
            return StatusLine(label: CambioCopy.change, value: Money.formatCents(change.changeCents))
        }
    }

    /// The small line under `CAMBIO`: on a split bill it is the tally, so the loud number above it
    /// cannot be mistaken for the change handed out so far.
    public static func statusSubtitle(isSplit: Bool, summary: SplitSummary) -> String {
        guard isSplit, summary.count > 0 else { return changeSubtitle }
        return tally(settled: summary.settledCount, count: summary.count)
    }

    // MARK: - Split panel
    /// The panel of a divided bill: the change handed out so far, and who is still to charge.
    public static func splitPanel(summary: SplitSummary) -> PanelPresentation {
        PanelPresentation(
            headline: handedChange,
            amount: summary.count == 0 ? "—" : Money.formatCents(summary.changeCents),
            body: summary.count == 0
                ? splitPrompt
                : pendingCopy(count: summary.count, settled: summary.settledCount)
        )
    }

    // MARK: - Result panel
    public static func panel(status: PaymentStatus) -> PanelPresentation {
        switch status {
        case .waiting:
            return PanelPresentation(headline: change, amount: "—", body: waitingBody)
        case .invalid:
            return PanelPresentation(headline: invalid, amount: "—", body: invalidBody)
        case let .short(missingCents):
            return PanelPresentation(
                headline: missing,
                amount: Money.formatCents(missingCents),
                body: shortBody
            )
        case let .ready(change):
            if change.roundingCents != 0 {
                return PanelPresentation(
                    headline: CambioCopy.change,
                    amount: Money.formatCents(change.changeCents),
                    body: roundingKeptNote(cents: -change.roundingCents)
                )
            }
            if change.changeCents == 0 {
                return PanelPresentation(headline: exact, amount: Money.formatCents(0), body: exactBody)
            }
            return PanelPresentation(
                headline: CambioCopy.change,
                amount: Money.formatCents(change.changeCents),
                body: ""
            )
        }
    }
}
