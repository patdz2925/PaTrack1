import Foundation
import SwiftData

enum TransactionLinkInfo: Equatable {
    case none
    case installment(itemName: String)
    case utangRepayment(personName: String)
}

enum TransactionDeletionHelper {
    @MainActor
    static func linkInfo(for transaction: Transaction, in context: ModelContext) -> TransactionLinkInfo {
        if let installmentUUID = transaction.linkedInstallmentUUID {
            let installments = (try? context.fetch(FetchDescriptor<Installment>())) ?? []
            if let match = installments.first(where: { $0.uuid == installmentUUID }) {
                return .installment(itemName: match.itemName)
            }
        }

        if let repaymentUUID = transaction.linkedRepaymentUUID {
            let repayments = (try? context.fetch(FetchDescriptor<Repayment>())) ?? []
            if let match = repayments.first(where: {
                $0.uuid == repaymentUUID || $0.linkedTransactionUUID == transaction.uuid
            }) {
                let person = match.debt?.personName ?? "this person"
                return .utangRepayment(personName: person)
            }
        } else if transaction.linkedDebtUUID != nil {
            let repayments = (try? context.fetch(FetchDescriptor<Repayment>())) ?? []
            if let match = repayments.first(where: { $0.linkedTransactionUUID == transaction.uuid }) {
                let person = match.debt?.personName ?? "this person"
                return .utangRepayment(personName: person)
            }
        }

        return .none
    }

    static func confirmationTitle(for linkInfo: TransactionLinkInfo) -> String {
        switch linkInfo {
        case .none:
            return "Delete this transaction?"
        case .installment:
            return "Linked Installment Payment"
        case .utangRepayment:
            return "Linked Utang Repayment"
        }
    }

    static func confirmationMessage(for transaction: Transaction, linkInfo: TransactionLinkInfo) -> String {
        switch linkInfo {
        case .none:
            if transaction.kind == .transfer {
                return "Delete this transaction? This can't be undone. Both accounts will be updated."
            }
            return "Delete this transaction? This can't be undone."
        case .installment(let itemName):
            return "This was created by an installment payment for \"\(itemName)\". Deleting it will also roll back the installment progress by 1 payment and update your account balance."
        case .utangRepayment(let personName):
            return "This was created by an utang repayment with \(personName). Deleting it will also remove that repayment and restore the utang balance."
        }
    }

    static func confirmButtonTitle(for linkInfo: TransactionLinkInfo) -> String {
        switch linkInfo {
        case .none:
            return "Delete Transaction"
        case .installment:
            return "Delete & Roll Back Payment"
        case .utangRepayment:
            return "Delete & Remove Repayment"
        }
    }

    /// Deletes a transaction atomically and rolls back any linked installment payment
    /// or utang repayment so account balances and progress stay consistent.
    @MainActor
    static func delete(transaction: Transaction, in context: ModelContext) throws {
        // 1. Roll back linked installment payment if still present
        if let installmentUUID = transaction.linkedInstallmentUUID {
            let installments = try context.fetch(FetchDescriptor<Installment>())
            let allTransactions = try context.fetch(FetchDescriptor<Transaction>())

            if let installment = installments.first(where: { $0.uuid == installmentUUID }) {
                var removedUUIDs: Set<UUID> = [transaction.uuid]

                // If PayLater installment, also remove paired transfer/fee created together
                if installment.paidWithPayLater {
                    let siblingCandidates = allTransactions.filter { other in
                        other.linkedInstallmentUUID == installmentUUID
                            && other.uuid != transaction.uuid
                            && other.kind != transaction.kind
                            && abs(other.createdAt.timeIntervalSince(transaction.createdAt)) <= 5.0
                    }
                    if let paired = siblingCandidates.first {
                        context.delete(paired)
                        removedUUIDs.insert(paired.uuid)
                    }
                }

                if installment.safePaidPayments > 0 {
                    let newPaidCount = max(0, installment.safePaidPayments - 1)
                    installment.paidPayments = newPaidCount

                    if newPaidCount == 0 {
                        installment.lastPaidDate = nil
                    } else {
                        let remainingLinked = allTransactions
                            .filter {
                                $0.linkedInstallmentUUID == installmentUUID
                                    && !removedUUIDs.contains($0.uuid)
                                    && (installment.paidWithPayLater ? $0.kind == .transfer : $0.kind == .expense)
                            }
                            .sorted { $0.date > $1.date }
                        installment.lastPaidDate = remainingLinked.first?.date
                    }
                }
            }
        }

        // 2. Remove linked utang repayment if still present
        if transaction.linkedRepaymentUUID != nil || transaction.linkedDebtUUID != nil {
            let repayments = try context.fetch(FetchDescriptor<Repayment>())
            let targetUUID = transaction.linkedRepaymentUUID
            if let repayment = repayments.first(where: {
                if let targetUUID, $0.uuid == targetUUID {
                    return true
                }
                return $0.linkedTransactionUUID == transaction.uuid
            }) {
                repayment.debt?.isSettledManually = false
                context.delete(repayment)
            }
        }

        // 3. Delete the transaction (for transfers, this removes the full transfer across both accounts)
        context.delete(transaction)
        try context.save()
        NotificationScheduler.shared.scheduleDebouncedRebuild()
    }
}
