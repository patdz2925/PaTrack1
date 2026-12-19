import Foundation
import SwiftData

struct PayLaterDueSummary {
    let activePlans: [Installment]
    let duePlans: [Installment]
    let totalDueThisMonth: Decimal
    let totalPrincipalDue: Decimal
    let totalFeesDue: Decimal
    let nextDueDate: Date?
    let activePlansRemaining: Decimal
    let owedBalance: Decimal

    var hasConsistencyMismatch: Bool {
        !activePlans.isEmpty && CurrencyFormatter.rounded(owedBalance) != CurrencyFormatter.rounded(activePlansRemaining)
    }
}

enum InstallmentPaymentError: LocalizedError {
    case alreadyCompleted
    case missingPayLaterAccount
    case invalidSourceAccount

    var errorDescription: String? {
        switch self {
        case .alreadyCompleted:
            return "This installment plan is already paid off."
        case .missingPayLaterAccount:
            return "Could not find the TikTok PayLater account to receive this transfer."
        case .invalidSourceAccount:
            return "Please select a non-credit-line wallet account as the payment source."
        }
    }
}

enum InstallmentPaymentHelper {
    static func payLaterAccount(for installment: Installment? = nil, in accounts: [Account]) -> Account? {
        if let targetUUID = installment?.payLaterAccountUUID,
           let match = accounts.first(where: { $0.uuid == targetUUID }) {
            return match
        }
        let activeCreditLines = accounts.filter { !$0.isArchived && $0.isCreditLine }
        if let named = activeCreditLines.first(where: {
            $0.name.localizedCaseInsensitiveContains("paylater")
        }) {
            return named
        }
        if let firstCredit = activeCreditLines.first {
            return firstCredit
        }
        return accounts.first(where: { $0.isCreditLine })
    }

