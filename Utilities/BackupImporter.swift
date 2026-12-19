import Foundation
import SwiftData

enum BackupImporter {
    enum ImportError: LocalizedError {
        case unreadableFile
        case invalidBackupFormat
        case unsupportedVersion(Int)

        var errorDescription: String? {
            switch self {
            case .unreadableFile:
                return "Could not read the selected file. Please make sure it is available offline and try again."
            case .invalidBackupFormat:
                return "The selected file is not a valid PaTrack JSON backup."
            case .unsupportedVersion(let version):
                return "Backup version \(version) is not supported by this version of PaTrack."
            }
        }
    }

    struct PendingBackup: Identifiable {
        let id = UUID()
        let fileName: String
        let payload: BackupExporter.BackupPayload
    }

    struct ImportSummary: Equatable {
        let accountsImported: Int
        let accountsSkipped: Int
        let transactionsImported: Int
        let transactionsSkipped: Int
        let debtsImported: Int
        let debtsSkipped: Int
        let repaymentsImported: Int
        let repaymentsSkipped: Int
        let installmentsImported: Int
        let installmentsSkipped: Int

        var totalImported: Int {
            accountsImported + transactionsImported + debtsImported + repaymentsImported + installmentsImported
        }

        var totalSkipped: Int {
            accountsSkipped + transactionsSkipped + debtsSkipped + repaymentsSkipped + installmentsSkipped
        }

        var readableDescription: String {
            var importedParts: [String] = []
            if transactionsImported > 0 {
                importedParts.append(transactionsImported == 1 ? "1 transaction" : "\(transactionsImported) transactions")
            }
            if accountsImported > 0 {
                importedParts.append(accountsImported == 1 ? "1 account" : "\(accountsImported) accounts")
            }
            if debtsImported > 0 {
                importedParts.append(debtsImported == 1 ? "1 utang" : "\(debtsImported) utang")
            }
            if repaymentsImported > 0 {
                importedParts.append(repaymentsImported == 1 ? "1 repayment" : "\(repaymentsImported) repayments")
            }
            if installmentsImported > 0 {
                importedParts.append(installmentsImported == 1 ? "1 installment" : "\(installmentsImported) installments")
            }

            if importedParts.isEmpty {
                return "No new records imported, skipped \(totalSkipped)."
            }

            let importedText = importedParts.joined(separator: ", ")
            if totalSkipped > 0 {
                return "Imported \(importedText), skipped \(totalSkipped)."
            }
            return "Imported \(importedText)."
        }
    }

    static func loadBackup(from url: URL) throws -> PendingBackup {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw ImportError.unreadableFile
        }

        let payload: BackupExporter.BackupPayload
        do {
            payload = try JSONDecoder().decode(BackupExporter.BackupPayload.self, from: data)
        } catch {
            throw ImportError.invalidBackupFormat
        }

        guard payload.version >= 1 else {
            throw ImportError.unsupportedVersion(payload.version)
        }

