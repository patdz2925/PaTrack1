import Foundation

enum BackupExporter {
    static let schemaVersion = 1

    private static let lock = NSLock()
    private static let posixLocale = Locale(identifier: "en_US_POSIX")

    private static let plainDecimalFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = posixLocale
        formatter.usesGroupingSeparator = false
        formatter.groupingSeparator = ""
        formatter.decimalSeparator = "."
        formatter.minusSign = "-"
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter
    }()

    private static let plainRateFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = posixLocale
        formatter.usesGroupingSeparator = false
        formatter.groupingSeparator = ""
        formatter.decimalSeparator = "."
        formatter.minusSign = "-"
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 4
        return formatter
    }()

    private static let fileDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = posixLocale
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    // MARK: - Public Export Entry Points

    /// Generates two temporary CSV files: transactions CSV and accounts CSV.
    static func exportCSVFiles(
        accounts: [Account],
        transactions: [Transaction],
        exportDate: Date = Date()
    ) throws -> [URL] {
        let dateStamp = formattedFileDate(exportDate)
        let tempDir = FileManager.default.temporaryDirectory

        let transactionsURL = tempDir.appendingPathComponent("PaTrack-transactions-\(dateStamp).csv")
        let accountsURL = tempDir.appendingPathComponent("PaTrack-accounts-\(dateStamp).csv")

        let transactionsCSV = makeTransactionsCSV(transactions: transactions, accounts: accounts)
        let accountsCSV = makeAccountsCSV(accounts: accounts)

        guard let transactionsData = transactionsCSV.data(using: .utf8),
              let accountsData = accountsCSV.data(using: .utf8) else {
            throw ExportError.encodingFailed
        }

        try transactionsData.write(to: transactionsURL, options: .atomic)
        try accountsData.write(to: accountsURL, options: .atomic)

        return [transactionsURL, accountsURL]
    }

    /// Generates a single temporary JSON backup file containing all models.
    static func exportJSONFile(
        accounts: [Account],
        transactions: [Transaction],
        debts: [Debt],
        installments: [Installment],
        exportDate: Date = Date()
    ) throws -> URL {
        let dateStamp = formattedFileDate(exportDate)
        let tempDir = FileManager.default.temporaryDirectory
        let fileURL = tempDir.appendingPathComponent("PaTrack-backup-\(dateStamp).json")

        let payload = makeBackupPayload(
            accounts: accounts,
            transactions: transactions,
            debts: debts,
            installments: installments,
            exportDate: exportDate
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(payload)
        try data.write(to: fileURL, options: .atomic)

        return fileURL
    }

    // MARK: - CSV Builders

    static func makeTransactionsCSV(
        transactions: [Transaction],
        accounts: [Account]
    ) -> String {
        let isoFormatter = makeISO8601Formatter()
        let sorted = transactions.sorted { lhs, rhs in
            if lhs.date != rhs.date {
                return lhs.date > rhs.date
            }
            return lhs.createdAt > rhs.createdAt
        }

        var lines: [String] = []
        lines.reserveCapacity(sorted.count + 1)
        lines.append("date,kind,category,amount,account,destination_account,note")

        for transaction in sorted {
            let destination = transaction.kind == .transfer
                ? transaction.resolvedDestinationName(in: accounts)
                : ""

            let fields: [String] = [
                isoFormatter.string(from: transaction.date),
                transaction.kind.rawValue,
                transaction.categoryDisplayName,
                plainDecimalString(transaction.amount),
                transaction.sourceAccountName,
                destination,
                combinedNote(for: transaction)
            ]

            lines.append(fields.map(escapeCSVField).joined(separator: ","))
        }

        return lines.joined(separator: "\n") + "\n"
    }

    static func makeAccountsCSV(accounts: [Account]) -> String {
        let sorted = accounts.sorted { lhs, rhs in
            if lhs.sortOrder != rhs.sortOrder {
                return lhs.sortOrder < rhs.sortOrder
            }
            return lhs.createdAt < rhs.createdAt
        }

        var lines: [String] = []
        lines.reserveCapacity(sorted.count + 1)
        lines.append("name,starting_balance,archived,is_credit_line,credit_limit,due_day")

        for account in sorted {
            let fields: [String] = [
                account.name,
                plainDecimalString(account.initialBalance),
                account.isArchived ? "true" : "false",
                account.isCreditLine ? "true" : "false",
                plainDecimalString(account.creditLimit),
                String(account.safeDueDay)
            ]
            lines.append(fields.map(escapeCSVField).joined(separator: ","))
        }

        return lines.joined(separator: "\n") + "\n"
    }

    static func escapeCSVField(_ value: String) -> String {
        let needsQuotes = value.contains(",")
            || value.contains("\"")
            || value.contains("\n")
            || value.contains("\r")

        guard needsQuotes else { return value }
        let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }

    // MARK: - JSON Builder

    static func makeBackupPayload(
        accounts: [Account],
        transactions: [Transaction],
        debts: [Debt],
        installments: [Installment],
        exportDate: Date = Date()
    ) -> BackupPayload {
        let isoFormatter = makeISO8601Formatter()

        let sortedAccounts = accounts.sorted { lhs, rhs in
            if lhs.sortOrder != rhs.sortOrder {
                return lhs.sortOrder < rhs.sortOrder
            }
            return lhs.createdAt < rhs.createdAt
        }

        let sortedTransactions = transactions.sorted { lhs, rhs in
            if lhs.date != rhs.date {
                return lhs.date > rhs.date
            }
            return lhs.createdAt > rhs.createdAt
        }

        let sortedDebts = debts.sorted { $0.createdAt > $1.createdAt }
        let sortedInstallments = installments.sorted { $0.createdAt > $1.createdAt }

        let accountDTOs = sortedAccounts.map { account in
            let currentBalance = BalanceCalculator.balance(for: account, transactions: transactions)
            return AccountBackupDTO(
                uuid: account.uuid.uuidString,
                name: account.name,
                iconName: account.iconName,
                colorHex: account.colorHex,
                initialBalance: plainDecimalString(account.initialBalance),
                currentBalance: plainDecimalString(currentBalance),
                isDefault: account.isDefault,
                isArchived: account.isArchived,
                sortOrder: account.sortOrder,
                isCreditLine: account.isCreditLine,
                creditLimit: plainDecimalString(account.creditLimit),
                dueDay: account.safeDueDay,
                createdAt: isoFormatter.string(from: account.createdAt)
            )
        }

        let transactionDTOs = sortedTransactions.map { transaction in
            TransactionBackupDTO(
                uuid: transaction.uuid.uuidString,
                kind: transaction.kind.rawValue,
                category: transaction.categoryDisplayName,
                amount: plainDecimalString(transaction.amount),
                title: transaction.title,
                note: transaction.note,
                date: isoFormatter.string(from: transaction.date),
                accountUUID: transaction.account?.uuid.uuidString,
                accountName: transaction.sourceAccountName,
                destinationAccountUUID: transaction.destinationAccountUUID?.uuidString,
                destinationAccountName: transaction.kind == .transfer
                    ? transaction.resolvedDestinationName(in: accounts)
                    : nil,
                linkedInstallmentUUID: transaction.linkedInstallmentUUID?.uuidString,
                linkedDebtUUID: transaction.linkedDebtUUID?.uuidString,
                linkedRepaymentUUID: transaction.linkedRepaymentUUID?.uuidString,
                createdAt: isoFormatter.string(from: transaction.createdAt)
            )
        }

        let debtDTOs = sortedDebts.map { debt in
            let repaymentDTOs = debt.sortedRepayments.map { repayment in
                RepaymentBackupDTO(
                    uuid: repayment.uuid.uuidString,
                    amount: plainDecimalString(repayment.amount),
                    date: isoFormatter.string(from: repayment.date),
                    note: repayment.note,
                    accountUUID: repayment.accountUUID?.uuidString,
                    accountName: repayment.accountNameSnapshot,
                    linkedTransactionUUID: repayment.linkedTransactionUUID?.uuidString,
                    createdAt: isoFormatter.string(from: repayment.createdAt)
                )
            }

            return DebtBackupDTO(
                uuid: debt.uuid.uuidString,
                direction: debt.direction.rawValue,
                personName: debt.personName,
                totalAmount: plainDecimalString(debt.totalAmount),
                totalPaid: plainDecimalString(debt.totalPaid),
                remainingBalance: plainDecimalString(debt.remainingBalance),
                note: debt.note,
                dueDate: debt.dueDate.map { isoFormatter.string(from: $0) },
                isSettledManually: debt.isSettledManually,
                createdAt: isoFormatter.string(from: debt.createdAt),
                repayments: repaymentDTOs
            )
        }

        let installmentDTOs = sortedInstallments.map { installment in
            InstallmentBackupDTO(
                uuid: installment.uuid.uuidString,
                itemName: installment.itemName,
                storeName: installment.storeName,
                iconName: installment.iconName,
                totalAmount: plainDecimalString(installment.totalAmount),
                perPaymentAmount: plainDecimalString(installment.perPaymentAmount),
                remainingAmount: plainDecimalString(installment.remainingAmount),
                totalPayments: installment.safeTotalPayments,
                paidPayments: installment.safePaidPayments,
                dueDayOfMonth: installment.safeDueDayOfMonth,
                startDate: isoFormatter.string(from: installment.startDate),
                lastPaidDate: installment.lastPaidDate.map { isoFormatter.string(from: $0) },
                category: installment.expenseCategory.rawValue,
                defaultAccountUUID: installment.defaultAccountUUID?.uuidString,
                note: installment.note,
                createdAt: isoFormatter.string(from: installment.createdAt),
                paidWithPayLater: installment.paidWithPayLater,
                payLaterAccountUUID: installment.payLaterAccountUUID?.uuidString,
                monthlyFee: plainDecimalString(installment.safeMonthlyFee),
                flatMonthlyRate: plainRateString(installment.safeFlatMonthlyRate),
                monthlyPaymentTotal: plainDecimalString(installment.safeMonthlyPaymentTotal)
            )
        }

        return BackupPayload(
            version: schemaVersion,
            exportedAt: isoFormatter.string(from: exportDate),
            currency: CurrencyFormatter.currencyCode,
            accounts: accountDTOs,
            transactions: transactionDTOs,
            debts: debtDTOs,
            installments: installmentDTOs
        )
    }

    // MARK: - Formatting Helpers

    static func plainDecimalString(_ value: Decimal) -> String {
        let clean = CurrencyFormatter.rounded(value)
        let number = NSDecimalNumber(decimal: clean)
        lock.lock()
        defer { lock.unlock() }
        return plainDecimalFormatter.string(from: number) ?? "0.00"
    }

    static func plainRateString(_ value: Decimal) -> String {
        let clean = PayLaterInstallmentCalculator.roundHalfUp(value, scale: 4)
        let number = NSDecimalNumber(decimal: clean)
        lock.lock()
        defer { lock.unlock() }
        return plainRateFormatter.string(from: number) ?? "0.00"
    }

    private static func formattedFileDate(_ date: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return fileDateFormatter.string(from: date)
    }

    private static func makeISO8601Formatter() -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }

    private static func combinedNote(for transaction: Transaction) -> String {
        let trimmedTitle = transaction.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = transaction.note.trimmingCharacters(in: .whitespacesAndNewlines)

        if !trimmedTitle.isEmpty && !trimmedNote.isEmpty {
            return "\(trimmedTitle) — \(trimmedNote)"
        }
        if !trimmedNote.isEmpty {
            return trimmedNote
        }
        return trimmedTitle
    }
}

