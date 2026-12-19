import Foundation

/// Pure Decimal calculator for TikTok PayLater flat-rate installment plans.
/// Contains no SwiftUI or SwiftData dependencies.
struct PayLaterInstallmentCalculation: Equatable, Sendable {
    /// Original purchase price (principal).
    let originalPrice: Decimal
    /// Term in months (clamped to >= 1).
    let months: Int
    /// Monthly payment rounded half-up to 2 decimal places (either computed or user-overridden).
    let monthlyPayment: Decimal
    /// Total paid across all months (`monthlyPayment * months`).
    let totalPaid: Decimal
    /// Total interest paid (`totalPaid - originalPrice`, clamped >= 0).
    let totalInterest: Decimal
    /// Display-only average monthly interest (`totalInterest / months`, rounded half-up to 2 decimal places).
    let monthlyInterestDisplay: Decimal
    /// Flat monthly rate as a percentage (e.g., `6` for 6%).
    /// When overridden with an actual monthly amount, this equals `effectiveFlatMonthlyRatePercent`.
    let flatMonthlyRatePercent: Decimal
    /// Effective flat monthly rate as a percentage: `(totalInterest / months / originalPrice) * 100`.
    let effectiveFlatMonthlyRatePercent: Decimal
    /// Total markup as a percentage (`rate% * months`, or `totalInterest / originalPrice * 100` when overridden).
    let totalMarkupPercent: Decimal
    /// True when `monthlyPayment` came from a user-supplied actual monthly amount.
    let isOverridden: Bool
}

struct PayLaterPaymentSplit: Equatable, Sendable {
    let principalAmount: Decimal
    let interestAmount: Decimal
    let totalPayment: Decimal
}

enum PayLaterInstallmentCalculator {
    static let defaultFlatMonthlyRatePercent: Decimal = Decimal(6)

    /// Rounds a Decimal value to 2 decimal places using round-half-up (`.plain` for non-negative values).
    static func roundHalfUp2(_ value: Decimal) -> Decimal {
        roundHalfUp(value, scale: 2)
    }

