import Foundation

/// Money handling. Every amount is an integer number of centavos; floats never
/// touch the arithmetic, so no rounding error can reach the counter.
public enum Money {
    /// Longest whole part accepted by `parseAmount`, measured after dropping leading zeros.
    ///
    /// The 64-bit limit is a product rule: twelve digits is `$999,999,999,999.99`, far more than
    /// any counter needs. On a 32-bit `Int` (the `arm64_32` of Apple Watch Series 4 to 8 and SE)
    /// the same rule cannot hold, because reading an amount is `whole * 100 + fraction` and seven
    /// digits is already `$9,999,999.99`. There the limit is the arithmetic, not the product, and
    /// `maxCents` below derives from it so neither can drift from the other.
    #if arch(arm64_32)
    public static let maxWholeDigits = 7
    #else
    public static let maxWholeDigits = 12
    #endif

    /// The largest amount the field can hold, in centavos: twelve digits on a 64-bit device is
    /// `99_999_999_999_999`, the same ceiling `Calculator` refuses above, but derived here from
    /// one place instead of written twice.
    public static let maxCents: Int = {
        var ceiling = 1
        for _ in 0..<maxWholeDigits { ceiling *= 10 }
        return ceiling * 100 - 1
    }()

    /// Round steps offered as quick cash, in centavos: 50, 100, 200, 500 and 1000 pesos.
    public static let quickCashSteps = [5_000, 10_000, 20_000, 50_000, 100_000]

    // MARK: - Parsing

    /// Reads written text as centavos, or `nil` when the text is not a valid amount.
    ///
    /// Accepted: `1500`, `$1,500`, `1500.5`, `1,500.50`, `1.500` (1500), `1,50` (1.50),
    /// `0.05`, `0.` (0) and a trailing separator such as `12,5,` (1250).
    /// Rejected: empty text, letters, negative signs, `1.2345`, `1,,500`, `12,3456`.
    public static func parseAmount(_ raw: String) -> Int? {
        let cleaned = raw.filter { $0 != " " && $0 != "$" }
        guard !cleaned.isEmpty, cleaned.allSatisfy(isAmountCharacter) else { return nil }

        var body = cleaned
        if let last = body.last, last == "." || last == "," {
            body.removeLast()
        }
        guard !body.isEmpty, let parts = splitAmount(body) else { return nil }
        guard isDigits(parts.whole), parts.fraction.count <= 2,
              parts.fraction.allSatisfy({ isDigit($0) }) else { return nil }

        let significantWhole = parts.whole.drop(while: { $0 == "0" })
        guard significantWhole.count <= maxWholeDigits,
              let wholeUnits = Int(significantWhole.isEmpty ? "0" : String(significantWhole))
        else { return nil }

        let fractionDigits = parts.fraction + String(repeating: "0", count: 2 - parts.fraction.count)
        return wholeUnits * 100 + (Int(fractionDigits) ?? 0)
    }

    /// Splits the numeric body into a whole part and a fraction, honouring the
    /// separator rules: the rightmost separator wins as the decimal mark, a lone
    /// separator followed by one or two digits is decimal, and anything else must
    /// be the grouped form (`1.234.567`).
    private static func splitAmount(_ text: String) -> (whole: String, fraction: String)? {
        let lastDot = text.lastIndex(of: ".")
        let lastComma = text.lastIndex(of: ",")

        switch (lastDot, lastComma) {
        case let (dot?, comma?):
            let decimalIsDot = dot > comma
            let decimalIndex = decimalIsDot ? dot : comma
            let thousandsMark: Character = decimalIsDot ? "," : "."
            let wholeText = String(text[text.startIndex..<decimalIndex])
            let fractionText = String(text[text.index(after: decimalIndex)...])
            guard let grouped = groupedDigits(wholeText, separator: thousandsMark) else { return nil }
            return (grouped, fractionText)
        case (nil, nil):
            return (text, "")
        case let (dot?, nil):
            return singleSeparatorParts(text, separator: ".", lastIndex: dot)
        case let (nil, comma?):
            return singleSeparatorParts(text, separator: ",", lastIndex: comma)
        }
    }

    private static func singleSeparatorParts(
        _ text: String,
        separator: Character,
        lastIndex: String.Index
    ) -> (whole: String, fraction: String)? {
        let parts = text.split(separator: separator, omittingEmptySubsequences: false)
        if parts.count == 2, (1...2).contains(parts[1].count) {
            return (String(parts[0]), String(parts[1]))
        }
        guard let grouped = groupedDigits(text, separator: separator) else { return nil }
        return (grouped, "")
    }

    /// Validates `\d{1,3}(<separator>\d{3})+` and returns the digits without separators.
    private static func groupedDigits(_ text: String, separator: Character) -> String? {
        let groups = text.split(separator: separator, omittingEmptySubsequences: false)
        guard groups.count >= 2,
              (1...3).contains(groups[0].count),
              groups[0].allSatisfy({ isDigit($0) }) else { return nil }
        for group in groups.dropFirst() {
            guard group.count == 3, group.allSatisfy({ isDigit($0) }) else { return nil }
        }
        return groups.joined()
    }

