import Foundation
import SwiftData

@Model
final class Installment {
    var uuid: UUID = UUID()
    var itemName: String = ""
    var storeName: String = ""
    var iconName: String = "bag.fill"
    var totalAmount: Decimal = 0
    var totalPayments: Int = 1
    var paidPayments: Int = 0
    var dueDayOfMonth: Int = 1
    var startDate: Date = Date()
    var lastPaidDate: Date?
    var categoryRawValue: String = ExpenseCategory.shopping.rawValue
    var defaultAccountUUID: UUID?
    var note: String = ""
    var createdAt: Date = Date()
    var paidWithPayLater: Bool = false
    var payLaterAccountUUID: UUID?
    var monthlyFee: Decimal = 0
    var flatMonthlyRate: Decimal = 0
    var monthlyPaymentTotal: Decimal = 0

    init(
        uuid: UUID = UUID(),
        itemName: String,
        storeName: String = "",
        iconName: String = "bag.fill",
        totalAmount: Decimal,
        totalPayments: Int = 4,
        paidPayments: Int = 0,
        dueDayOfMonth: Int = 15,
        startDate: Date = Date(),
        lastPaidDate: Date? = nil,
        category: ExpenseCategory = .shopping,
        defaultAccountUUID: UUID? = nil,
        note: String = "",
        createdAt: Date = Date(),
        paidWithPayLater: Bool = false,
        payLaterAccountUUID: UUID? = nil,
        monthlyFee: Decimal = 0,
        flatMonthlyRate: Decimal = 0,
        monthlyPaymentTotal: Decimal = 0
    ) {
        let clampedTotalPayments = max(1, totalPayments)
        let clampedPaidPayments = min(max(0, paidPayments), clampedTotalPayments)
        let clampedDueDay = min(max(1, dueDayOfMonth), 31)

        self.uuid = uuid
        self.itemName = itemName
        self.storeName = storeName
        self.iconName = iconName
        self.totalAmount = CurrencyFormatter.nonNegative(totalAmount)
        self.totalPayments = clampedTotalPayments
        self.paidPayments = clampedPaidPayments
        self.dueDayOfMonth = clampedDueDay
        self.startDate = startDate
        self.lastPaidDate = lastPaidDate
        self.categoryRawValue = category.rawValue
        self.defaultAccountUUID = defaultAccountUUID
        self.note = note
        self.createdAt = createdAt
        self.paidWithPayLater = paidWithPayLater
        self.payLaterAccountUUID = payLaterAccountUUID
        self.monthlyFee = CurrencyFormatter.nonNegative(monthlyFee)
        let cleanRate = PayLaterInstallmentCalculator.roundHalfUp(flatMonthlyRate, scale: 4)
        self.flatMonthlyRate = cleanRate < .zero ? .zero : cleanRate
        self.monthlyPaymentTotal = CurrencyFormatter.nonNegative(monthlyPaymentTotal)
    }

    var expenseCategory: ExpenseCategory {
        get { ExpenseCategory(rawValue: categoryRawValue) ?? .shopping }
        set { categoryRawValue = newValue.rawValue }
    }

    var safeTotalPayments: Int {
        max(1, totalPayments)
    }

    var safePaidPayments: Int {
        min(max(0, paidPayments), safeTotalPayments)
    }

    var safeDueDayOfMonth: Int {
        min(max(1, dueDayOfMonth), 31)
    }

    var isCompleted: Bool {
        safePaidPayments >= safeTotalPayments
    }

    var perPaymentAmount: Decimal {
        let divisor = Decimal(safeTotalPayments)
        return CurrencyFormatter.rounded(totalAmount / divisor)
    }

    var amountPaidSoFar: Decimal {
        if isCompleted {
            return totalAmount
        }
        let paid = perPaymentAmount * Decimal(safePaidPayments)
        return CurrencyFormatter.rounded(min(totalAmount, paid))
    }

    var remainingAmount: Decimal {
        if isCompleted {
            return .zero
        }
        let remaining = totalAmount - amountPaidSoFar
        return remaining > .zero ? CurrencyFormatter.rounded(remaining) : .zero
    }

    var nextPaymentAmount: Decimal {
        guard !isCompleted else { return .zero }
        if safePaidPayments == safeTotalPayments - 1 {
            return remainingAmount
        }
        return perPaymentAmount
    }

