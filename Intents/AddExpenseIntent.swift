import AppIntents
import Foundation
import SwiftData

enum AddExpenseIntentError: Error, CustomLocalizedStringResourceConvertible {
    case invalidAmount
    case saveFailed

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .invalidAmount:
            return "Please enter an amount greater than ₱0.00."
        case .saveFailed:
            return "Could not save the expense to PaTrack."
        }
    }
}

struct AddExpenseIntent: AppIntent {
    static var title: LocalizedStringResource = "Add Expense"
    static var description = IntentDescription("Log a Philippine peso expense directly into PaTrack.")
    static var openAppWhenRun: Bool = false
    static var isDiscoverable: Bool = true

    @Parameter(
        title: "Category",
        requestValueDialog: IntentDialog("Which category is this expense for?")
    )
    var category: ExpenseCategoryAppEnum

    @Parameter(
        title: "Amount",
        requestValueDialog: IntentDialog("How much did you spend in pesos?")
    )
    var amount: Double

    @Parameter(
        title: "Account",
        default: QuickAccountAppEnum.cash
    )
    var account: QuickAccountAppEnum?

    static var parameterSummary: some ParameterSummary {
        Summary("Add ₱\(\.$amount) to \(\.$category)") {
            \.$account
        }
    }

    init() {}

    init(
        category: ExpenseCategoryAppEnum,
        amount: Double,
        account: QuickAccountAppEnum? = .cash
    ) {
        self.category = category
        self.amount = amount
        self.account = account
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard amount.isFinite, !amount.isNaN, amount > 0 else {
            throw AddExpenseIntentError.invalidAmount
        }

        let posixLocale = Locale(identifier: "en_US_POSIX")
        let formattedInput = String(format: "%.2f", locale: posixLocale, amount)
        guard let decimalAmount = CurrencyFormatter.parse(formattedInput),
              decimalAmount > .zero else {
            throw AddExpenseIntentError.invalidAmount
        }

        let context = PersistenceController.shared.mainContext
        let existingCount = (try? context.fetchCount(FetchDescriptor<Account>())) ?? 0
        if existingCount == 0 {
            SeedData.seedDefaultAccountsIfNeeded(in: context)
            SeedData.ensureMayaAndPayLaterIfNeeded(in: context)
        }

        var accounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []
        if accounts.isEmpty {
            let fallbackCash = Account(
                name: "Cash",
                iconName: "banknote.fill",
                colorHex: "#10B981",
                initialBalance: .zero,
                isDefault: true,
                sortOrder: 0
            )
            context.insert(fallbackCash)
            accounts = [fallbackCash]
        }

        let requestedAccountName = (account ?? .cash).accountName
        let targetAccount: Account
        if let resolved = resolveTargetAccount(named: requestedAccountName, from: accounts) {
            targetAccount = resolved
        } else {
            let emergencyCash = Account(
                name: "Cash",
                iconName: "banknote.fill",
                colorHex: "#10B981",
                initialBalance: .zero,
                isDefault: true,
                sortOrder: 0
            )
            context.insert(emergencyCash)
            targetAccount = emergencyCash
        }
        let expenseCategory = category.expenseCategory

        let transaction = Transaction(
            kind: .expense,
            amount: decimalAmount,
            categoryRawValue: expenseCategory.rawValue,
            title: "",
            note: "Quick add",
            date: Date(),
            accountNameSnapshot: targetAccount.name
        )

        context.insert(transaction)
        transaction.account = targetAccount

        do {
            try context.save()
        } catch {
            throw AddExpenseIntentError.saveFailed
        }

        let formattedPeso = CurrencyFormatter.format(decimalAmount)
        return .result(dialog: "Added \(formattedPeso) to \(expenseCategory.displayName)")
    }

    private func resolveTargetAccount(named requestedName: String, from accounts: [Account]) -> Account? {
        let activeAccounts = accounts.filter { !$0.isArchived }

        if let activeMatch = activeAccounts.first(where: {
            $0.name.localizedCaseInsensitiveCompare(requestedName) == .orderedSame
        }) {
            return activeMatch
        }

        if let defaultCash = BalanceCalculator.defaultAccount(from: accounts) {
            return defaultCash
        }

        if let anyCash = accounts.first(where: {
            $0.name.localizedCaseInsensitiveCompare("Cash") == .orderedSame
        }) {
            return anyCash
        }

        return accounts.first
    }
}