    static func roundHalfUp(_ value: Decimal, scale: Int) -> Decimal {
        guard !value.isNaN else { return .zero }
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, scale, .plain)
        return result == .zero ? .zero : result
    }

    /// Computes a full PayLater installment breakdown from original price, term in months,
    /// flat monthly rate (stored as a percent, e.g. 6 for 6%), and an optional overridden
    /// actual monthly payment from TikTok.
    static func calculate(
        price: Decimal,
        months: Int,
        flatMonthlyRatePercent: Decimal = defaultFlatMonthlyRatePercent,
        actualMonthlyOverride: Decimal? = nil
    ) -> PayLaterInstallmentCalculation {
        let safePrice = price > .zero ? roundHalfUp2(price) : .zero
        let safeMonths = max(1, months)
        let monthsDecimal = Decimal(safeMonths)
        let hundred = Decimal(100)

        let safeRatePercent = flatMonthlyRatePercent > .zero ? flatMonthlyRatePercent : .zero
        let rateFraction = safeRatePercent / hundred

        let isOverridden: Bool
        let monthly: Decimal
        if let overrideAmount = actualMonthlyOverride, overrideAmount > .zero {
            isOverridden = true
            monthly = roundHalfUp2(overrideAmount)
        } else {
            isOverridden = false
            if safePrice > .zero {
                let rawMonthly = (safePrice * (Decimal(1) + rateFraction * monthsDecimal)) / monthsDecimal
                monthly = roundHalfUp2(rawMonthly)
            } else {
                monthly = .zero
            }
        }

        let totalPaid = roundHalfUp2(monthly * monthsDecimal)
        let rawInterest = roundHalfUp2(totalPaid - safePrice)
        let totalInterest = rawInterest > .zero ? rawInterest : .zero
        let monthlyInterestDisplay = roundHalfUp2(totalInterest / monthsDecimal)

        let effectiveRatePercent: Decimal
        if safePrice > .zero {
            let effectiveFraction = (totalInterest / monthsDecimal) / safePrice
            effectiveRatePercent = roundHalfUp(effectiveFraction * hundred, scale: 4)
        } else {
            effectiveRatePercent = .zero
        }

        let displayedRatePercent: Decimal
        let totalMarkupPercent: Decimal
        if isOverridden {
            displayedRatePercent = effectiveRatePercent
            if safePrice > .zero {
                totalMarkupPercent = roundHalfUp((totalInterest / safePrice) * hundred, scale: 2)
            } else {
                totalMarkupPercent = .zero
            }
        } else {
            displayedRatePercent = roundHalfUp(safeRatePercent, scale: 4)
            totalMarkupPercent = roundHalfUp(safeRatePercent * monthsDecimal, scale: 2)
        }

        return PayLaterInstallmentCalculation(
            originalPrice: safePrice,
            months: safeMonths,
            monthlyPayment: monthly,
            totalPaid: totalPaid,
            totalInterest: totalInterest,
            monthlyInterestDisplay: monthlyInterestDisplay,
            flatMonthlyRatePercent: displayedRatePercent,
            effectiveFlatMonthlyRatePercent: effectiveRatePercent,
            totalMarkupPercent: totalMarkupPercent,
            isOverridden: isOverridden
        )
    }

    /// Splits a single monthly payment into principal (with the last payment absorbing rounding
    /// so all principal parts sum exactly to `price`) and interest (`monthlyPaymentTotal - principal`).
    static func paymentSplit(
        price: Decimal,
        months: Int,
        paidCount: Int,
        monthlyPaymentTotal: Decimal
    ) -> PayLaterPaymentSplit {
        let safePrice = price > .zero ? roundHalfUp2(price) : .zero
        let safeMonths = max(1, months)
        let safePaid = min(max(0, paidCount), safeMonths)
        let safeMonthly = monthlyPaymentTotal > .zero ? roundHalfUp2(monthlyPaymentTotal) : .zero

        guard safePaid < safeMonths && safePrice > .zero else {
            return PayLaterPaymentSplit(principalAmount: .zero, interestAmount: .zero, totalPayment: .zero)
        }

        let basePrincipal = roundHalfUp2(safePrice / Decimal(safeMonths))
        let principalPart: Decimal
        if safePaid == safeMonths - 1 {
            let priorPaid = roundHalfUp2(basePrincipal * Decimal(safePaid))
            let remainder = roundHalfUp2(safePrice - priorPaid)
            principalPart = remainder > .zero ? remainder : .zero
        } else {
            principalPart = basePrincipal
        }

        guard safeMonthly > .zero else {
            return PayLaterPaymentSplit(
                principalAmount: principalPart,
                interestAmount: .zero,
                totalPayment: principalPart
            )
        }

        let rawInterest = roundHalfUp2(safeMonthly - principalPart)
        let interestPart = rawInterest > .zero ? rawInterest : .zero
        let totalOutflow = roundHalfUp2(principalPart + interestPart)

        return PayLaterPaymentSplit(
            principalAmount: principalPart,
            interestAmount: interestPart,
            totalPayment: totalOutflow
        )
    }

    /// Formats a percentage Decimal cleanly (e.g., `6` -> `"6%"`, `5.9985` -> `"6.00%"`, `18` -> `"18%"`).
    static func formatPercent(_ percent: Decimal, maxFractionDigits: Int = 2) -> String {
        let rounded = roundHalfUp(percent, scale: maxFractionDigits)
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = maxFractionDigits
        let text = formatter.string(from: NSDecimalNumber(decimal: rounded)) ?? "0"
        return "\(text)%"
    }

    /// Verifies the documented reference examples using Decimal arithmetic.
    static func verifySelfChecks() -> Bool {
        let ex1 = calculate(
            price: Decimal(string: "329.00", locale: Locale(identifier: "en_US_POSIX")) ?? .zero,
            months: 3,
            flatMonthlyRatePercent: Decimal(6)
        )
        let ex1OK = ex1.monthlyPayment == (Decimal(string: "129.41", locale: Locale(identifier: "en_US_POSIX")) ?? .zero)
            && ex1.totalPaid == (Decimal(string: "388.23", locale: Locale(identifier: "en_US_POSIX")) ?? .zero)
            && ex1.totalInterest == (Decimal(string: "59.23", locale: Locale(identifier: "en_US_POSIX")) ?? .zero)

        let ex2 = calculate(
            price: Decimal(string: "385.20", locale: Locale(identifier: "en_US_POSIX")) ?? .zero,
            months: 3,
            flatMonthlyRatePercent: Decimal(6)
        )
        let ex2OK = ex2.monthlyPayment == (Decimal(string: "151.51", locale: Locale(identifier: "en_US_POSIX")) ?? .zero)
            && ex2.totalPaid == (Decimal(string: "454.53", locale: Locale(identifier: "en_US_POSIX")) ?? .zero)
            && ex2.totalInterest == (Decimal(string: "69.33", locale: Locale(identifier: "en_US_POSIX")) ?? .zero)

        let ex3 = calculate(
            price: Decimal(string: "329.00", locale: Locale(identifier: "en_US_POSIX")) ?? .zero,
            months: 1,
            flatMonthlyRatePercent: Decimal(6)
        )
        let ex3OK = ex3.monthlyPayment == (Decimal(string: "348.74", locale: Locale(identifier: "en_US_POSIX")) ?? .zero)

        return ex1OK && ex2OK && ex3OK
    }
}
