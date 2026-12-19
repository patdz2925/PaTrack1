import Foundation
import SwiftData

enum SeedData {
    private static let seededDefaultAccountsKey = "PaTrack.hasSeededDefaultAccounts.v1"
    private static let addedMayaAndPayLaterKey = "PaTrack.hasAddedMayaAndPayLater.v1"

    /// Normal first-launch seeding: creates starter Cash, GCash, Maya Savings,
    /// and TikTok PayLater accounts once, without inserting sample transactions or debts.
    static func seedDefaultAccountsIfNeeded(
        in context: ModelContext,
        userDefaults: UserDefaults = .standard
    ) {
        let existingAccountsCount = (try? context.fetchCount(FetchDescriptor<Account>())) ?? 0
        if existingAccountsCount > 0 {
            if !userDefaults.bool(forKey: seededDefaultAccountsKey) {
                userDefaults.set(true, forKey: seededDefaultAccountsKey)
            }
            return
        }

        if userDefaults.bool(forKey: seededDefaultAccountsKey) {
            return
        }

        let now = Date()
        let cash = Account(
            name: "Cash",
            iconName: "banknote.fill",
            colorHex: "#10B981",
            initialBalance: .zero,
            isDefault: true,
            sortOrder: 0,
            createdAt: now
        )
        let gcash = Account(
            name: "GCash",
            iconName: "iphone",
            colorHex: "#2F7DE1",
            initialBalance: .zero,
            isDefault: false,
            sortOrder: 1,
            createdAt: now
        )
        let mayaSavings = Account(
            name: "Maya Savings",
            iconName: "building.columns.fill",
            colorHex: "#0D9488",
            initialBalance: .zero,
            isDefault: false,
            sortOrder: 2,
            createdAt: now
        )
        let tiktokPayLater = Account(
            name: "TikTok PayLater",
            iconName: "creditcard.fill",
            colorHex: "#8B5CF6",
            initialBalance: .zero,
            isDefault: false,
            sortOrder: 3,
            createdAt: now,
            isCreditLine: true,
            creditLimit: CurrencyFormatter.decimal(from: "3000.00"),
            dueDay: 0
        )

        context.insert(cash)
        context.insert(gcash)
        context.insert(mayaSavings)
        context.insert(tiktokPayLater)

        do {
            try context.save()
            userDefaults.set(true, forKey: seededDefaultAccountsKey)
            userDefaults.set(true, forKey: addedMayaAndPayLaterKey)
        } catch {
            assertionFailure("Failed to save default accounts: \(error)")
        }
    }

    /// One-time upgrade check for existing installs: adds Maya Savings and
    /// TikTok PayLater only if no account with that name exists, without modifying
    /// or duplicating any existing accounts or transactions.
    static func ensureMayaAndPayLaterIfNeeded(
        in context: ModelContext,
        userDefaults: UserDefaults = .standard
    ) {
        if userDefaults.bool(forKey: addedMayaAndPayLaterKey) {
            return
        }

        let existingAccounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []
        let existingNames = Set(
            existingAccounts.map {
                $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            }
        )

        let now = Date()
        var nextOrder = (existingAccounts.map(\.sortOrder).max() ?? 1) + 1
        var insertedAny = false

        if !existingNames.contains("maya savings") {
            let mayaSavings = Account(
                name: "Maya Savings",
                iconName: "building.columns.fill",
                colorHex: "#0D9488",
                initialBalance: .zero,
                isDefault: false,
                sortOrder: nextOrder,
                createdAt: now
            )
            context.insert(mayaSavings)
            nextOrder += 1
            insertedAny = true
        }

        if !existingNames.contains("tiktok paylater") {
            let tiktokPayLater = Account(
                name: "TikTok PayLater",
                iconName: "creditcard.fill",
                colorHex: "#8B5CF6",
                initialBalance: .zero,
                isDefault: false,
                sortOrder: nextOrder,
                createdAt: now,
                isCreditLine: true,
                creditLimit: CurrencyFormatter.decimal(from: "3000.00"),
                dueDay: 0
            )
            context.insert(tiktokPayLater)
            insertedAny = true
        }

        if insertedAny {
            do {
                try context.save()
            } catch {
                assertionFailure("Failed to add Maya Savings / TikTok PayLater: \(error)")
                return
            }
        }

        userDefaults.set(true, forKey: addedMayaAndPayLaterKey)
    }