// MARK: - Error & JSON DTOs

extension BackupExporter {
    enum ExportError: LocalizedError {
        case encodingFailed

        var errorDescription: String? {
            switch self {
            case .encodingFailed:
                return "Could not encode backup data as UTF-8 text."
            }
        }
    }

    struct BackupPayload: Codable {
        let version: Int
        let exportedAt: String
        let currency: String
        let accounts: [AccountBackupDTO]
        let transactions: [TransactionBackupDTO]
        let debts: [DebtBackupDTO]
        let installments: [InstallmentBackupDTO]
    }

    struct AccountBackupDTO: Codable {
        let uuid: String
        let name: String
        let iconName: String
        let colorHex: String
        let initialBalance: String
        let currentBalance: String
        let isDefault: Bool
        let isArchived: Bool
        let sortOrder: Int
        let isCreditLine: Bool
        let creditLimit: String
        let dueDay: Int
        let createdAt: String

        init(
            uuid: String,
            name: String,
            iconName: String,
            colorHex: String,
            initialBalance: String,
            currentBalance: String,
            isDefault: Bool,
            isArchived: Bool,
            sortOrder: Int,
            isCreditLine: Bool,
            creditLimit: String,
            dueDay: Int,
            createdAt: String
        ) {
            self.uuid = uuid
            self.name = name
            self.iconName = iconName
            self.colorHex = colorHex
            self.initialBalance = initialBalance
            self.currentBalance = currentBalance
            self.isDefault = isDefault
            self.isArchived = isArchived
            self.sortOrder = sortOrder
            self.isCreditLine = isCreditLine
            self.creditLimit = creditLimit
            self.dueDay = dueDay
            self.createdAt = createdAt
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.uuid = try container.decode(String.self, forKey: .uuid)
            self.name = try container.decode(String.self, forKey: .name)
            self.iconName = try container.decodeIfPresent(String.self, forKey: .iconName) ?? "banknote.fill"
            self.colorHex = try container.decodeIfPresent(String.self, forKey: .colorHex) ?? "#2F7DE1"
            self.initialBalance = try container.decodeIfPresent(String.self, forKey: .initialBalance) ?? "0.00"
            self.currentBalance = try container.decodeIfPresent(String.self, forKey: .currentBalance) ?? self.initialBalance
            self.isDefault = try container.decodeIfPresent(Bool.self, forKey: .isDefault) ?? false
            self.isArchived = try container.decodeIfPresent(Bool.self, forKey: .isArchived) ?? false
            self.sortOrder = try container.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
            self.isCreditLine = try container.decodeIfPresent(Bool.self, forKey: .isCreditLine) ?? false
            self.creditLimit = try container.decodeIfPresent(String.self, forKey: .creditLimit) ?? "0.00"
            self.dueDay = try container.decodeIfPresent(Int.self, forKey: .dueDay) ?? 0
            self.createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
        }
    }

