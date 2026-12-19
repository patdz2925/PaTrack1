import Foundation

enum RecapSlideKind: String, CaseIterable, Identifiable, Hashable, Sendable {
    case intro
    case totalSpent
    case topCategory
    case biggestPurchase
    case busiestDay
    case moneyFlow
    case loggingStreak
    case share

    var id: String { rawValue }
}

struct RecapCategoryShare: Identifiable, Equatable, Sendable {
    let category: ExpenseCategory
    let amount: Decimal
    let percentage: Int
    /// Normalized 0.0...1.0 fraction for UI chart geometry only.
    let shareFraction: Double

    var id: String { category.rawValue }
}

struct RecapBiggestExpense: Equatable, Sendable {
    let displayTitle: String
    let category: ExpenseCategory
    let amount: Decimal
    let date: Date
    let shareOfMonthPercent: Int
}

struct RecapWeekdayTotal: Identifiable, Equatable, Sendable {
    /// Calendar weekday (1 = Sunday ... 7 = Saturday), ordered Mon...Sun in arrays.
    let weekday: Int
    let shortLabel: String
    let fullLabel: String
    let amount: Decimal
    /// Normalized 0.0...1.0 relative to the highest weekday for bar height.
    let relativeFraction: Double

    var id: Int { weekday }
}

struct RecapDayHeatCell: Identifiable, Equatable, Sendable {
    let day: Int
    let amount: Decimal
    /// Normalized 0.0...1.0 intensity for heat grid shading.
    let intensity: Double
    let isBusiest: Bool

    var id: Int { day }
}

struct RecapMonthData: Identifiable, Equatable, Sendable {
    let monthStart: Date
    let monthKey: String
    let monthName: String
    let monthYearLabel: String
    let isCurrentMonth: Bool
    let deterministicSeed: Int

    let totalSpent: Decimal
    let totalIncome: Decimal
    let netAmount: Decimal

    let previousMonthSpent: Decimal
    /// Percentage change vs previous month (`nil` if previous month had no spending).
    let spentChangePercent: Int?

    let topCategories: [RecapCategoryShare]
    let topCategory: ExpenseCategory?
    let personalityTitle: String

    let biggestExpense: RecapBiggestExpense?

    let busiestDay: Date?
    let busiestDayAmount: Decimal
    let weekdayTotals: [RecapWeekdayTotal]
    let weekdaySharePercent: Int
    let weekendSharePercent: Int
    let calendarHeatCells: [RecapDayHeatCell]
    /// Leading empty slots before day 1 in a Sun-first 7-column calendar grid (0...6).
    let firstWeekdayOffset: Int

    let transactionCount: Int
    let loggingStreakDays: Int

    var id: String { monthKey }

    /// Displays "<Month> so far" for the current unfinished month, or "<Month> <Year>" for past months.
    var displayPeriodTitle: String {
        isCurrentMonth ? "\(monthName) so far" : monthYearLabel
    }

    var activeSlides: [RecapSlideKind] {
        var slides: [RecapSlideKind] = [.intro]
        if totalSpent > .zero {
            slides.append(.totalSpent)
            if !topCategories.isEmpty {
                slides.append(.topCategory)
            }
            if biggestExpense != nil {
                slides.append(.biggestPurchase)
            }
            if busiestDay != nil && busiestDayAmount > .zero {
                slides.append(.busiestDay)
            }
        }
        if totalIncome > .zero {
            slides.append(.moneyFlow)
        }
        if transactionCount > 0 {
            slides.append(.loggingStreak)
        }
        slides.append(.share)
        return slides
    }
}

struct RecapMonthSummary: Identifiable, Equatable, Sendable {
    let monthStart: Date
    let monthKey: String
    let monthName: String
    let monthYearLabel: String
    let isCurrentMonth: Bool
    let totalSpent: Decimal
    let totalIncome: Decimal
    let transactionCount: Int
    let topCategoryName: String?
    let personalityTitle: String

    var id: String { monthKey }

    var displayPeriodTitle: String {
        isCurrentMonth ? "\(monthName) so far" : monthYearLabel
    }
}