    static func dueSummary(
        for payLaterAccount: Account,
        installments: [Installment],
        transactions: [Transaction],
        asOf referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> PayLaterDueSummary {
        let activePlans = installments
            .filter { plan in
                plan.paidWithPayLater
                    && !plan.isCompleted
                    && (plan.payLaterAccountUUID == nil || plan.payLaterAccountUUID == payLaterAccount.uuid)
            }
            .sorted { lhs, rhs in
                let lhsOverdue = lhs.isOverdue(asOf: referenceDate, calendar: calendar)
                let rhsOverdue = rhs.isOverdue(asOf: referenceDate, calendar: calendar)
                if lhsOverdue != rhsOverdue {
                    return lhsOverdue && !rhsOverdue
                }
                if let lhsDue = lhs.nextDueDate(calendar: calendar),
                   let rhsDue = rhs.nextDueDate(calendar: calendar),
                   lhsDue != rhsDue {
                    return lhsDue < rhsDue
                }
                return lhs.createdAt < rhs.createdAt
            }

        let duePlans = activePlans.filter {
            $0.isDueThisMonthOrOverdue(asOf: referenceDate, calendar: calendar)
        }

        let totalPrincipalDue = CurrencyFormatter.rounded(
            duePlans.reduce(Decimal.zero) { $0 + $1.nextPaymentAmount }
        )
        let totalFeesDue = CurrencyFormatter.rounded(
            duePlans.reduce(Decimal.zero) { $0 + $1.nextPaymentExtraAmount }
        )
        let totalDueThisMonth = CurrencyFormatter.rounded(
            duePlans.reduce(Decimal.zero) { $0 + $1.nextPaymentTotalWithFee }
        )

        let nextDueDate = duePlans.compactMap { $0.nextDueDate(calendar: calendar) }.min()
            ?? activePlans.compactMap { $0.nextDueDate(calendar: calendar) }.min()

        let activePlansRemaining = CurrencyFormatter.rounded(
            activePlans.reduce(Decimal.zero) { $0 + $1.remainingAmount }
        )
        let owedBalance = BalanceCalculator.creditLineOwed(
            for: payLaterAccount,
            transactions: transactions
        )

        return PayLaterDueSummary(
            activePlans: activePlans,
            duePlans: duePlans,
            totalDueThisMonth: totalDueThisMonth,
            totalPrincipalDue: totalPrincipalDue,
            totalFeesDue: totalFeesDue,
            nextDueDate: nextDueDate,
            activePlansRemaining: activePlansRemaining,
            owedBalance: owedBalance
        )
    }

    /// Creates the payment transaction(s) and advances the installment progress without calling `save()`,
    /// allowing single payments and batch "Pay all due" operations to commit atomically.
    @MainActor
    static func stagePayment(
        for installment: Installment,
        sourceAccount: Account,
        allAccounts: [Account],
        in context: ModelContext,
        date: Date = Date()
    ) throws -> [Transaction] {
        guard !installment.isCompleted else {
            throw InstallmentPaymentError.alreadyCompleted
        }

        let paidStep = min(installment.safePaidPayments + 1, installment.safeTotalPayments)
        let principalAmount = installment.nextPaymentAmount
        let stepNote = "\(installment.itemName) \(paidStep) of \(installment.safeTotalPayments)"

        var created: [Transaction] = []

        if installment.paidWithPayLater {
            guard !sourceAccount.isCreditLine else {
                throw InstallmentPaymentError.invalidSourceAccount
            }
            guard let payLater = payLaterAccount(for: installment, in: allAccounts),
                  payLater.uuid != sourceAccount.uuid else {
                throw InstallmentPaymentError.missingPayLaterAccount
            }

            // Principal transfer from source wallet to PayLater (not an expense)
            let transfer = Transaction(
                kind: .transfer,
                amount: principalAmount,
                categoryRawValue: "Transfer",
                title: "",
                note: stepNote,
                date: date,
                accountNameSnapshot: sourceAccount.name,
                destinationAccountUUID: payLater.uuid,
                destinationAccountName: payLater.name,
                linkedInstallmentUUID: installment.uuid
            )
            context.insert(transfer)
            transfer.account = sourceAccount
            created.append(transfer)

            if installment.hasComputedMonthlyTotal {
                // Plans with monthlyPaymentTotal > 0 ignore legacy monthlyFee and log interest as Bills expense
                let interestAmount = installment.nextPaymentInterestAmount
                if interestAmount > .zero {
                    let interestExpense = Transaction(
                        kind: .expense,
                        amount: interestAmount,
                        categoryRawValue: ExpenseCategory.bills.rawValue,
                        title: "",
                        note: "\(installment.itemName) interest",
                        date: date,
                        accountNameSnapshot: sourceAccount.name,
                        linkedInstallmentUUID: installment.uuid
                    )
                    context.insert(interestExpense)
                    interestExpense.account = sourceAccount
                    created.append(interestExpense)
                }
            } else {
                // Legacy behavior when monthlyPaymentTotal == 0: optional separate expense for monthly fee
                let feeAmount = installment.safeMonthlyFee
                if feeAmount > .zero {
                    let feeExpense = Transaction(
                        kind: .expense,
                        amount: feeAmount,
                        categoryRawValue: ExpenseCategory.bills.rawValue,
                        title: "",
                        note: "\(installment.itemName) fee",
                        date: date,
                        accountNameSnapshot: sourceAccount.name,
                        linkedInstallmentUUID: installment.uuid
                    )
                    context.insert(feeExpense)
                    feeExpense.account = sourceAccount
                    created.append(feeExpense)
                }
            }
        } else {
            // Existing behavior for non-PayLater installments
            let expense = Transaction(
                kind: .expense,
                amount: principalAmount,
                categoryRawValue: ExpenseCategory.shopping.rawValue,
                title: "",
                note: stepNote,
                date: date,
                accountNameSnapshot: sourceAccount.name,
                linkedInstallmentUUID: installment.uuid
            )
            context.insert(expense)
            expense.account = sourceAccount
            created.append(expense)
        }

        installment.paidPayments = paidStep
        installment.lastPaidDate = date
        installment.defaultAccountUUID = sourceAccount.uuid

        return created
    }

    /// Undoes the latest payment on an installment, removing both the transfer and
    /// fee expense for PayLater plans (or the shopping expense for regular plans).
    @MainActor
    static func undoLastPayment(
        for installment: Installment,
        transactions: [Transaction],
        in context: ModelContext
    ) throws {
        let currentPaid = installment.safePaidPayments
        guard currentPaid > 0 else { return }

        let linked = transactions
            .filter { $0.linkedInstallmentUUID == installment.uuid }
            .sorted { lhs, rhs in
                if lhs.createdAt != rhs.createdAt {
                    return lhs.createdAt > rhs.createdAt
                }
                return lhs.date > rhs.date
            }

        let expectedStepNote = "\(installment.itemName) \(currentPaid) of \(installment.safeTotalPayments)"
        var deletedUUIDs = Set<UUID>()

        if installment.paidWithPayLater {
            let transfers = linked.filter { $0.kind == .transfer }
            let targetTransfer = transfers.first(where: { $0.note == expectedStepNote }) ?? transfers.first

            if let targetTransfer {
                context.delete(targetTransfer)
                deletedUUIDs.insert(targetTransfer.uuid)
            }

            let interestNote = "\(installment.itemName) interest"
            let feeNote = "\(installment.itemName) fee"
            let extraExpenses = linked.filter {
                $0.kind == .expense
                    && $0.categoryRawValue == ExpenseCategory.bills.rawValue
                    && ($0.note == interestNote || $0.note == feeNote)
            }

            let targetExtra: Transaction?
            if let targetTransfer {
                targetExtra = extraExpenses.min { lhs, rhs in
                    abs(lhs.createdAt.timeIntervalSince(targetTransfer.createdAt))
                        < abs(rhs.createdAt.timeIntervalSince(targetTransfer.createdAt))
                }
            } else {
                targetExtra = extraExpenses.first
            }

            if let targetExtra {
                context.delete(targetExtra)
                deletedUUIDs.insert(targetExtra.uuid)
            }
        } else {
            let targetExpense = linked.first(where: { $0.kind == .expense && $0.note == expectedStepNote })
                ?? linked.first(where: { $0.kind == .expense })
            if let targetExpense {
                context.delete(targetExpense)
                deletedUUIDs.insert(targetExpense.uuid)
            }
        }

        let newPaidCount = max(0, currentPaid - 1)
        installment.paidPayments = newPaidCount
        if newPaidCount == 0 {
            installment.lastPaidDate = nil
        } else {
            let remainingPrincipal = linked.filter { tx in
                guard !deletedUUIDs.contains(tx.uuid) else { return false }
                return installment.paidWithPayLater ? tx.kind == .transfer : tx.kind == .expense
            }
            installment.lastPaidDate = remainingPrincipal.first?.date
        }

        try context.save()
        NotificationScheduler.shared.scheduleDebouncedRebuild()
    }
}