        return PendingBackup(
            fileName: url.lastPathComponent,
            payload: payload
        )
    }

    /// Merges backup records into SwiftData by UUID.
    /// Existing records with matching UUIDs are skipped and never deleted.
    @MainActor
    static func merge(
        payload: BackupExporter.BackupPayload,
        into context: ModelContext
    ) throws -> ImportSummary {
        let existingAccounts = try context.fetch(FetchDescriptor<Account>())
        let existingTransactions = try context.fetch(FetchDescriptor<Transaction>())
        let existingDebts = try context.fetch(FetchDescriptor<Debt>())
        let existingRepayments = try context.fetch(FetchDescriptor<Repayment>())
        let existingInstallments = try context.fetch(FetchDescriptor<Installment>())

        var accountsByUUID: [UUID: Account] = [:]
        for account in existingAccounts {
            accountsByUUID[account.uuid] = account
        }

        var existingTransactionUUIDs = Set(existingTransactions.map(\.uuid))
        var debtsByUUID: [UUID: Debt] = [:]
        for debt in existingDebts {
            debtsByUUID[debt.uuid] = debt
        }
        var existingRepaymentUUIDs = Set(existingRepayments.map(\.uuid))
        var existingInstallmentUUIDs = Set(existingInstallments.map(\.uuid))

        var accountsImported = 0
        var accountsSkipped = 0
        var transactionsImported = 0
        var transactionsSkipped = 0
        var debtsImported = 0
        var debtsSkipped = 0
        var repaymentsImported = 0
        var repaymentsSkipped = 0
        var installmentsImported = 0
        var installmentsSkipped = 0

        // 1. Accounts
        for dto in payload.accounts {
            let uuid = UUID(uuidString: dto.uuid) ?? UUID()
            if accountsByUUID[uuid] != nil {
                accountsSkipped += 1
                continue
            }

            let account = Account(
                uuid: uuid,
                name: dto.name,
                iconName: dto.iconName,
                colorHex: dto.colorHex,
                initialBalance: CurrencyFormatter.decimal(from: dto.initialBalance),
                isDefault: dto.isDefault,
                isArchived: dto.isArchived,
                sortOrder: dto.sortOrder,
                createdAt: parseISO8601Date(dto.createdAt) ?? Date(),
                isCreditLine: dto.isCreditLine,
                creditLimit: CurrencyFormatter.decimal(from: dto.creditLimit),
                dueDay: dto.dueDay
            )
            context.insert(account)
            accountsByUUID[uuid] = account
            accountsImported += 1
        }

        // 2. Transactions
        for dto in payload.transactions {
            let uuid = UUID(uuidString: dto.uuid) ?? UUID()
            if existingTransactionUUIDs.contains(uuid) {
                transactionsSkipped += 1
                continue
            }

            let kind = TransactionKind(rawValue: dto.kind) ?? .expense
            let amount = CurrencyFormatter.decimal(from: dto.amount)
            let linkedAccount: Account? = dto.accountUUID.flatMap { UUID(uuidString: $0) }.flatMap { accountsByUUID[$0] }
            let destinationUUID = dto.destinationAccountUUID.flatMap { UUID(uuidString: $0) }

            let transaction = Transaction(
                uuid: uuid,
                kind: kind,
                amount: amount,
                categoryRawValue: dto.category,
                title: dto.title,
                note: dto.note,
                date: parseISO8601Date(dto.date) ?? Date(),
                accountNameSnapshot: dto.accountName,
                destinationAccountUUID: destinationUUID,
                destinationAccountName: dto.destinationAccountName ?? "",
                linkedInstallmentUUID: dto.linkedInstallmentUUID.flatMap { UUID(uuidString: $0) },
                linkedDebtUUID: dto.linkedDebtUUID.flatMap { UUID(uuidString: $0) },
                linkedRepaymentUUID: dto.linkedRepaymentUUID.flatMap { UUID(uuidString: $0) },
                createdAt: parseISO8601Date(dto.createdAt) ?? Date()
            )
            context.insert(transaction)
            transaction.account = linkedAccount
            existingTransactionUUIDs.insert(uuid)
            transactionsImported += 1
        }

        // 3. Debts & Repayments
        for dto in payload.debts {
            let debtUUID = UUID(uuidString: dto.uuid) ?? UUID()
            let targetDebt: Debt

            if let existing = debtsByUUID[debtUUID] {
                targetDebt = existing
                debtsSkipped += 1
            } else {
                let newDebt = Debt(
                    uuid: debtUUID,
                    direction: DebtDirection(rawValue: dto.direction) ?? .iOwe,
                    personName: dto.personName,
                    totalAmount: CurrencyFormatter.decimal(from: dto.totalAmount),
                    note: dto.note,
                    dueDate: dto.dueDate.flatMap { parseISO8601Date($0) },
                    isSettledManually: dto.isSettledManually,
                    createdAt: parseISO8601Date(dto.createdAt) ?? Date()
                )
                context.insert(newDebt)
                debtsByUUID[debtUUID] = newDebt
                targetDebt = newDebt
                debtsImported += 1
            }

            for repaymentDTO in dto.repayments {
                let repaymentUUID = UUID(uuidString: repaymentDTO.uuid) ?? UUID()
                if existingRepaymentUUIDs.contains(repaymentUUID) {
                    repaymentsSkipped += 1
                    continue
                }

                let repayment = Repayment(
                    uuid: repaymentUUID,
                    amount: CurrencyFormatter.decimal(from: repaymentDTO.amount),
                    date: parseISO8601Date(repaymentDTO.date) ?? Date(),
                    note: repaymentDTO.note,
                    accountUUID: repaymentDTO.accountUUID.flatMap { UUID(uuidString: $0) },
                    accountNameSnapshot: repaymentDTO.accountName,
                    linkedTransactionUUID: repaymentDTO.linkedTransactionUUID.flatMap { UUID(uuidString: $0) },
                    createdAt: parseISO8601Date(repaymentDTO.createdAt) ?? Date()
                )
                context.insert(repayment)
                repayment.debt = targetDebt
                existingRepaymentUUIDs.insert(repaymentUUID)
                repaymentsImported += 1
            }
        }

        // 4. Installments
        for dto in payload.installments {
            let uuid = UUID(uuidString: dto.uuid) ?? UUID()
            if existingInstallmentUUIDs.contains(uuid) {
                installmentsSkipped += 1
                continue
            }

            let installment = Installment(
                uuid: uuid,
                itemName: dto.itemName,
                storeName: dto.storeName,
                iconName: dto.iconName,
                totalAmount: CurrencyFormatter.decimal(from: dto.totalAmount),
                totalPayments: max(1, dto.totalPayments),
                paidPayments: max(0, dto.paidPayments),
                dueDayOfMonth: dto.dueDayOfMonth,
                startDate: parseISO8601Date(dto.startDate) ?? Date(),
                lastPaidDate: dto.lastPaidDate.flatMap { parseISO8601Date($0) },
                category: ExpenseCategory(rawValue: dto.category) ?? .shopping,
                defaultAccountUUID: dto.defaultAccountUUID.flatMap { UUID(uuidString: $0) },
                note: dto.note,
                createdAt: parseISO8601Date(dto.createdAt) ?? Date(),
                paidWithPayLater: dto.paidWithPayLater,
                payLaterAccountUUID: dto.payLaterAccountUUID.flatMap { UUID(uuidString: $0) },
                monthlyFee: CurrencyFormatter.decimal(from: dto.monthlyFee),
                flatMonthlyRate: parseRateDecimal(dto.flatMonthlyRate),
                monthlyPaymentTotal: CurrencyFormatter.decimal(from: dto.monthlyPaymentTotal)
            )
            context.insert(installment)
            existingInstallmentUUIDs.insert(uuid)
            installmentsImported += 1
        }

        try context.save()
        NotificationScheduler.shared.scheduleDebouncedRebuild()

        return ImportSummary(
            accountsImported: accountsImported,
            accountsSkipped: accountsSkipped,
            transactionsImported: transactionsImported,
            transactionsSkipped: transactionsSkipped,
            debtsImported: debtsImported,
            debtsSkipped: debtsSkipped,
            repaymentsImported: repaymentsImported,
            repaymentsSkipped: repaymentsSkipped,
            installmentsImported: installmentsImported,
            installmentsSkipped: installmentsSkipped
        )
    }

    private static func parseRateDecimal(_ rawString: String) -> Decimal {
        let cleaned = rawString
            .replacingOccurrences(of: "%", with: "")
            .replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty,
              let value = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")),
              !value.isNaN,
              value >= .zero else {
            return .zero
        }
        return PayLaterInstallmentCalculator.roundHalfUp(value, scale: 4)
    }

    private static func parseISO8601Date(_ string: String) -> Date? {
        guard !string.isEmpty else { return nil }
        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        if let parsed = standard.date(from: string) {
            return parsed
        }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: string)
    }
}