enum RecapCalculator {
    static func personalityTitle(for category: ExpenseCategory?) -> String {
        guard let category else { return "The Mystery Spender" }
        switch category {
        case .food:
            return "The Foodie"
        case .transport:
            return "The Commuter"
        case .shopping:
            return "The Shopaholic"
        case .entertainment:
            return "The Chill One"
        case .loadAndData:
            return "The Always Online"
        case .school:
            return "The Scholar"
        case .health:
            return "The Wellness Pick"
        case .bills:
            return "The Responsible One"
        case .savings:
            return "The Saver"
        case .others:
            return "The Mystery Spender"
        }
    }

    static func monthKey(for date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month], from: date)
        let year = comps.year ?? 2026
        let month = comps.month ?? 1
        return String(format: "%04d-%02d", year, month)
    }

    /// Half-open month bounds `[startOfMonth, startOfNextMonth)` using the given calendar.
    static func monthBounds(for date: Date, calendar: Calendar = .current) -> (start: Date, end: Date) {
        let start = AnalyticsCalculator.startOfMonth(for: date, calendar: calendar)
        let end = calendar.date(byAdding: .month, value: 1, to: start) ?? start
        return (start, end)
    }

    /// Computes full monthly recap metrics for the month containing `monthDate`.
    /// Valid whenever the month has at least ONE non-transfer transaction (expense or income).
    /// Returns `nil` only when the month has zero non-transfer transactions.
    static func calculate(
        for monthDate: Date,
        transactions: [Transaction],
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> RecapMonthData? {
        let bounds = monthBounds(for: monthDate, calendar: calendar)
        let monthStart = bounds.start
        let nextMonthStart = bounds.end
        let key = monthKey(for: monthStart, calendar: calendar)

        // Half-open range [startOfMonth, startOfNextMonth) includes start-of-month and end-of-month entries accurately.
        let monthTransactions = transactions.filter { tx in
            tx.date >= monthStart && tx.date < nextMonthStart
        }

        let nonTransferTransactions = monthTransactions.filter { $0.kind != .transfer }
        let transferCount = monthTransactions.count - nonTransferTransactions.count

        guard !nonTransferTransactions.isEmpty else {
            #if DEBUG
            print("[RecapCalculator] \(key): found \(monthTransactions.count) total tx (\(transferCount) transfers, 0 non-transfers) -> rejected (no expense or income entries)")
            #endif
            return nil
        }

        #if DEBUG
        print("[RecapCalculator] \(key): found \(monthTransactions.count) total tx (\(nonTransferTransactions.count) non-transfers, \(transferCount) transfers) -> valid")
        #endif

        let expenses = nonTransferTransactions.filter { $0.kind == .expense }
        let incomes = nonTransferTransactions.filter { $0.kind == .income }

        let totalSpent = CurrencyFormatter.rounded(
            expenses.reduce(Decimal.zero) { $0 + $1.amount }
        )
        let totalIncome = CurrencyFormatter.rounded(
            incomes.reduce(Decimal.zero) { $0 + $1.amount }
        )
        let netAmount = CurrencyFormatter.rounded(totalIncome - totalSpent)

        // Previous month spending comparison using half-open [prevStart, monthStart)
        let prevMonthStart = calendar.date(byAdding: .month, value: -1, to: monthStart) ?? monthStart
        let previousMonthSpent = CurrencyFormatter.rounded(
            transactions.reduce(Decimal.zero) { partial, tx in
                guard tx.kind == .expense,
                      tx.date >= prevMonthStart && tx.date < monthStart else {
                    return partial
                }
                return partial + tx.amount
            }
        )

        let spentChangePercent: Int?
        if previousMonthSpent > .zero && totalSpent > .zero {
            let diff = totalSpent - previousMonthSpent
            let ratioNumber = NSDecimalNumber(decimal: diff)
                .dividing(by: NSDecimalNumber(decimal: previousMonthSpent))
                .multiplying(by: NSDecimalNumber(value: 100))
            let raw = ratioNumber.doubleValue
            if raw.isFinite && !raw.isNaN {
                spentChangePercent = Int(raw.rounded())
            } else {
                spentChangePercent = nil
            }
        } else {
            spentChangePercent = nil
        }

        // Top 3 expense categories
        var totalsByCategory: [ExpenseCategory: Decimal] = [:]
        for tx in expenses {
            let cat = tx.expenseCategory
            totalsByCategory[cat] = CurrencyFormatter.rounded((totalsByCategory[cat] ?? .zero) + tx.amount)
        }

        let topCategories: [RecapCategoryShare]
        if totalSpent > .zero {
            let totalSpentNum = NSDecimalNumber(decimal: totalSpent)
            topCategories = totalsByCategory
                .sorted { lhs, rhs in
                    if lhs.value != rhs.value {
                        return lhs.value > rhs.value
                    }
                    return lhs.key.displayName < rhs.key.displayName
                }
                .prefix(3)
                .map { category, amount in
                    let rawRatio = NSDecimalNumber(decimal: amount).dividing(by: totalSpentNum).doubleValue
                    let clamped = (rawRatio.isFinite && !rawRatio.isNaN) ? min(max(rawRatio, 0.0), 1.0) : 0.0
                    let percent = Int((clamped * 100.0).rounded())
                    return RecapCategoryShare(
                        category: category,
                        amount: amount,
                        percentage: percent,
                        shareFraction: clamped
                    )
                }
        } else {
            topCategories = []
        }

        let topCategory = topCategories.first?.category
        let personality = topCategory != nil ? personalityTitle(for: topCategory) : "The Saver"

        // Biggest single expense
        let biggestExpense: RecapBiggestExpense?
        if let maxTx = expenses.max(by: { lhs, rhs in
            if lhs.amount != rhs.amount {
                return lhs.amount < rhs.amount
            }
            return lhs.date < rhs.date
        }) {
            let trimmedTitle = maxTx.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedNote = maxTx.note.trimmingCharacters(in: .whitespacesAndNewlines)
            let label: String
            if !trimmedTitle.isEmpty {
                label = trimmedTitle
            } else if !trimmedNote.isEmpty {
                label = trimmedNote
            } else {
                label = maxTx.expenseCategory.displayName
            }

            let sharePct: Int
            if totalSpent > .zero {
                let raw = NSDecimalNumber(decimal: maxTx.amount)
                    .dividing(by: NSDecimalNumber(decimal: totalSpent))
                    .multiplying(by: NSDecimalNumber(value: 100))
                    .doubleValue
                sharePct = (raw.isFinite && !raw.isNaN) ? Int(raw.rounded()) : 0
            } else {
                sharePct = 0
            }

            biggestExpense = RecapBiggestExpense(
                displayTitle: label,
                category: maxTx.expenseCategory,
                amount: maxTx.amount,
                date: maxTx.date,
                shareOfMonthPercent: sharePct
            )
        } else {
            biggestExpense = nil
        }

        // Busiest spending day, calendar heat grid, weekday breakdown & weekday vs weekend share
        let daysInMonth = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 30
        let firstWeekday = calendar.component(.weekday, from: monthStart) // 1 = Sun ... 7 = Sat
        let firstWeekdayOffset = max(0, min(6, firstWeekday - 1))

        var spentByDayOfMonth: [Int: Decimal] = [:]
        var spentByWeekday: [Int: Decimal] = [:]
        var weekdaySpent: Decimal = .zero
        var weekendSpent: Decimal = .zero

        for tx in expenses {
            let dayNum = calendar.component(.day, from: tx.date)
            spentByDayOfMonth[dayNum] = CurrencyFormatter.rounded((spentByDayOfMonth[dayNum] ?? .zero) + tx.amount)

            let weekday = calendar.component(.weekday, from: tx.date)
            spentByWeekday[weekday] = CurrencyFormatter.rounded((spentByWeekday[weekday] ?? .zero) + tx.amount)

            if weekday == 1 || weekday == 7 {
                weekendSpent = CurrencyFormatter.rounded(weekendSpent + tx.amount)
            } else {
                weekdaySpent = CurrencyFormatter.rounded(weekdaySpent + tx.amount)
            }
        }

        var busiestDayNumber: Int?
        var busiestDayAmount: Decimal = .zero
        for (dayNum, amount) in spentByDayOfMonth {
            if amount > busiestDayAmount {
                busiestDayAmount = amount
                busiestDayNumber = dayNum
            } else if amount == busiestDayAmount, let current = busiestDayNumber, dayNum < current {
                busiestDayNumber = dayNum
            }
        }

        let busiestDay: Date?
        if let busiestDayNumber, busiestDayAmount > .zero {
            busiestDay = calendar.date(byAdding: .day, value: busiestDayNumber - 1, to: monthStart)
        } else {
            busiestDay = nil
        }

        let busiestDayNumForScale = busiestDayAmount > .zero ? NSDecimalNumber(decimal: busiestDayAmount) : nil
        let heatCells: [RecapDayHeatCell] = (1...daysInMonth).map { day in
            let amount = spentByDayOfMonth[day] ?? .zero
            let intensity: Double
            if amount > .zero, let maxNum = busiestDayNumForScale {
                let raw = NSDecimalNumber(decimal: amount).dividing(by: maxNum).doubleValue
                intensity = (raw.isFinite && !raw.isNaN) ? min(max(raw, 0.15), 1.0) : 0.0
            } else {
                intensity = 0.0
            }
            return RecapDayHeatCell(
                day: day,
                amount: amount,
                intensity: intensity,
                isBusiest: day == busiestDayNumber && busiestDayAmount > .zero
            )
        }

        let orderedWeekdays: [(Int, String, String)] = [
            (2, "M", "Monday"),
            (3, "T", "Tuesday"),
            (4, "W", "Wednesday"),
            (5, "T", "Thursday"),
            (6, "F", "Friday"),
            (7, "S", "Saturday"),
            (1, "S", "Sunday")
        ]
        let maxWeekdaySpent = orderedWeekdays
            .map { spentByWeekday[$0.0] ?? .zero }
            .max() ?? .zero
        let maxWeekdayNum = maxWeekdaySpent > .zero ? NSDecimalNumber(decimal: maxWeekdaySpent) : nil

        let weekdayTotals: [RecapWeekdayTotal] = orderedWeekdays.map { weekday, shortLabel, fullLabel in
            let amount = spentByWeekday[weekday] ?? .zero
            let fraction: Double
            if amount > .zero, let maxNum = maxWeekdayNum {
                let raw = NSDecimalNumber(decimal: amount).dividing(by: maxNum).doubleValue
                fraction = (raw.isFinite && !raw.isNaN) ? min(max(raw, 0.08), 1.0) : 0.0
            } else {
                fraction = 0.0
            }
            return RecapWeekdayTotal(
                weekday: weekday,
                shortLabel: shortLabel,
                fullLabel: fullLabel,
                amount: amount,
                relativeFraction: fraction
            )
        }

        let weekdaySharePercent: Int
        let weekendSharePercent: Int
        if totalSpent > .zero {
            let rawWeekday = NSDecimalNumber(decimal: weekdaySpent)
                .dividing(by: NSDecimalNumber(decimal: totalSpent))
                .multiplying(by: NSDecimalNumber(value: 100))
                .doubleValue
            let clampedWeekday = (rawWeekday.isFinite && !rawWeekday.isNaN) ? min(max(Int(rawWeekday.rounded()), 0), 100) : 0
            weekdaySharePercent = clampedWeekday
            weekendSharePercent = 100 - clampedWeekday
        } else {
            weekdaySharePercent = 0
            weekendSharePercent = 0
        }

        // Longest consecutive logging streak in the month
        let loggedDays = Set(monthTransactions.map { calendar.component(.day, from: $0.date) }).sorted()
        var longestStreak = 0
        var currentStreak = 0
        var previousDay: Int?
        for day in loggedDays {
            if let prev = previousDay, day == prev + 1 {
                currentStreak += 1
            } else {
                currentStreak = 1
            }
            if currentStreak > longestStreak {
                longestStreak = currentStreak
            }
            previousDay = day
        }

        let comps = calendar.dateComponents([.year, .month], from: monthStart)
        let year = comps.year ?? 2026
        let month = comps.month ?? 1
        let seed = (year * 31) + (month * 7)

        let monthName = monthStart.formatted(.dateTime.month(.wide))
        let monthYearLabel = monthStart.formatted(.dateTime.month(.wide).year())
        let currentMonthStart = AnalyticsCalculator.startOfMonth(for: referenceDate, calendar: calendar)
        let isCurrentMonth = calendar.isDate(monthStart, equalTo: currentMonthStart, toGranularity: .month)

        return RecapMonthData(
            monthStart: monthStart,
            monthKey: key,
            monthName: monthName,
            monthYearLabel: monthYearLabel,
            isCurrentMonth: isCurrentMonth,
            deterministicSeed: seed,
            totalSpent: totalSpent,
            totalIncome: totalIncome,
            netAmount: netAmount,
            previousMonthSpent: previousMonthSpent,
            spentChangePercent: spentChangePercent,
            topCategories: topCategories,
            topCategory: topCategory,
            personalityTitle: personality,
            biggestExpense: biggestExpense,
            busiestDay: busiestDay,
            busiestDayAmount: busiestDayAmount,
            weekdayTotals: weekdayTotals,
            weekdaySharePercent: weekdaySharePercent,
            weekendSharePercent: weekendSharePercent,
            calendarHeatCells: heatCells,
            firstWeekdayOffset: firstWeekdayOffset,
            transactionCount: nonTransferTransactions.count,
            loggingStreakDays: longestStreak
        )
    }

    /// Returns every month that has at least one non-transfer transaction (including the current month), newest first.
    static func availableMonths(
        from transactions: [Transaction],
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> [RecapMonthSummary] {
        let nonTransfers = transactions.filter { $0.kind != .transfer }
        let uniqueStarts = Set(
            nonTransfers.map { AnalyticsCalculator.startOfMonth(for: $0.date, calendar: calendar) }
        )
        .sorted(by: >)

        return uniqueStarts.compactMap { monthStart in
            guard let data = calculate(
                for: monthStart,
                transactions: transactions,
                referenceDate: referenceDate,
                calendar: calendar
            ) else {
                return nil
            }
            return RecapMonthSummary(
                monthStart: data.monthStart,
                monthKey: data.monthKey,
                monthName: data.monthName,
                monthYearLabel: data.monthYearLabel,
                isCurrentMonth: data.isCurrentMonth,
                totalSpent: data.totalSpent,
                totalIncome: data.totalIncome,
                transactionCount: data.transactionCount,
                topCategoryName: data.topCategory?.displayName,
                personalityTitle: data.personalityTitle
            )
        }
    }

    /// Returns a ready recap summary during the last 3 days of the current month
    /// or the first 7 days of the next month (for the previous month), if valid data exists.
    static func readyBannerSummary(
        from transactions: [Transaction],
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> RecapMonthSummary? {
        let currentMonthStart = AnalyticsCalculator.startOfMonth(for: referenceDate, calendar: calendar)
        let dayOfMonth = calendar.component(.day, from: referenceDate)
        let daysInMonth = calendar.range(of: .day, in: .month, for: currentMonthStart)?.count ?? 30

        let targetMonthStart: Date?
        if dayOfMonth <= 7 {
            targetMonthStart = AnalyticsCalculator.monthByAdding(-1, to: currentMonthStart, calendar: calendar)
        } else if dayOfMonth >= max(1, daysInMonth - 2) {
            targetMonthStart = currentMonthStart
        } else {
            targetMonthStart = nil
        }

        guard let targetMonthStart,
              let data = calculate(
                for: targetMonthStart,
                transactions: transactions,
                referenceDate: referenceDate,
                calendar: calendar
              ) else {
            return nil
        }

        return RecapMonthSummary(
            monthStart: data.monthStart,
            monthKey: data.monthKey,
            monthName: data.monthName,
            monthYearLabel: data.monthYearLabel,
            isCurrentMonth: data.isCurrentMonth,
            totalSpent: data.totalSpent,
            totalIncome: data.totalIncome,
            transactionCount: data.transactionCount,
            topCategoryName: data.topCategory?.displayName,
            personalityTitle: data.personalityTitle
        )
    }
}
