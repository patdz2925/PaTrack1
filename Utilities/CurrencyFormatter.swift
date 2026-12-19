import Foundation

enum CurrencyFormatter {
    static let symbol = "₱"
    static let currencyCode = "PHP"

    private static let lock = NSLock()
    private static let posixLocale = Locale(identifier: "en_US_POSIX")

    private static let standardFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "en_PH")
        formatter.currencyCode = currencyCode
        formatter.currencySymbol = symbol
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        formatter.usesGroupingSeparator = true
        formatter.groupingSeparator = ","
        formatter.decimalSeparator = "."
        formatter.minusSign = "-"
        formatter.positiveFormat = "¤#,##0.00"
        formatter.negativeFormat = "-¤#,##0.00"
        return formatter
    }()

    private static let compactNumberFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = posixLocale
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 1
        formatter.usesGroupingSeparator = true
        formatter.groupingSeparator = ","
        formatter.decimalSeparator = "."
        return formatter
    }()

    static func rounded(
        _ value: Decimal,
        scale: Int = 2,
        mode: NSDecimalNumber.RoundingMode = .plain
    ) -> Decimal {
        guard !value.isNaN else { return .zero }
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, scale, mode)
        return result == .zero ? .zero : result
    }

    static func nonNegative(_ value: Decimal) -> Decimal {
        let clean = rounded(value)
        return clean < .zero ? -clean : clean
    }

    static func format(_ amount: Decimal) -> String {
        let clean = rounded(amount)
        let number = NSDecimalNumber(decimal: clean)
        lock.lock()
        defer { lock.unlock() }
        return standardFormatter.string(from: number) ?? "\(symbol)0.00"
    }

    static func formatSigned(_ amount: Decimal, kind: TransactionKind) -> String {
        let magnitude = nonNegative(amount)
        if magnitude == .zero {
            return format(.zero)
        }
        switch kind {
        case .expense:
            return "-\(format(magnitude))"
        case .income:
            return "+\(format(magnitude))"
        case .transfer:
            return format(magnitude)
        }
    }

    static func formatCompact(_ amount: Decimal) -> String {
        let clean = rounded(amount)
        let isNegative = clean < .zero
        let magnitude = isNegative ? -clean : clean
        let signPrefix = isNegative ? "-" : ""

        let million = Decimal(1_000_000)
        let thousand = Decimal(1_000)

        let scaled: Decimal
        let suffix: String

        if magnitude >= million {
            scaled = rounded(magnitude / million, scale: 1)
            suffix = "M"
        } else if magnitude >= thousand {
            scaled = rounded(magnitude / thousand, scale: 1)
            suffix = "K"
        } else {
            scaled = rounded(magnitude, scale: 0)
            suffix = ""
        }

        let number = NSDecimalNumber(decimal: scaled)
        lock.lock()
        let formattedNumber = compactNumberFormatter.string(from: number) ?? "0"
        lock.unlock()

        return "\(signPrefix)\(symbol)\(formattedNumber)\(suffix)"
    }

    static func masked() -> String {
        "\(symbol)••••••"
    }

    static func parse(_ rawString: String) -> Decimal? {
        let cleaned = rawString
            .replacingOccurrences(of: symbol, with: "")
            .replacingOccurrences(of: currencyCode, with: "", options: .caseInsensitive)
            .replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleaned.isEmpty,
              let value = Decimal(string: cleaned, locale: posixLocale),
              !value.isNaN else {
            return nil
        }

        return rounded(value)
    }

    static func decimal(from rawString: String) -> Decimal {
        parse(rawString) ?? .zero
    }
}
