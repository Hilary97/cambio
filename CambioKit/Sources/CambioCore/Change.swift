import Foundation

/// Whether a denomination is handed over as a banknote or as a coin. Data only: the UI
/// prints the value, never the kind.
public enum DenominationKind: String, Sendable, Equatable {
    case billete
    case moneda
}

public struct Denomination: Sendable, Equatable {
    public let cents: Int
    public let kind: DenominationKind

    public init(cents: Int, kind: DenominationKind) {
        self.cents = cents
        self.kind = kind
    }
}

/// The Mexican ladder, descending. The 20 peso piece appears twice on purpose: the note
/// and the coin are handed over by the same amount, and the note comes first.
public let mxnDenominations: [Denomination] = [
    Denomination(cents: 100_000, kind: .billete),
    Denomination(cents: 50_000, kind: .billete),
    Denomination(cents: 20_000, kind: .billete),
    Denomination(cents: 10_000, kind: .billete),
    Denomination(cents: 5_000, kind: .billete),
    Denomination(cents: 2_000, kind: .billete),
    Denomination(cents: 2_000, kind: .moneda),
    Denomination(cents: 1_000, kind: .moneda),
    Denomination(cents: 500, kind: .moneda),
    Denomination(cents: 200, kind: .moneda),
    Denomination(cents: 100, kind: .moneda),
    Denomination(cents: 50, kind: .moneda),
    Denomination(cents: 20, kind: .moneda),
    Denomination(cents: 10, kind: .moneda),
    Denomination(cents: 5, kind: .moneda)
]

public struct ChangeRow: Sendable, Equatable {
    public let cents: Int
    public let count: Int

    public init(cents: Int, count: Int) {
        self.cents = cents
        self.count = count
    }
}

public struct ChangeResult: Sendable, Equatable {
    /// The change as it is handed over: whole pesos.
    public let changeCents: Int
    /// What the customer is still missing. A short payment never becomes a negative change.
    public let shortfallCents: Int
    public let rows: [ChangeRow]
    /// How far the rounding moved the change from the exact arithmetic difference. Always zero or
    /// negative, because the change only ever rounds down; the magnitude is what the store keeps.
    public let roundingCents: Int

    public init(changeCents: Int, shortfallCents: Int, rows: [ChangeRow], roundingCents: Int) {
        self.changeCents = changeCents
        self.shortfallCents = shortfallCents
        self.rows = rows
        self.roundingCents = roundingCents
    }

    public static let none = ChangeResult(changeCents: 0, shortfallCents: 0, rows: [], roundingCents: 0)

    /// The difference the arithmetic gives before rounding: what the customer is owed exactly.
    public var exactChangeCents: Int { changeCents - roundingCents }

    /// Whether there is something to disclose: pieces to hand over, or a rounding that moved the
    /// change. A change rounded down to zero has no rows left but still moved money, and both
    /// views must agree on that.
    public var hasDisclosure: Bool { !rows.isEmpty || roundingCents != 0 }
}

/// Greedy breakdown of the change. The Mexican ladder is canonical, so greed also hands
/// back the fewest pieces. The change is rounded *down* to the whole peso first: a cashier hands
/// over whole pesos, never a fraction of one, and the cents left behind stay in the store. A short
/// payment is left exact, because asking for less than the total owes would lose money.
public func computeChange(
    totalCents: Int,
    receivedCents: Int,
    denominations: [Denomination] = mxnDenominations
) -> ChangeResult {
    guard totalCents >= 0, receivedCents >= 0 else { return .none }

    let difference = receivedCents - totalCents
    if difference < 0 {
        return ChangeResult(changeCents: 0, shortfallCents: -difference, rows: [], roundingCents: 0)
    }

    let rounded = Money.roundDownToPeso(difference)
    var remaining = rounded
    var rows: [ChangeRow] = []
    for denomination in denominations {
        guard denomination.cents > 0, remaining >= denomination.cents else { continue }
        let count = remaining / denomination.cents
        rows.append(ChangeRow(cents: denomination.cents, count: count))
        remaining -= count * denomination.cents
    }

    return ChangeResult(
        changeCents: rounded,
        shortfallCents: 0,
        rows: rows,
        roundingCents: rounded - difference
    )
}

/// `$1,000.00` for the 1000 peso note, `$0.50` for the fifty centavo coin.
public func denominationLabel(_ denomination: Denomination) -> String {
    Money.formatCents(denomination.cents)
}
