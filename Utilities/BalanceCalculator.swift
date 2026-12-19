import Foundation

enum BalanceCalculator {
    static func balance(for account: Account, transactions: [Transaction]) -> Decimal {
        var total = account.initialBalance

        for transaction in transactions {
            switch transaction.kind {
            case .income:
                if transaction.account?.uuid == account.uuid {
                    total += transaction.amount
                }
            case .expense:
                if transaction.account?.uuid == account.uuid {
                    total -= transaction.amount
                }
            case .transfer:
                if transaction.account?.uuid == account.uuid {
                    total -= transaction.amount
                }
                if transaction.destinationAccountUUID == account.uuid {
                    total += transaction.amount
                }
            }
        }

        return CurrencyFormatter.rounded(total)
    }

    /// Total balance across wallet/savings accounts, excluding credit-line accounts.
    static func totalBalance(
        accounts: [Account],
        transactions: [Transaction],
        includeArchived: Bool = false
    ) -> Decimal {
        let filteredAccounts = (includeArchived ? accounts : accounts.filter { !$0.isArchived })
            .filter { !$0.isCreditLine }
        let sum = filteredAccounts.reduce(Decimal.zero) { partial, account in
            partial + balance(for: account, transactions: transactions)
        }
        return CurrencyFormatter.rounded(sum)
    }

    // MARK: - Credit Line Helpers

    static func creditLineOwed(for account: Account, transactions: [Transaction]) -> Decimal {
        guard account.isCreditLine else { return .zero }
        let current = balance(for: account, transactions: transactions)
        return current < .zero ? CurrencyFormatter.rounded(-current) : .zero
    }

    static func creditLineAvailable(for account: Account, transactions: [Transaction]) -> Decimal {
        guard account.isCreditLine else { return .zero }
        let owed = creditLineOwed(for: account, transactions: transactions)
        let available = account.creditLimit - owed
        return available > .zero ? CurrencyFormatter.rounded(available) : .zero
    }

    /// Normalized 0.0...1.0 usage ratio for UI progress indicators only.
    static func creditLineUsageFraction(for account: Account, transactions: [Transaction]) -> Double {
        guard account.isCreditLine, account.creditLimit > .zero else { return 0.0 }
        let owed = creditLineOwed(for: account, transactions: transactions)
        guard owed > .zero else { return 0.0 }
        let owedNumber = NSDecimalNumber(decimal: owed)
        let limitNumber = NSDecimalNumber(decimal: account.creditLimit)
        let ratio = owedNumber.dividing(by: limitNumber).doubleValue
        guard ratio.isFinite, !ratio.isNaN else { return 0.0 }
        return min(max(ratio, 0.0), 1.0)
    }

    static func isCreditLineOverdue(
        _ account: Account,
        transactions: [Transaction],
        asOf referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        guard account.isCreditLine, !account.isArchived else { return false }
        let dueDay = account.safeDueDay
        guard dueDay > 0 else { return false }
        let owed = creditLineOwed(for: account, transactions: transactions)
        guard owed > .zero else { return false }

        let components = calendar.dateComponents([.year, .month, .day], from: referenceDate)
        let currentDay = components.day ?? 1
        var firstOfMonthComponents = DateComponents()
        firstOfMonthComponents.year = components.year
        firstOfMonthComponents.month = components.month
        firstOfMonthComponents.day = 1
        let firstOfMonth = calendar.date(from: firstOfMonthComponents) ?? referenceDate
        let daysInMonth = calendar.range(of: .day, in: .month, for: firstOfMonth)?.count ?? 28
        let clampedDueDay = min(dueDay, daysInMonth)

        return currentDay > clampedDueDay
    }