    struct TransactionBackupDTO: Codable {
        let uuid: String
        let kind: String
        let category: String
        let amount: String
        let title: String
        let note: String
        let date: String
        let accountUUID: String?
        let accountName: String
        let destinationAccountUUID: String?
        let destinationAccountName: String?
        let linkedInstallmentUUID: String?
        let linkedDebtUUID: String?
        let linkedRepaymentUUID: String?
        let createdAt: String
    }

    struct DebtBackupDTO: Codable {
        let uuid: String
        let direction: String
        let personName: String
        let totalAmount: String
        let totalPaid: String
        let remainingBalance: String
        let note: String
        let dueDate: String?
        let isSettledManually: Bool
        let createdAt: String
        let repayments: [RepaymentBackupDTO]
    }

    struct RepaymentBackupDTO: Codable {
        let uuid: String
        let amount: String
        let date: String
        let note: String
        let accountUUID: String?
        let accountName: String
        let linkedTransactionUUID: String?
        let createdAt: String
    }

    struct InstallmentBackupDTO: Codable {
        let uuid: String
        let itemName: String
        let storeName: String
        let iconName: String
        let totalAmount: String
        let perPaymentAmount: String
        let remainingAmount: String
        let totalPayments: Int
        let paidPayments: Int
        let dueDayOfMonth: Int
        let startDate: String
        let lastPaidDate: String?
        let category: String
        let defaultAccountUUID: String?
        let note: String
        let createdAt: String
        let paidWithPayLater: Bool
        let payLaterAccountUUID: String?
        let monthlyFee: String
        let flatMonthlyRate: String
        let monthlyPaymentTotal: String

