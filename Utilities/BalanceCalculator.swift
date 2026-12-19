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

    static func totalBalance(
        accounts: [Account],
        transactions: [Transaction],
        includeArchived: Bool = false
    ) -> Decimal {
        let filteredAccounts = includeArchived ? accounts : accounts.filter { !$0.isArchived }
        let sum = filteredAccounts.reduce(Decimal.zero) { partial, account in
            partial + balance(for: account, transactions: transactions)
        }
        return CurrencyFormatter.rounded(sum)
    }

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

        return CurrencyFormatter.rounded(overdueInstallments + overdueDebts)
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

        if let explicitDefault = active.first(where: { $0.isDefault }) {
            return explicitDefault
        }
        if let cashAccount = active.first(where: { $0.name.localizedCaseInsensitiveCompare("Cash") == .orderedSame }) {
            return cashAccount
        }
        return active.first
    }
}
