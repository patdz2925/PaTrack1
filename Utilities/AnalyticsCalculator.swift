import Foundation

enum AnalyticsMetric: String, CaseIterable, Identifiable, Sendable {
    case spent = "Spent"
    case income = "Income"

    var id: String { rawValue }
}

struct DailyCumulativePoint: Identifiable, Equatable, Sendable {
    let date: Date
    let dailyAmount: Decimal
    let cumulativeAmount: Decimal

    var id: Date { date }
}

struct CategoryBreakdownItem: Identifiable, Equatable, Sendable {
    let category: ExpenseCategory
    let amount: Decimal
    let percentage: Int
    /// Normalized 0.0...1.0 ratio for UI progress bar width only.
    let shareFraction: Double

    var id: String { category.id }
}

enum AnalyticsCalculator {
    static func startOfMonth(for date: Date, calendar: Calendar = .current) -> Date {
        let components = calendar.dateComponents([.year, .month], from: date)
        return calendar.date(from: components) ?? calendar.startOfDay(for: date)
    }

    static func monthByAdding(
        _ offset: Int,
        to monthDate: Date,
        calendar: Calendar = .current
    ) -> Date {
        let base = startOfMonth(for: monthDate, calendar: calendar)
        return calendar.date(byAdding: .month, value: offset, to: base) ?? base
    }

    static func canAdvanceMonth(
        from selectedMonth: Date,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        let selectedStart = startOfMonth(for: selectedMonth, calendar: calendar)
        let currentStart = startOfMonth(for: referenceDate, calendar: calendar)
        return selectedStart < currentStart
    }

    static func monthTransactions(
        from transactions: [Transaction],
        metric: AnalyticsMetric,
        monthOf selectedMonth: Date,
        calendar: Calendar = .current
    ) -> [Transaction] {
        let targetKind: TransactionKind = metric == .spent ? .expense : .income
        return transactions.filter { transaction in
            // Strictly excludes all .transfer transactions (including PayLater bill payments)
            transaction.kind == targetKind
                && calendar.isDate(transaction.date, equalTo: selectedMonth, toGranularity: .month)
        }
    }

    static func cumulativeDailySeries(
        transactions: [Transaction],
        metric: AnalyticsMetric,
        monthOf selectedMonth: Date,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> [DailyCumulativePoint] {
        let matching = monthTransactions(
            from: transactions,
            metric: metric,
            monthOf: selectedMonth,
            calendar: calendar
        )
        guard !matching.isEmpty else { return [] }

        let monthStart = startOfMonth(for: selectedMonth, calendar: calendar)
        let totalDaysInMonth = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 30

        let isCurrentMonth = calendar.isDate(monthStart, equalTo: referenceDate, toGranularity: .month)
        let lastDayNumber: Int
        if isCurrentMonth {
            let todayDay = calendar.component(.day, from: referenceDate)
            let maxTxDay = matching.map { calendar.component(.day, from: $0.date) }.max() ?? todayDay
            lastDayNumber = min(max(todayDay, maxTxDay), totalDaysInMonth)
        } else {
            lastDayNumber = totalDaysInMonth
        }

        var dailyTotals: [Int: Decimal] = [:]
        for transaction in matching {
            let day = calendar.component(.day, from: transaction.date)
            let existing = dailyTotals[day] ?? .zero
            dailyTotals[day] = CurrencyFormatter.rounded(existing + transaction.amount)
        }

        var points: [DailyCumulativePoint] = []
        points.reserveCapacity(max(1, lastDayNumber))

        var runningTotal: Decimal = .zero
        for day in 1...max(1, lastDayNumber) {
            let daily = dailyTotals[day] ?? .zero
            runningTotal = CurrencyFormatter.rounded(runningTotal + daily)

            let date = calendar.date(byAdding: .day, value: day - 1, to: monthStart) ?? monthStart
            points.append(
                DailyCumulativePoint(
                    date: date,
                    dailyAmount: daily,
                    cumulativeAmount: runningTotal
                )
            )
        }

        return points
    }

    static func topExpenseCategories(
        transactions: [Transaction],
        monthOf selectedMonth: Date,
        limit: Int = 5,
        calendar: Calendar = .current
    ) -> [CategoryBreakdownItem] {
        let expenses = monthTransactions(
            from: transactions,
            metric: .spent,
            monthOf: selectedMonth,
            calendar: calendar
        )
        guard !expenses.isEmpty else { return [] }

        var totalsByCategory: [ExpenseCategory: Decimal] = [:]
        var grandTotal: Decimal = .zero

        for transaction in expenses {
            let category = transaction.expenseCategory
            let current = totalsByCategory[category] ?? .zero
            totalsByCategory[category] = CurrencyFormatter.rounded(current + transaction.amount)
            grandTotal = CurrencyFormatter.rounded(grandTotal + transaction.amount)
        }

        guard grandTotal > .zero else { return [] }

        let totalNumber = NSDecimalNumber(decimal: grandTotal)

        let sorted = totalsByCategory
            .sorted { lhs, rhs in
                if lhs.value != rhs.value {
                    return lhs.value > rhs.value
                }
                return lhs.key.displayName < rhs.key.displayName
            }
            .prefix(max(1, limit))

        return sorted.map { category, amount in
            let amountNumber = NSDecimalNumber(decimal: amount)
            let rawRatio = amountNumber.dividing(by: totalNumber).doubleValue
            let clamped = (rawRatio.isFinite && !rawRatio.isNaN) ? min(max(rawRatio, 0.0), 1.0) : 0.0
            let percent = Int((clamped * 100.0).rounded())
            return CategoryBreakdownItem(
                category: category,
                amount: amount,
                percentage: percent,
                shareFraction: clamped
            )
        }
    }
}
