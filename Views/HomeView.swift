import SwiftData
import SwiftUI

struct HomeView: View {
    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Installment.createdAt, order: .reverse) private var installments: [Installment]
    @Query(sort: \Debt.createdAt, order: .reverse) private var debts: [Debt]

    @AppStorage("PaTrack.isBalanceHidden") private var isBalanceHidden: Bool = false

    var onSeeAllTransactions: () -> Void = {}

    @State private var activeAddKind: AddTransactionKindWrapper? = nil
    @State private var isShowingTransferSheet: Bool = false
    @State private var editingExpenseOrIncome: Transaction? = nil
    @State private var editingTransfer: Transaction? = nil

    private struct AddTransactionKindWrapper: Identifiable {
        let kind: TransactionKind
        var id: String { kind.rawValue }
    }

    private var activeAccounts: [Account] {
        accounts.filter { !$0.isArchived }
    }

    private var totalBalance: Decimal {
        BalanceCalculator.totalBalance(accounts: accounts, transactions: transactions)
    }

    private var recentTransactions: [Transaction] {
        Array(transactions.prefix(10))
    }

    private var overdueCount: Int {
        let overdueInstallments = installments.filter { $0.isOverdue() }.count
        let overdueDebts = debts.filter { $0.direction == .iOwe && $0.isOverdue() }.count
        return overdueInstallments + overdueDebts
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: AppTheme.sectionSpacing) {
                topBar

                BalanceHeroCard(
                    totalBalance: totalBalance,
                    accountCount: activeAccounts.count,
                    isBalanceHidden: $isBalanceHidden
                )

                quickActionsRow

                recentTransactionsSection
            }
            .padding(.horizontal, AppTheme.screenHorizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, AppTheme.floatingTabBarClearance)
        }
        .background(AppTheme.background.ignoresSafeArea())
        .sheet(item: $activeAddKind) { wrapper in
            AddTransactionSheet(initialKind: wrapper.kind)
        }
        .sheet(isPresented: $isShowingTransferSheet) {
            TransferSheet()
        }
        .sheet(item: $editingExpenseOrIncome) { transaction in
            AddTransactionSheet(editingTransaction: transaction)
        }
        .sheet(item: $editingTransfer) { transaction in
            TransferSheet(editingTransaction: transaction)
        }
    }

    // MARK: - Top Row

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                Haptics.impactLight()
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [AppTheme.accent, Color(hex: "#5AA0F2")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 36, height: 36)

                    Image(systemName: "person.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 44, height: 44)
                .background(
                    Circle()
                        .fill(AppTheme.cardBackground)
                        .shadow(
                            color: AppTheme.cardShadowColor,
                            radius: 12,
                            x: 0,
                            y: 4
                        )
                )
            }
            .buttonStyle(ScalePressButtonStyle(pressedScale: 0.93))
            .accessibilityLabel("Profile and menu")

            Spacer()

            RoundIconButton(
                systemName: "headphones",
                accessibilityLabel: "Support"
            ) {
                // Placeholder action
            }

            RoundIconButton(
                systemName: "bell.fill",
                accessibilityLabel: "Notifications",
                badgeCount: overdueCount
            ) {
                // Placeholder action
            }
        }
    }

    // MARK: - Quick Actions

    private var quickActionsRow: some View {
        HStack(spacing: 12) {
            quickActionTile(
                title: "Add Expense",
                systemName: "arrow.up.circle.fill",
                iconColor: AppTheme.textPrimary
            ) {
                activeAddKind = AddTransactionKindWrapper(kind: .expense)
            }

            quickActionTile(
                title: "Add Income",
                systemName: "arrow.down.circle.fill",
                iconColor: AppTheme.textPrimary
            ) {
                activeAddKind = AddTransactionKindWrapper(kind: .income)
            }

            quickActionTile(
                title: "Transfer",
                systemName: "arrow.left.arrow.right",
                iconColor: AppTheme.textPrimary
            ) {
                isShowingTransferSheet = true
            }
        }
    }

    private func quickActionTile(
        title: String,
        systemName: String,
        iconColor: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            Haptics.impactLight()
            action()
        } label: {
            VStack(spacing: 8) {
                Image(systemName: systemName)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(iconColor)
                    .frame(height: 24)

                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .padding(.horizontal, 8)
            .paTrackCardSurface(cornerRadius: AppTheme.quickActionCornerRadius)
        }
        .buttonStyle(ScalePressButtonStyle())
    }

    // MARK: - Recent Transactions

    private var recentTransactionsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Recent transactions")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)

                Spacer()

                Button {
                    Haptics.impactLight()
                    onSeeAllTransactions()
                } label: {
                    Text("See all")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                }
                .buttonStyle(.plain)
            }

            if recentTransactions.isEmpty {
                emptyTransactionsCard
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(recentTransactions) { transaction in
                        Button {
                            Haptics.impactLight()
                            if transaction.kind == .transfer {
                                editingTransfer = transaction
                            } else {
                                editingExpenseOrIncome = transaction
                            }
                        } label: {
                            TransactionRowView(
                                transaction: transaction,
                                accounts: accounts
                            )
                        }
                        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.98))
                    }
                }
            }
        }
    }

    private var emptyTransactionsCard: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(AppTheme.accent.opacity(0.12))
                    .frame(width: 54, height: 54)

                Image(systemName: "tray.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
            }

            VStack(spacing: 4) {
                Text("No transactions yet")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)

                Text("Tap Add Expense, Add Income, or Transfer above to log your first entry.")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 26)
    }
}

#Preview("With Sample Data") {
    HomeView()
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}

#Preview("Empty State") {
    HomeView()
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: false))
}
