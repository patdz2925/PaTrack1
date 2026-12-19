import SwiftData
import SwiftUI

/// Temporary Phase 1 verification screen to confirm SwiftData schema,
/// seed data, relationships, and Philippine peso formatting on device/simulator.
/// Replaced with the real tabbed shell and Home screen in Phase 2.
struct ContentView: View {
    let initialScreen: LaunchScreen?

    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Debt.createdAt, order: .reverse) private var debts: [Debt]
    @Query(sort: \Installment.createdAt, order: .reverse) private var installments: [Installment]

    init(initialScreen: LaunchScreen? = nil) {
        self.initialScreen = initialScreen
    }

    private var totalBalance: Decimal {
        BalanceCalculator.totalBalance(accounts: accounts, transactions: transactions)
    }

    private var monthlySpent: Decimal {
        BalanceCalculator.monthlySpent(transactions: transactions)
    }

    private var monthlyIncome: Decimal {
        BalanceCalculator.monthlyIncome(transactions: transactions)
    }

    private var totalOverdue: Decimal {
        BalanceCalculator.totalOverdue(installments: installments, debts: debts)
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Summary (Phase 1 Check)") {
                    LabeledContent("Total Balance", value: CurrencyFormatter.format(totalBalance))
                    LabeledContent("Monthly Income", value: CurrencyFormatter.format(monthlyIncome))
                    LabeledContent("Monthly Spent", value: CurrencyFormatter.format(monthlySpent))
                    LabeledContent("Overdue", value: CurrencyFormatter.format(totalOverdue))
                }

                Section("Accounts (\(accounts.count))") {
                    ForEach(accounts) { account in
                        let currentBalance = BalanceCalculator.balance(
                            for: account,
                            transactions: transactions
                        )
                        HStack {
                            Image(systemName: account.iconName)
                                .foregroundStyle(.secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(account.name)
                                    .font(.headline)
                                if account.isDefault {
                                    Text("Default account")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Text(CurrencyFormatter.format(currentBalance))
                                .font(.body.monospacedDigit())
                        }
                    }
                }

                Section("Transactions (\(transactions.count))") {
                    ForEach(transactions) { transaction in
                        HStack(spacing: 12) {
                            Image(systemName: transaction.iconName)
                                .foregroundStyle(.secondary)
                                .frame(width: 24)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(transaction.displayTitle(accounts: accounts))
                                    .font(.subheadline.weight(.medium))
                                Text(transaction.accountSubtitle(accounts: accounts))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Text(CurrencyFormatter.formatSigned(transaction.amount, kind: transaction.kind))
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(amountColor(for: transaction.kind))
                                Text(transaction.date, format: .dateTime.day().month(.abbreviated).year())
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Utang (\(debts.count))") {
                    ForEach(debts) { debt in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(debt.personName)
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text(debt.direction.displayName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            HStack {
                                Text("Remaining: \(CurrencyFormatter.format(debt.remainingBalance))")
                                    .font(.caption)
                                Spacer()
                                Text("\(debt.repayments.count) repayment(s)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Installments (\(installments.count))") {
                    ForEach(installments) { installment in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(installment.itemName)
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text(CurrencyFormatter.format(installment.nextPaymentAmount))
                                    .font(.subheadline.monospacedDigit())
                            }

                            HStack {
                                Text(installment.installmentStatusLabel)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if installment.isOverdue() {
                                    Text("Overdue")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.red)
                                } else if let nextDue = installment.nextDueDate() {
                                    Text("Due \(nextDue, format: .dateTime.month(.abbreviated).day())")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("PaTrack · Phase 1")
        }
    }

    private func amountColor(for kind: TransactionKind) -> Color {
        switch kind {
        case .expense:
            return .red
        case .income:
            return .green
        case .transfer:
            return .primary
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}