    static func totalCreditLineOwed(
        accounts: [Account],
        transactions: [Transaction],
        includeArchived: Bool = false
    ) -> Decimal {
        let filtered = (includeArchived ? accounts : accounts.filter { !$0.isArchived })
            .filter { $0.isCreditLine }
        let sum = filtered.reduce(Decimal.zero) { partial, account in
            partial + creditLineOwed(for: account, transactions: transactions)
        }
        return CurrencyFormatter.rounded(sum)
    }

    static func totalCreditLineOverdue(
        accounts: [Account],
        transactions: [Transaction],
        installments: [Installment] = [],
        asOf referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> Decimal {
        let sum = accounts.reduce(Decimal.zero) { partial, account in
            guard isCreditLineOverdue(account, transactions: transactions, asOf: referenceDate, calendar: calendar) else {
                return partial
            }

            let owed = creditLineOwed(for: account, transactions: transactions)

            // Avoid double-counting balances already covered by active PayLater installment plans
            let coveredByPlans = installments.reduce(Decimal.zero) { planSum, plan in
                guard plan.paidWithPayLater,
                      !plan.isCompleted,
                      (plan.payLaterAccountUUID == nil || plan.payLaterAccountUUID == account.uuid) else {
                    return planSum
                }
                return planSum + plan.remainingAmount
            }

            let uncoveredOwed = owed - coveredByPlans
            guard uncoveredOwed > .zero else { return partial }
            return partial + uncoveredOwed
        }
        return CurrencyFormatter.rounded(sum)
    }

    // MARK: - Monthly & Overdue Totals

    static func monthlySpent(
        transactions: [Transaction],
        monthOf referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> Decimal {
        let sum = transactions.reduce(Decimal.zero) { partial, transaction in
            guard transaction.kind == .expense,
                  calendar.isDate(transaction.date, equalTo: referenceDate, toGranularity: .month) else {
                return partial
            }
            return partial + transaction.amount
        }
        return CurrencyFormatter.rounded(sum)
    }

    static func monthlyIncome(
        transactions: [Transaction],
        monthOf referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> Decimal {
        let sum = transactions.reduce(Decimal.zero) { partial, transaction in
            guard transaction.kind == .income,
                  calendar.isDate(transaction.date, equalTo: referenceDate, toGranularity: .month) else {
                return partial
            }
            return partial + transaction.amount
        }
        return CurrencyFormatter.rounded(sum)
    }

    static func totalOverdue(
        installments: [Installment],
        debts: [Debt],
        accounts: [Account] = [],
        transactions: [Transaction] = [],
        asOf referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> Decimal {
        let overdueInstallments = installments.reduce(Decimal.zero) { partial, installment in
            partial + installment.overdueAmount(asOf: referenceDate, calendar: calendar)
        }

        let overdueDebts = debts.reduce(Decimal.zero) { partial, debt in
            guard debt.direction == .iOwe,
                  debt.isOverdue(asOf: referenceDate, calendar: calendar) else {
                return partial
            }
            return partial + debt.remainingBalance
        }

        let overdueCreditLines = totalCreditLineOverdue(
            accounts: accounts,
            transactions: transactions,
            installments: installments,
            asOf: referenceDate,
            calendar: calendar
        )

        return CurrencyFormatter.rounded(overdueInstallments + overdueDebts + overdueCreditLines)
    }

    static func defaultAccount(from accounts: [Account]) -> Account? {
        let active = accounts
            .filter { !$0.isArchived }
            .sorted { lhs, rhs in
                if lhs.sortOrder != rhs.sortOrder {
                    return lhs.sortOrder < rhs.sortOrder
                }
                return lhs.createdAt < rhs.createdAt
            }

        let nonCredit = active.filter { !$0.isCreditLine }

        if let explicitDefault = nonCredit.first(where: { $0.isDefault }) {
            return explicitDefault
        }
        if let cashAccount = nonCredit.first(where: { $0.name.localizedCaseInsensitiveCompare("Cash") == .orderedSame }) {
            return cashAccount
        }
        return nonCredit.first ?? active.first
    }
}