    var safeMonthlyFee: Decimal {
        CurrencyFormatter.nonNegative(monthlyFee)
    }

    var safeFlatMonthlyRate: Decimal {
        let clean = PayLaterInstallmentCalculator.roundHalfUp(flatMonthlyRate, scale: 4)
        return clean < .zero ? .zero : clean
    }

    var safeMonthlyPaymentTotal: Decimal {
        CurrencyFormatter.nonNegative(monthlyPaymentTotal)
    }

    /// True when this plan uses the computed (or overridden) PayLater monthly installment total.
    /// When false (`monthlyPaymentTotal == 0`), the plan behaves identically to legacy plans.
    var hasComputedMonthlyTotal: Bool {
        safeMonthlyPaymentTotal > .zero
    }

    var nextPaymentSplit: PayLaterPaymentSplit {
        PayLaterInstallmentCalculator.paymentSplit(
            price: totalAmount,
            months: safeTotalPayments,
            paidCount: safePaidPayments,
            monthlyPaymentTotal: safeMonthlyPaymentTotal
        )
    }

    /// Interest portion of the next payment when `monthlyPaymentTotal > 0`.
    var nextPaymentInterestAmount: Decimal {
        guard !isCompleted, hasComputedMonthlyTotal else { return .zero }
        return nextPaymentSplit.interestAmount
    }

    /// Extra amount above principal for the next payment: interest when `monthlyPaymentTotal > 0`,
    /// otherwise the legacy `monthlyFee` for PayLater plans.
    var nextPaymentExtraAmount: Decimal {
        guard !isCompleted else { return .zero }
        if hasComputedMonthlyTotal {
            return nextPaymentInterestAmount
        }
        return paidWithPayLater ? safeMonthlyFee : .zero
    }

    /// Average monthly interest across the plan for card display when completed or active.
    var displayMonthlyInterest: Decimal {
        guard hasComputedMonthlyTotal else { return .zero }
        if !isCompleted {
            return nextPaymentInterestAmount
        }
        let totalScheduled = CurrencyFormatter.rounded(safeMonthlyPaymentTotal * Decimal(safeTotalPayments))
        let totalInterest = totalScheduled > totalAmount ? CurrencyFormatter.rounded(totalScheduled - totalAmount) : .zero
        return CurrencyFormatter.rounded(totalInterest / Decimal(safeTotalPayments))
    }

    /// Full monthly amount shown on installment cards (even after completion).
    var displayMonthlyPayment: Decimal {
        if hasComputedMonthlyTotal {
            return safeMonthlyPaymentTotal
        }
        return isCompleted ? perPaymentAmount : nextPaymentTotalWithFee
    }

    var nextPaymentTotalWithFee: Decimal {
        guard !isCompleted else { return .zero }
        if hasComputedMonthlyTotal {
            return nextPaymentSplit.totalPayment
        }
        let fee = paidWithPayLater ? safeMonthlyFee : .zero
        return CurrencyFormatter.rounded(nextPaymentAmount + fee)
    }

    func isDueThisMonthOrOverdue(asOf referenceDate: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard !isCompleted, let due = nextDueDate(calendar: calendar) else { return false }
        if isOverdue(asOf: referenceDate, calendar: calendar) {
            return true
        }
        return calendar.isDate(due, equalTo: referenceDate, toGranularity: .month)
    }

    var progressText: String {
        "\(safePaidPayments) of \(safeTotalPayments)"
    }

    var installmentStatusLabel: String {
        "\(safePaidPayments) of \(safeTotalPayments) installment"
    }

    /// Normalized 0.0...1.0 progress ratio for UI progress indicators only.
    var progressFraction: Double {
        Double(safePaidPayments) / Double(safeTotalPayments)
    }

    func firstDueDate(calendar: Calendar = .current) -> Date {
        let startDay = calendar.startOfDay(for: startDate)
        let components = calendar.dateComponents([.year, .month], from: startDay)
        let year = components.year ?? 2026
        let month = components.month ?? 1

        let candidate = Self.clampedDate(
            year: year,
            month: month,
            day: safeDueDayOfMonth,
            calendar: calendar
        )

        if candidate >= startDay {
            return candidate
        }

        return Self.dateByAddingMonths(
            1,
            baseYear: year,
            baseMonth: month,
            targetDay: safeDueDayOfMonth,
            calendar: calendar
        )
    }