    /// Used by the `-loadSampleData` launch argument: populates sample accounts,
    /// transactions, Utang, and installments only when the store is completely empty.
    static func seedSampleDataIfEmpty(in context: ModelContext) {
        let accountsCount = (try? context.fetchCount(FetchDescriptor<Account>())) ?? 0
        let transactionsCount = (try? context.fetchCount(FetchDescriptor<Transaction>())) ?? 0
        let debtsCount = (try? context.fetchCount(FetchDescriptor<Debt>())) ?? 0
        let installmentsCount = (try? context.fetchCount(FetchDescriptor<Installment>())) ?? 0

        guard accountsCount == 0,
              transactionsCount == 0,
              debtsCount == 0,
              installmentsCount == 0 else {
            return
        }

        seedSampleData(in: context)
    }

    /// Used by the `-loadMinimalData` launch argument: populates only 4 transactions
    /// in the current month (2 expenses in different categories, 1 income, 1 transfer)
    /// with no previous-month data, no Utang, and no installments.
    static func seedMinimalDataIfEmpty(
        in context: ModelContext,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) {
        let accountsCount = (try? context.fetchCount(FetchDescriptor<Account>())) ?? 0
        let transactionsCount = (try? context.fetchCount(FetchDescriptor<Transaction>())) ?? 0
        let debtsCount = (try? context.fetchCount(FetchDescriptor<Debt>())) ?? 0
        let installmentsCount = (try? context.fetchCount(FetchDescriptor<Installment>())) ?? 0

        guard accountsCount == 0,
              transactionsCount == 0,
              debtsCount == 0,
              installmentsCount == 0 else {
            return
        }

        let cash = Account(
            name: "Cash",
            iconName: "banknote.fill",
            colorHex: "#10B981",
            initialBalance: CurrencyFormatter.decimal(from: "1000.00"),
            isDefault: true,
            sortOrder: 0,
            createdAt: referenceDate
        )
        let gcash = Account(
            name: "GCash",
            iconName: "iphone",
            colorHex: "#2F7DE1",
            initialBalance: CurrencyFormatter.decimal(from: "2000.00"),
            isDefault: false,
            sortOrder: 1,
            createdAt: referenceDate
        )

        context.insert(cash)
        context.insert(gcash)

        let minimalTransactions: [(Transaction, Account)] = [
            (
                Transaction(
                    kind: .income,
                    amount: CurrencyFormatter.decimal(from: "2500.00"),
                    categoryRawValue: IncomeCategory.allowance.rawValue,
                    title: "Weekly Allowance",
                    note: "Allowance received",
                    date: dateInCurrentMonth(daysBeforeToday: 2, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: gcash.name
                ),
                gcash
            ),
            (
                Transaction(
                    kind: .transfer,
                    amount: CurrencyFormatter.decimal(from: "500.00"),
                    categoryRawValue: "Transfer",
                    title: "",
                    note: "Cash out",
                    date: dateInCurrentMonth(daysBeforeToday: 1, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: gcash.name,
                    destinationAccountUUID: cash.uuid,
                    destinationAccountName: cash.name
                ),
                gcash
            ),
            (
                Transaction(
                    kind: .expense,
                    amount: CurrencyFormatter.decimal(from: "185.00"),
                    categoryRawValue: ExpenseCategory.food.rawValue,
                    title: "Lunch Meal",
                    note: "Rice meal and drink",
                    date: dateInCurrentMonth(daysBeforeToday: 1, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: cash.name
                ),
                cash
            ),
            (
                Transaction(
                    kind: .expense,
                    amount: CurrencyFormatter.decimal(from: "65.00"),
                    categoryRawValue: ExpenseCategory.transport.rawValue,
                    title: "Commute Fare",
                    note: "Jeepney and train",
                    date: dateInCurrentMonth(daysBeforeToday: 0, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: cash.name
                ),
                cash
            )
        ]

        for (transaction, account) in minimalTransactions {
            context.insert(transaction)
            transaction.account = account
        }

        do {
            try context.save()
        } catch {
            assertionFailure("Failed to save minimal seed data: \(error)")
        }
    }

    static func seedSampleData(
        in context: ModelContext,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) {
        let cash = Account(
            name: "Cash",
            iconName: "banknote.fill",
            colorHex: "#10B981",
            initialBalance: CurrencyFormatter.decimal(from: "3500.00"),
            isDefault: true,
            sortOrder: 0,
            createdAt: referenceDate
        )

        let gcash = Account(
            name: "GCash",
            iconName: "iphone",
            colorHex: "#2F7DE1",
            initialBalance: CurrencyFormatter.decimal(from: "8200.00"),
            isDefault: false,
            sortOrder: 1,
            createdAt: referenceDate
        )

        let mayaSavings = Account(
            name: "Maya Savings",
            iconName: "building.columns.fill",
            colorHex: "#0D9488",
            initialBalance: CurrencyFormatter.decimal(from: "12000.00"),
            isDefault: false,
            sortOrder: 2,
            createdAt: referenceDate
        )

        let payLaterDueTarget = calendar.date(byAdding: .day, value: 4, to: referenceDate) ?? referenceDate
        let payLaterDueDay = calendar.component(.day, from: payLaterDueTarget)

        let tiktokPayLater = Account(
            name: "TikTok PayLater",
            iconName: "creditcard.fill",
            colorHex: "#8B5CF6",
            initialBalance: .zero,
            isDefault: false,
            sortOrder: 3,
            createdAt: referenceDate,
            isCreditLine: true,
            creditLimit: CurrencyFormatter.decimal(from: "3000.00"),
            dueDay: payLaterDueDay
        )

        context.insert(cash)
        context.insert(gcash)
        context.insert(mayaSavings)
        context.insert(tiktokPayLater)

        let transactions: [(Transaction, Account)] = [
            (
                Transaction(
                    kind: .income,
                    amount: CurrencyFormatter.decimal(from: "8000.00"),
                    categoryRawValue: IncomeCategory.allowance.rawValue,
                    title: "Monthly Allowance",
                    note: "Regular monthly budget",
                    date: dateInCurrentMonth(daysBeforeToday: 12, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: gcash.name
                ),
                gcash
            ),
            (
                Transaction(
                    kind: .income,
                    amount: CurrencyFormatter.decimal(from: "4500.00"),
                    categoryRawValue: IncomeCategory.salary.rawValue,
                    title: "Part-Time Payout",
                    note: "Weekend project",
                    date: dateInCurrentMonth(daysBeforeToday: 8, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: gcash.name
                ),
                gcash
            ),
            (
                Transaction(
                    kind: .transfer,
                    amount: CurrencyFormatter.decimal(from: "2000.00"),
                    categoryRawValue: "Transfer",
                    title: "",
                    note: "Cash-out for daily spending",
                    date: dateInCurrentMonth(daysBeforeToday: 7, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: gcash.name,
                    destinationAccountUUID: cash.uuid,
                    destinationAccountName: cash.name
                ),
                gcash
            ),
            (
                Transaction(
                    kind: .expense,
                    amount: CurrencyFormatter.decimal(from: "1420.75"),
                    categoryRawValue: ExpenseCategory.bills.rawValue,
                    title: "Electric Utility Share",
                    note: "Monthly bill",
                    date: dateInCurrentMonth(daysBeforeToday: 6, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: gcash.name
                ),
                gcash
            ),
            (
                Transaction(
                    kind: .income,
                    amount: CurrencyFormatter.decimal(from: "48.50"),
                    categoryRawValue: IncomeCategory.interest.rawValue,
                    title: "Savings Interest",
                    note: "Monthly interest earned",
                    date: dateInCurrentMonth(daysBeforeToday: 5, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: mayaSavings.name
                ),
                mayaSavings
            ),
            (
                Transaction(
                    kind: .expense,
                    amount: CurrencyFormatter.decimal(from: "650.00"),
                    categoryRawValue: ExpenseCategory.school.rawValue,
                    title: "Study Supplies",
                    note: "Notebooks and printing",
                    date: dateInCurrentMonth(daysBeforeToday: 4, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: cash.name
                ),
                cash
            ),
            (
                Transaction(
                    kind: .expense,
                    amount: CurrencyFormatter.decimal(from: "99.00"),
                    categoryRawValue: ExpenseCategory.loadAndData.rawValue,
                    title: "Prepaid Data Promo",
                    note: "7-day mobile data",
                    date: dateInCurrentMonth(daysBeforeToday: 3, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: gcash.name
                ),
                gcash
            ),
            (
                Transaction(
                    kind: .expense,
                    amount: CurrencyFormatter.decimal(from: "850.00"),
                    categoryRawValue: ExpenseCategory.shopping.rawValue,
                    title: "Phone Case & Cable",
                    note: "PayLater checkout",
                    date: dateInCurrentMonth(daysBeforeToday: 2, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: tiktokPayLater.name
                ),
                tiktokPayLater
            ),
            (
                Transaction(
                    kind: .expense,
                    amount: CurrencyFormatter.decimal(from: "329.00"),
                    categoryRawValue: ExpenseCategory.shopping.rawValue,
                    title: "",
                    note: "Canvas Tote Bag",
                    date: dateInCurrentMonth(daysBeforeToday: 2, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: tiktokPayLater.name
                ),
                tiktokPayLater
            ),
            (
                Transaction(
                    kind: .expense,
                    amount: CurrencyFormatter.decimal(from: "385.20"),
                    categoryRawValue: ExpenseCategory.shopping.rawValue,
                    title: "",
                    note: "Mini Desk Fan",
                    date: dateInCurrentMonth(daysBeforeToday: 1, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: tiktokPayLater.name
                ),
                tiktokPayLater
            ),
            (
                Transaction(
                    kind: .expense,
                    amount: CurrencyFormatter.decimal(from: "329.00"),
                    categoryRawValue: ExpenseCategory.shopping.rawValue,
                    title: "",
                    note: "Phone Stand",
                    date: dateInCurrentMonth(daysBeforeToday: 1, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: tiktokPayLater.name
                ),
                tiktokPayLater
            ),
            (
                Transaction(
                    kind: .expense,
                    amount: CurrencyFormatter.decimal(from: "185.00"),
                    categoryRawValue: ExpenseCategory.transport.rawValue,
                    title: "Commute & Fare",
                    note: "Round-trip commute",
                    date: dateInCurrentMonth(daysBeforeToday: 2, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: cash.name
                ),
                cash
            ),
            (
                Transaction(
                    kind: .expense,
                    amount: CurrencyFormatter.decimal(from: "245.50"),
                    categoryRawValue: ExpenseCategory.food.rawValue,
                    title: "Lunch Meal",
                    note: "Rice meal and drink",
                    date: dateInCurrentMonth(daysBeforeToday: 1, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: cash.name
                ),
                cash
            ),
            (
                Transaction(
                    kind: .expense,
                    amount: CurrencyFormatter.decimal(from: "165.00"),
                    categoryRawValue: ExpenseCategory.food.rawValue,
                    title: "Coffee & Pastry",
                    note: "Afternoon snack",
                    date: dateInCurrentMonth(daysBeforeToday: 0, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: cash.name
                ),
                cash
            ),
            // Previous month spending so Recap month-over-month comparison is populated
            (
                Transaction(
                    kind: .expense,
                    amount: CurrencyFormatter.decimal(from: "2250.00"),
                    categoryRawValue: ExpenseCategory.food.rawValue,
                    title: "Monthly Groceries & Meals",
                    note: "Last month food total",
                    date: dateInPreviousMonth(day: 10, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: gcash.name
                ),
                gcash
            ),
            (
                Transaction(
                    kind: .expense,
                    amount: CurrencyFormatter.decimal(from: "1680.00"),
                    categoryRawValue: ExpenseCategory.bills.rawValue,
                    title: "Internet & Utilities",
                    note: "Last month bills",
                    date: dateInPreviousMonth(day: 18, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: gcash.name
                ),
                gcash
            ),
            (
                Transaction(
                    kind: .income,
                    amount: CurrencyFormatter.decimal(from: "8000.00"),
                    categoryRawValue: IncomeCategory.allowance.rawValue,
                    title: "Monthly Allowance",
                    note: "Last month allowance",
                    date: dateInPreviousMonth(day: 2, referenceDate: referenceDate, calendar: calendar),
                    accountNameSnapshot: gcash.name
                ),
                gcash
            )
        ]

        for (transaction, account) in transactions {
            context.insert(transaction)
            transaction.account = account
        }

        // Sample Utang (Debts & Repayments)
        let payableDueDate = calendar.date(byAdding: .day, value: 10, to: referenceDate)
        let debtIOwe = Debt(
            direction: .iOwe,
            personName: "Miguel Santos",
            totalAmount: CurrencyFormatter.decimal(from: "1500.00"),
            note: "Group dinner split",
            dueDate: payableDueDate,
            createdAt: calendar.date(byAdding: .day, value: -14, to: referenceDate) ?? referenceDate
        )
        let repaymentIOwe = Repayment(
            amount: CurrencyFormatter.decimal(from: "500.00"),
            date: calendar.date(byAdding: .day, value: -3, to: referenceDate) ?? referenceDate,
            note: "First partial payment",
            accountUUID: gcash.uuid,
            accountNameSnapshot: gcash.name
        )

        context.insert(debtIOwe)
        context.insert(repaymentIOwe)
        repaymentIOwe.debt = debtIOwe

        let receivableDueDate = calendar.date(byAdding: .day, value: 6, to: referenceDate)
        let debtOwedToMe = Debt(
            direction: .owedToMe,
            personName: "Claire Reyes",
            totalAmount: CurrencyFormatter.decimal(from: "900.00"),
            note: "Shared event tickets",
            dueDate: receivableDueDate,
            createdAt: calendar.date(byAdding: .day, value: -10, to: referenceDate) ?? referenceDate
        )
        let repaymentOwedToMe = Repayment(
            amount: CurrencyFormatter.decimal(from: "300.00"),
            date: calendar.date(byAdding: .day, value: -2, to: referenceDate) ?? referenceDate,
            note: "Paid in cash",
            accountUUID: cash.uuid,
            accountNameSnapshot: cash.name
        )

        context.insert(debtOwedToMe)
        context.insert(repaymentOwedToMe)
        repaymentOwedToMe.debt = debtOwedToMe

        // Sample Installments (1 active on-track, 1 overdue)
        let upcomingTarget = calendar.date(byAdding: .day, value: 8, to: referenceDate) ?? referenceDate
        let upcomingDueDay = calendar.component(.day, from: upcomingTarget)
        let upcomingStart = calendar.date(byAdding: .month, value: -1, to: upcomingTarget) ?? referenceDate

        let onTrackInstallment = Installment(
            itemName: "Wireless Earbuds",
            storeName: "Online Market",
            iconName: "headphones",
            totalAmount: CurrencyFormatter.decimal(from: "4800.00"),
            totalPayments: 4,
            paidPayments: 1,
            dueDayOfMonth: upcomingDueDay,
            startDate: upcomingStart,
            lastPaidDate: upcomingStart,
            category: .shopping,
            defaultAccountUUID: gcash.uuid,
            note: "0% installment plan"
        )

        let overdueTarget = calendar.date(byAdding: .day, value: -5, to: referenceDate) ?? referenceDate
        let overdueDueDay = calendar.component(.day, from: overdueTarget)
        let overdueStart = calendar.date(byAdding: .month, value: -2, to: overdueTarget) ?? referenceDate

        let overdueInstallment = Installment(
            itemName: "Mechanical Keyboard",
            storeName: "Tech Store",
            iconName: "keyboard.fill",
            totalAmount: CurrencyFormatter.decimal(from: "3600.00"),
            totalPayments: 6,
            paidPayments: 2,
            dueDayOfMonth: overdueDueDay,
            startDate: overdueStart,
            lastPaidDate: calendar.date(byAdding: .month, value: -1, to: overdueTarget),
            category: .shopping,
            defaultAccountUUID: gcash.uuid,
            note: "Desk setup upgrade"
        )

        let payLaterStartComps = calendar.dateComponents([.year, .month], from: payLaterDueTarget)
        let payLaterStart = calendar.date(from: payLaterStartComps) ?? referenceDate

        let payLaterInstallment = Installment(
            itemName: "Phone Case & Cable",
            storeName: "Online Market",
            iconName: "iphone",
            totalAmount: CurrencyFormatter.decimal(from: "850.00"),
            totalPayments: 3,
            paidPayments: 0,
            dueDayOfMonth: payLaterDueDay,
            startDate: payLaterStart,
            category: .shopping,
            defaultAccountUUID: gcash.uuid,
            note: "PayLater 3-month split",
            paidWithPayLater: true,
            payLaterAccountUUID: tiktokPayLater.uuid,
            monthlyFee: CurrencyFormatter.decimal(from: "25.00")
        )

        // PayLater calculator self-check sample plans (6% flat monthly rate)
        let calc1 = PayLaterInstallmentCalculator.calculate(
            price: CurrencyFormatter.decimal(from: "329.00"),
            months: 3,
            flatMonthlyRatePercent: Decimal(6)
        )
        let payLaterSample1 = Installment(
            itemName: "Canvas Tote Bag",
            storeName: "TikTok Shop",
            iconName: "bag.fill",
            totalAmount: calc1.originalPrice,
            totalPayments: calc1.months,
            paidPayments: 0,
            dueDayOfMonth: payLaterDueDay,
            startDate: payLaterStart,
            category: .shopping,
            defaultAccountUUID: gcash.uuid,
            note: "3-month PayLater plan (6%/mo)",
            paidWithPayLater: true,
            payLaterAccountUUID: tiktokPayLater.uuid,
            flatMonthlyRate: calc1.flatMonthlyRatePercent,
            monthlyPaymentTotal: calc1.monthlyPayment
        )

        let calc2 = PayLaterInstallmentCalculator.calculate(
            price: CurrencyFormatter.decimal(from: "385.20"),
            months: 3,
            flatMonthlyRatePercent: Decimal(6)
        )
        let payLaterSample2 = Installment(
            itemName: "Mini Desk Fan",
            storeName: "TikTok Shop",
            iconName: "bag.fill",
            totalAmount: calc2.originalPrice,
            totalPayments: calc2.months,
            paidPayments: 0,
            dueDayOfMonth: payLaterDueDay,
            startDate: payLaterStart,
            category: .shopping,
            defaultAccountUUID: gcash.uuid,
            note: "3-month PayLater plan (6%/mo)",
            paidWithPayLater: true,
            payLaterAccountUUID: tiktokPayLater.uuid,
            flatMonthlyRate: calc2.flatMonthlyRatePercent,
            monthlyPaymentTotal: calc2.monthlyPayment
        )

        let calc3 = PayLaterInstallmentCalculator.calculate(
            price: CurrencyFormatter.decimal(from: "329.00"),
            months: 1,
            flatMonthlyRatePercent: Decimal(6)
        )
        let payLaterSample3 = Installment(
            itemName: "Phone Stand",
            storeName: "TikTok Shop",
            iconName: "iphone",
            totalAmount: calc3.originalPrice,
            totalPayments: calc3.months,
            paidPayments: 0,
            dueDayOfMonth: payLaterDueDay,
            startDate: payLaterStart,
            category: .shopping,
            defaultAccountUUID: gcash.uuid,
            note: "1-month PayLater plan (6%/mo)",
            paidWithPayLater: true,
            payLaterAccountUUID: tiktokPayLater.uuid,
            flatMonthlyRate: calc3.flatMonthlyRatePercent,
            monthlyPaymentTotal: calc3.monthlyPayment
        )

        context.insert(onTrackInstallment)
        context.insert(overdueInstallment)
        context.insert(payLaterInstallment)
        context.insert(payLaterSample1)
        context.insert(payLaterSample2)
        context.insert(payLaterSample3)

        do {
            try context.save()
        } catch {
            assertionFailure("Failed to save seed data: \(error)")
        }
    }

    private static func dateInCurrentMonth(
        daysBeforeToday: Int,
        referenceDate: Date,
        calendar: Calendar
    ) -> Date {
        let components = calendar.dateComponents([.year, .month], from: referenceDate)
        let startOfMonth = calendar.date(from: components) ?? referenceDate
        let target = calendar.date(byAdding: .day, value: -max(0, daysBeforeToday), to: referenceDate) ?? referenceDate
        return target < startOfMonth ? startOfMonth : target
    }

    private static func dateInPreviousMonth(
        day: Int,
        referenceDate: Date,
        calendar: Calendar
    ) -> Date {
        let currentStart = AnalyticsCalculator.startOfMonth(for: referenceDate, calendar: calendar)
        let prevStart = AnalyticsCalculator.monthByAdding(-1, to: currentStart, calendar: calendar)
        let maxDay = calendar.range(of: .day, in: .month, for: prevStart)?.count ?? 28
        let clamped = min(max(1, day), maxDay)
        return calendar.date(byAdding: .day, value: clamped - 1, to: prevStart) ?? prevStart
    }
}
