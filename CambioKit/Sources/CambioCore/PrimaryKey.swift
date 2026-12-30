/// What the big bottom-right key offers right now. The store decides it, so the label, the
/// enabled state and what a tap does can never disagree.
public enum PrimaryKey: Equatable, Sendable {
    /// On the total: hand the keypad to the cash.
    case receive(enabled: Bool)
    case newOperation
    case charge(person: Int)
    /// A charged person is selected while others are still pending.
    case nextPerson(after: Int)
    case short(missingCents: Int)
    case needsCash
    case needsTotal
    case invalid

    public var isEnabled: Bool {
        switch self {
        case let .receive(enabled): enabled
        case .newOperation, .charge, .nextPerson: true
        case .short, .needsCash, .needsTotal, .invalid: false
        }
    }
}
