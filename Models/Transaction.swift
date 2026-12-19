import Foundation
import SwiftData

@Model
final class Transaction {
    var uuid: UUID = UUID()
    var kindRawValue: String = TransactionKind.expense.rawValue
    var amount: Decimal = 0
    var categoryRawValue: String = ExpenseCategory.others.rawValue
    var title: String = ""
    var note: String = ""
    var date: Date = Date()
    var account: Account?
    var accountNameSnapshot: String = ""
    var destinationAccountUUID: UUID?
    var destinationAccountName: String = ""
    var linkedInstallmentUUID: UUID?
    var linkedDebtUUID: UUID?
    var linkedRepaymentUUID: UUID?
    var createdAt: Date = Date()

    init(
        uuid: UUID = UUID(),
        kind: TransactionKind = .expense,
        amount: Decimal,
        categoryRawValue: String = ExpenseCategory.others.rawValue,
        title: String = "",
        note: String = "",
        date: Date = Date(),
        account: Account? = nil,
        accountNameSnapshot: String = "",
        destinationAccountUUID: UUID? = nil,
        destinationAccountName: String = "",
        linkedInstallmentUUID: UUID? = nil,
        linkedDebtUUID: UUID? = nil,
        linkedRepaymentUUID: UUID? = nil,
        createdAt: Date = Date()
    ) {
        self.uuid = uuid
        self.kindRawValue = kind.rawValue
        self.amount = CurrencyFormatter.nonNegative(amount)
        self.categoryRawValue = categoryRawValue
        self.title = title
        self.note = note
        self.date = date
        self.account = account
        self.accountNameSnapshot = accountNameSnapshot.isEmpty ? (account?.name ?? "") : accountNameSnapshot
        self.destinationAccountUUID = destinationAccountUUID
        self.destinationAccountName = destinationAccountName
        self.linkedInstallmentUUID = linkedInstallmentUUID
        self.linkedDebtUUID = linkedDebtUUID
        self.linkedRepaymentUUID = linkedRepaymentUUID
        self.createdAt = createdAt
    }

    var kind: TransactionKind {
        get { TransactionKind(rawValue: kindRawValue) ?? .expense }
        set { kindRawValue = newValue.rawValue }
    }

    var expenseCategory: ExpenseCategory {
        get { ExpenseCategory(rawValue: categoryRawValue) ?? .others }
        set { categoryRawValue = newValue.rawValue }
    }

    var incomeCategory: IncomeCategory {
        get { IncomeCategory(rawValue: categoryRawValue) ?? .others }
        set { categoryRawValue = newValue.rawValue }
    }

    var categoryDisplayName: String {
        switch kind {
        case .expense:
            return expenseCategory.displayName
        case .income:
            return incomeCategory.displayName
        case .transfer:
            return "Transfer"
        }
    }

    var iconName: String {
        switch kind {
        case .expense:
            return expenseCategory.iconName
        case .income:
            return incomeCategory.iconName
        case .transfer:
            return "arrow.left.arrow.right"
        }
    }

    var accentColorHex: String {
        switch kind {
        case .expense:
            return expenseCategory.colorHex
        case .income:
            return incomeCategory.colorHex
        case .transfer:
            return "#3B82F6"
        }
    }

    var signedAmount: Decimal {
        switch kind {
        case .expense:
            return -amount
        case .income, .transfer:
            return amount
        }
    }

    var sourceAccountName: String {
        if let accountName = account?.name, !accountName.isEmpty {
            return accountName
        }
        return accountNameSnapshot.isEmpty ? "Account" : accountNameSnapshot
    }

    func resolvedDestinationName(in accounts: [Account]) -> String {
        if let destinationUUID = destinationAccountUUID,
           let match = accounts.first(where: { $0.uuid == destinationUUID }) {
            return match.name
        }
        return destinationAccountName.isEmpty ? "Account" : destinationAccountName
    }

    func displayTitle(accounts: [Account] = []) -> String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTitle.isEmpty {
            return trimmedTitle
        }
        if kind == .transfer {
            let destination = resolvedDestinationName(in: accounts)
            return "\(sourceAccountName) → \(destination)"
        }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedNote.isEmpty {
            return trimmedNote
        }
        return categoryDisplayName
    }

    func accountSubtitle(accounts: [Account] = []) -> String {
        if kind == .transfer {
            let destination = resolvedDestinationName(in: accounts)
            return "\(sourceAccountName) → \(destination)"
        }
        return sourceAccountName
    }
}
