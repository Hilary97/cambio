import Foundation

/// Splitting the bill. The number of people stays inside 1...50, so an invalid count is
/// unreachable from the UI, and the shares always add up to the total: the leftover
/// centavos go to the first people instead of being lost to rounding.
public enum Split {
    public static let minPeople = 1
    public static let maxPeople = 50

    /// Rounds and clamps a written or computed count.
    public static func clampPeopleCount(_ value: Double) -> Int {
        guard value.isFinite else { return minPeople }
        return clampPeopleCount(Int(value.rounded()))
    }

    public static func clampPeopleCount(_ value: Int) -> Int {
        min(maxPeople, max(minPeople, value))
    }

    /// Equal shares in centavos. The first `total % people` people pay one centavo more.
    public static func splitEvenly(totalCents: Int, people: Int) -> [Int] {
        guard people >= minPeople, totalCents >= 0 else { return [] }
        let base = totalCents / people
        let leftover = totalCents - base * people
        return (0..<people).map { index in index < leftover ? base + 1 : base }
    }
}