        init(
            uuid: String,
            itemName: String,
            storeName: String,
            iconName: String,
            totalAmount: String,
            perPaymentAmount: String,
            remainingAmount: String,
            totalPayments: Int,
            paidPayments: Int,
            dueDayOfMonth: Int,
            startDate: String,
            lastPaidDate: String?,
            category: String,
            defaultAccountUUID: String?,
            note: String,
            createdAt: String,
            paidWithPayLater: Bool,
            payLaterAccountUUID: String?,
            monthlyFee: String,
            flatMonthlyRate: String = "0.00",
            monthlyPaymentTotal: String = "0.00"
        ) {
            self.uuid = uuid
            self.itemName = itemName
            self.storeName = storeName
            self.iconName = iconName
            self.totalAmount = totalAmount
            self.perPaymentAmount = perPaymentAmount
            self.remainingAmount = remainingAmount
            self.totalPayments = totalPayments
            self.paidPayments = paidPayments
            self.dueDayOfMonth = dueDayOfMonth
            self.startDate = startDate
            self.lastPaidDate = lastPaidDate
            self.category = category
            self.defaultAccountUUID = defaultAccountUUID
            self.note = note
            self.createdAt = createdAt
            self.paidWithPayLater = paidWithPayLater
            self.payLaterAccountUUID = payLaterAccountUUID
            self.monthlyFee = monthlyFee
            self.flatMonthlyRate = flatMonthlyRate
            self.monthlyPaymentTotal = monthlyPaymentTotal
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.uuid = try container.decode(String.self, forKey: .uuid)
            self.itemName = try container.decode(String.self, forKey: .itemName)
            self.storeName = try container.decodeIfPresent(String.self, forKey: .storeName) ?? ""
            self.iconName = try container.decodeIfPresent(String.self, forKey: .iconName) ?? "bag.fill"
            self.totalAmount = try container.decodeIfPresent(String.self, forKey: .totalAmount) ?? "0.00"
            self.perPaymentAmount = try container.decodeIfPresent(String.self, forKey: .perPaymentAmount) ?? "0.00"
            self.remainingAmount = try container.decodeIfPresent(String.self, forKey: .remainingAmount) ?? "0.00"
            self.totalPayments = try container.decodeIfPresent(Int.self, forKey: .totalPayments) ?? 1
            self.paidPayments = try container.decodeIfPresent(Int.self, forKey: .paidPayments) ?? 0
            self.dueDayOfMonth = try container.decodeIfPresent(Int.self, forKey: .dueDayOfMonth) ?? 1
            self.startDate = try container.decodeIfPresent(String.self, forKey: .startDate) ?? ""
            self.lastPaidDate = try container.decodeIfPresent(String.self, forKey: .lastPaidDate)
            self.category = try container.decodeIfPresent(String.self, forKey: .category) ?? ExpenseCategory.shopping.rawValue
            self.defaultAccountUUID = try container.decodeIfPresent(String.self, forKey: .defaultAccountUUID)
            self.note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
            self.createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
            self.paidWithPayLater = try container.decodeIfPresent(Bool.self, forKey: .paidWithPayLater) ?? false
            self.payLaterAccountUUID = try container.decodeIfPresent(String.self, forKey: .payLaterAccountUUID)
            self.monthlyFee = try container.decodeIfPresent(String.self, forKey: .monthlyFee) ?? "0.00"
            self.flatMonthlyRate = try container.decodeIfPresent(String.self, forKey: .flatMonthlyRate) ?? "0.00"
            self.monthlyPaymentTotal = try container.decodeIfPresent(String.self, forKey: .monthlyPaymentTotal) ?? "0.00"
        }
    }
}