    // MARK: - Formatting

    /// The text the cashier sees while typing: the whole part grouped with commas every
    /// three digits, the decimal separator and the fraction exactly as typed. Text that
    /// already carries a `,` or whose whole part is not all digits stays untouched.
    /// This owns what the cashier sees; `parseAmount` owns what it means, so grouping
    /// never changes the value `parseAmount` reads from it.
    public static func groupedInput(_ text: String) -> String {
        guard !text.contains(",") else { return text }
        guard let dot = text.firstIndex(of: ".") else {
            return groupedInputWhole(text) ?? text
        }
        let whole = String(text[text.startIndex..<dot])
        guard let grouped = groupedInputWhole(whole) else { return text }
        return grouped + String(text[dot...])
    }

    /// The grouped form of an all-digit whole part, or `nil` when the text is not plain
    /// digits or needs no grouping (three digits or fewer stay as typed).
    private static func groupedInputWhole(_ text: String) -> String? {
        guard isDigits(text), text.count > 3 else { return nil }
        var result = ""
        for (offset, digit) in text.enumerated() {
            if offset > 0, (text.count - offset) % 3 == 0 { result.append(",") }
            result.append(digit)
        }
        return result
    }

    /// `$1,500.50`, always two decimals, sign before the symbol: `-$1,500.00`.
    public static func formatCents(_ cents: Int) -> String {
        let magnitude = cents.magnitude
        return "\(cents < 0 ? "-" : "")$\(groupedWholeDigits(magnitude / 100)).\(twoDigits(magnitude % 100))"
    }

    /// `$368`, `$368.50`: two decimals only when there are centavos to show.
    public static func compactFormatCents(_ cents: Int) -> String {
        let full = formatCents(cents)
        return cents % 100 == 0 ? String(full.dropLast(3)) : full
    }

    /// The amount written the way the cashier types it: whole pesos stay plain digits (`450`) so
    /// the keypad can keep extending the number, and an amount with centavos keeps its two
    /// decimals (`450.50`). Never `450.00`, which would refuse every further digit.
    public static func editableInput(_ cents: Int) -> String {
        cents % 100 == 0 ? String(cents / 100) : toInputValue(cents)
    }

    /// `1500.00`: the plain editing value, without symbol or grouping.
    public static func toInputValue(_ cents: Int) -> String {
        let magnitude = cents.magnitude
        return "\(cents < 0 ? "-" : "")\(magnitude / 100).\(twoDigits(magnitude % 100))"
    }

    private static func twoDigits(_ value: UInt) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }

    private static func groupedWholeDigits(_ value: UInt) -> String {
        let digits = Array(String(value))
        var result = ""
        for (offset, digit) in digits.enumerated() {
            if offset > 0, (digits.count - offset) % 3 == 0 { result.append(",") }
            result.append(digit)
        }
        return result
    }

    // MARK: - Rounds

    /// Rounds up to the next multiple of `step`; a non-positive step is a no-op.
    public static func nextMultiple(of value: Int, step: Int) -> Int {
        guard step > 0 else { return value }
        return Int((Double(value) / Double(step)).rounded(.up)) * step
    }

    /// Rounds down to the whole peso, for any sign: the mathematical floor, never a step toward
    /// zero. The cashier hands over whole pesos and the cents left over stay in the store, which is
    /// where the owner wants them; nothing is ever rounded up, so nobody receives money the
    /// arithmetic did not owe. `Swift`'s `%` follows the dividend's sign, so a negative amount
    /// needs the borrow handled explicitly.
    public static func roundDownToPeso(_ cents: Int) -> Int {
        let whole = cents / 100
        let remaining = cents % 100
        return (remaining < 0 ? whole - 1 : whole) * 100
    }

    /// Cash amounts that cover `totalCents` exactly at each round, ascending and without
    /// duplicates. A round that equals the total is not offered: it adds nothing.
    public static func quickCashOptions(totalCents: Int) -> [Int] {
        guard totalCents > 0 else { return [] }
        var options: [Int] = []
        for step in quickCashSteps {
            let candidate = nextMultiple(of: totalCents, step: step)
            guard candidate > totalCents, !options.contains(candidate) else { continue }
            options.append(candidate)
        }
        return options.sorted()
    }

    // MARK: - Character helpers

    private static func isDigit(_ character: Character) -> Bool {
        character >= "0" && character <= "9"
    }

    private static func isAmountCharacter(_ character: Character) -> Bool {
        isDigit(character) || character == "." || character == ","
    }

    private static func isDigits(_ text: String) -> Bool {
        !text.isEmpty && text.allSatisfy({ isDigit($0) })
    }
}
