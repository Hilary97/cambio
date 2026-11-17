import Foundation

/// One shared readout for every screen: the counter, the panel and the status line all
/// describe the same payment, so they can never disagree.
public enum PaymentStatus: Sendable, Equatable {
    /// Nothing typed yet.
    case waiting
    /// Something typed that cannot be read as an amount.
    case invalid
    /// Cash received does not cover the total.
    case short(missingCents: Int)
    /// Cash covers the total, change zero included.
    case ready(change: ChangeResult)

    public var change: ChangeResult? {
        if case let .ready(change) = self { return change }
        return nil
    }
}

public func describePayment(totalInput: String, receivedInput: String) -> PaymentStatus {
    let totalCents = Money.parseAmount(totalInput)
    let receivedCents = Money.parseAmount(receivedInput)

    if isUnreadable(totalInput, parsed: totalCents) || isUnreadable(receivedInput, parsed: receivedCents) {
        return .invalid
    }
    guard let totalCents, let receivedCents else { return .waiting }

    let change = computeChange(totalCents: totalCents, receivedCents: receivedCents)
    if change.shortfallCents > 0 { return .short(missingCents: change.shortfallCents) }
    return .ready(change: change)
}

/// The same states, one person at a time on a split bill. `empty` is the only difference:
/// a person nobody has paid yet is not an error.
public enum PersonStatus: Sendable, Equatable {
    case empty
    case invalid
    case short(missingCents: Int)
    case ready(change: ChangeResult)

    public var change: ChangeResult? {
        if case let .ready(change) = self { return change }
        return nil
    }
}

public func describePersonPayment(shareCents: Int, receivedInput: String) -> PersonStatus {
    guard let receivedCents = Money.parseAmount(receivedInput) else {
        return receivedInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .empty : .invalid
    }
    let change = computeChange(totalCents: shareCents, receivedCents: receivedCents)
    if change.shortfallCents > 0 { return .short(missingCents: change.shortfallCents) }
    return .ready(change: change)
}

public struct SplitLine: Sendable, Equatable {
    public let settled: Bool
    public let status: PersonStatus

    public init(settled: Bool, status: PersonStatus) {
        self.settled = settled
        self.status = status
    }
}

public struct SplitSummary: Sendable, Equatable {
    /// Every person on the bill, paid or not.
    public let count: Int
    public let settledCount: Int
    /// Change handed out so far.
    public let changeCents: Int

    public init(count: Int, settledCount: Int, changeCents: Int) {
        self.count = count
        self.settledCount = settledCount
        self.changeCents = changeCents
    }
}

public func summarizeSplit(_ lines: [SplitLine]) -> SplitSummary {
    var settledCount = 0
    var changeCents = 0
    for line in lines {
        guard line.settled, let change = line.status.change else { continue }
        settledCount += 1
        changeCents += change.changeCents
    }
    return SplitSummary(count: lines.count, settledCount: settledCount, changeCents: changeCents)
}

/// Text that is neither blank nor readable is the only thing that deserves an error.
private func isUnreadable(_ input: String, parsed: Int?) -> Bool {
    parsed == nil && !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
}