    func dueDate(forPaymentIndex index: Int, calendar: Calendar = .current) -> Date {
        let firstDue = firstDueDate(calendar: calendar)
        let components = calendar.dateComponents([.year, .month], from: firstDue)
        let year = components.year ?? 2026
        let month = components.month ?? 1

        return Self.dateByAddingMonths(
            max(0, index),
            baseYear: year,
            baseMonth: month,
            targetDay: safeDueDayOfMonth,
            calendar: calendar
        )
    }

    func nextDueDate(calendar: Calendar = .current) -> Date? {
        guard !isCompleted else { return nil }
        return dueDate(forPaymentIndex: safePaidPayments, calendar: calendar)
    }

    func isOverdue(asOf referenceDate: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let due = nextDueDate(calendar: calendar) else { return false }
        return calendar.startOfDay(for: due) < calendar.startOfDay(for: referenceDate)
    }

    func overduePaymentCount(asOf referenceDate: Date = Date(), calendar: Calendar = .current) -> Int {
        guard !isCompleted else { return 0 }
        let today = calendar.startOfDay(for: referenceDate)
        var count = 0
        for index in safePaidPayments..<safeTotalPayments {
            let due = calendar.startOfDay(for: dueDate(forPaymentIndex: index, calendar: calendar))
            if due < today {
                count += 1
            } else {
                break
            }
        }
        return count
    }

    func overdueAmount(asOf referenceDate: Date = Date(), calendar: Calendar = .current) -> Decimal {
        let count = overduePaymentCount(asOf: referenceDate, calendar: calendar)
        guard count > 0 else { return .zero }

        if hasComputedMonthlyTotal {
            return CurrencyFormatter.rounded(safeMonthlyPaymentTotal * Decimal(count))
        }

        let unpaidCount = safeTotalPayments - safePaidPayments
        if count >= unpaidCount {
            return remainingAmount
        }
        return CurrencyFormatter.rounded(perPaymentAmount * Decimal(count))
    }

    /// Total overdue payment due including interest (when `monthlyPaymentTotal > 0`)
    /// or legacy PayLater `monthlyFee` (when `monthlyPaymentTotal == 0`).
    func overdueTotalDue(asOf referenceDate: Date = Date(), calendar: Calendar = .current) -> Decimal {
        let count = overduePaymentCount(asOf: referenceDate, calendar: calendar)
        guard count > 0 else { return .zero }

        if hasComputedMonthlyTotal {
            return CurrencyFormatter.rounded(safeMonthlyPaymentTotal * Decimal(count))
        }

        let principalOverdue = overdueAmount(asOf: referenceDate, calendar: calendar)
        let feePortion = paidWithPayLater
            ? CurrencyFormatter.rounded(safeMonthlyFee * Decimal(count))
            : .zero
        return CurrencyFormatter.rounded(principalOverdue + feePortion)
    }

    private static func clampedDate(year: Int, month: Int, day: Int, calendar: Calendar) -> Date {
        var firstOfMonthComponents = DateComponents()
        firstOfMonthComponents.year = year
        firstOfMonthComponents.month = month
        firstOfMonthComponents.day = 1

        let firstOfMonth = calendar.date(from: firstOfMonthComponents) ?? Date()
        let maxDay = calendar.range(of: .day, in: .month, for: firstOfMonth)?.count ?? 28
        let clampedDay = min(max(1, day), maxDay)

        var targetComponents = DateComponents()
        targetComponents.year = year
        targetComponents.month = month
        targetComponents.day = clampedDay

        return calendar.date(from: targetComponents) ?? firstOfMonth
    }

    private static func dateByAddingMonths(
        _ offset: Int,
        baseYear: Int,
        baseMonth: Int,
        targetDay: Int,
        calendar: Calendar
    ) -> Date {
        let totalMonths = (baseYear * 12) + (baseMonth - 1) + offset
        let targetYear = totalMonths / 12
        let targetMonth = (totalMonths % 12) + 1
        return clampedDate(year: targetYear, month: targetMonth, day: targetDay, calendar: calendar)
    }
}
