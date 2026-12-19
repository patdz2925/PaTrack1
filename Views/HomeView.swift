import SwiftData
import SwiftUI

struct HomeView: View {
    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Installment.createdAt, order: .reverse) private var installments: [Installment]
    @Query(sort: \Debt.createdAt, order: .reverse) private var debts: [Debt]

    @AppStorage("PaTrack.isBalanceHidden") private var isBalanceHidden: Bool = false
    @AppStorage("PaTrack.displayName") private var displayName: String = ""

    var onSeeAllTransactions: () -> Void = {}

    @State private var activeAddKind: AddTransactionKindWrapper? = nil
    @State private var isShowingTransferSheet: Bool = false
    @State private var isShowingProfileSheet: Bool = false
    @State private var isShowingRemindersSheet: Bool = false
    @State private var isShowingHelpSheet: Bool = false
    @State private var editingExpenseOrIncome: Transaction? = nil
    @State private var editingTransfer: Transaction? = nil

    private struct AddTransactionKindWrapper: Identifiable {
        let kind: TransactionKind
        var id: String { kind.rawValue }
    }

    private var activeWalletAccounts: [Account] {
        accounts.filter { !$0.isArchived && !$0.isCreditLine }
    }

    private var activeCreditLineAccounts: [Account] {
        accounts.filter { !$0.isArchived && $0.isCreditLine }
    }

    private var totalBalance: Decimal {
        BalanceCalculator.totalBalance(accounts: accounts, transactions: transactions)
    }

    private var payLaterOwed: Decimal {
        BalanceCalculator.totalCreditLineOwed(accounts: accounts, transactions: transactions)
    }

    private var payLaterAvailable: Decimal {
        let sum = activeCreditLineAccounts.reduce(Decimal.zero) { partial, account in
            partial + BalanceCalculator.creditLineAvailable(for: account, transactions: transactions)
        }
        return CurrencyFormatter.rounded(sum)
    }

    private var isPayLaterOverdue: Bool {
        activeCreditLineAccounts.contains { account in
            BalanceCalculator.isCreditLineOverdue(account, transactions: transactions)
        }
    }

    private var primaryCreditLineDueText: String? {
        activeCreditLineAccounts.compactMap(\.dueDayOrdinalText).first
    }

    private var recentTransactions: [Transaction] {
        Array(transactions.prefix(10))
    }

    private var reminders: [ReminderItem] {
        ReminderCalculator.reminders(
            installments: installments,
            debts: debts,
            accounts: accounts,
            transactions: transactions
        )
    }

    private var avatarInitials: String {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let parts = trimmed.split(separator: " ").prefix(2)
        return parts.compactMap { $0.first.map(String.init) }.joined().uppercased()
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: AppTheme.sectionSpacing) {
                topBar
                    .padding(.horizontal, AppTheme.screenHorizontalPadding)

                WalletCarouselView(
                    accounts: accounts,
                    transactions: transactions,
                    isBalanceHidden: $isBalanceHidden
                )

                VStack(alignment: .leading, spacing: AppTheme.sectionSpacing) {
                    if !activeCreditLineAccounts.isEmpty {
                        payLaterOwedCard
                    }

                    quickActionsRow

                    recentTransactionsSection
                }
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
            }
            .padding(.top, 12)
            .padding(.bottom, AppTheme.floatingTabBarClearance)
        }
        .background(GlassBackground())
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
        .sheet(isPresented: $isShowingProfileSheet) {
            ProfileSettingsSheet()
        }
        .sheet(isPresented: $isShowingRemindersSheet) {
            RemindersSheet(reminders: reminders)
        }
        .sheet(isPresented: $isShowingHelpSheet) {
            HelpGuideSheet()
        }
    }

    // MARK: - Top Row

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                Haptics.impactLight()
                isShowingProfileSheet = true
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

                    if avatarInitials.isEmpty {
                        Image(systemName: "person.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                    } else {
                        Text(avatarInitials)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: 44, height: 44)
                .background {
                    ZStack {
                        Circle().fill(.ultraThinMaterial)
                        Circle().fill(Color.white.opacity(0.38))
                    }
                    .shadow(
                        color: AppTheme.cardShadowColor,
                        radius: 12,
                        x: 0,
                        y: 4
                    )
                }
                .overlay(
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.65), Color.white.opacity(0.12)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.9
                        )
                        .allowsHitTesting(false)
                )
            }
            .buttonStyle(ScalePressButtonStyle(pressedScale: 0.93))
            .accessibilityLabel("Profile and settings")

            Spacer()

            RoundIconButton(
                systemName: "headphones",
                accessibilityLabel: "Help and quick-add guide"
            ) {
                isShowingHelpSheet = true
            }

            RoundIconButton(
                systemName: "bell.fill",
                accessibilityLabel: reminders.isEmpty ? "Reminders" : "Reminders, \(reminders.count) items",
                badgeCount: reminders.count
            ) {
                isShowingRemindersSheet = true
            }
        }
    }

    // MARK: - PayLater Summary Strip

    private var payLaterOwedCard: some View {
        let accent: Color = isPayLaterOverdue ? AppTheme.danger : Color(hex: "#8B5CF6")
        let subtitle: String = {
            if isPayLaterOverdue, let due = primaryCreditLineDueText {
                return "Overdue · \(due)"
            }
            if let due = primaryCreditLineDueText {
                return due
            }
            return "Available \(isBalanceHidden ? CurrencyFormatter.masked() : CurrencyFormatter.format(payLaterAvailable))"
        }()

        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(accent.opacity(0.13))
                    .frame(width: 38, height: 38)

                Image(systemName: "creditcard.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(accent)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("PayLater owed")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)

                Text(subtitle)
                    .font(.system(size: 12, weight: isPayLaterOverdue ? .semibold : .regular))
                    .foregroundStyle(isPayLaterOverdue ? AppTheme.danger : AppTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(isBalanceHidden ? CurrencyFormatter.masked() : CurrencyFormatter.format(payLaterOwed))
                .font(.system(size: 16, weight: .bold).monospacedDigit())
                .foregroundStyle(
                    isPayLaterOverdue
                        ? AppTheme.danger
                        : (payLaterOwed > .zero ? AppTheme.textPrimary : AppTheme.success)
                )
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .contentTransition(.numericText())
        }
        .glassCard(cornerRadius: 20, padding: 14)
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
            .glassCardSurface(cornerRadius: AppTheme.quickActionCornerRadius)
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

                Text("Tap below to log your first expense, income, or transfer.")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            Button {
                Haptics.impactLight()
                activeAddKind = AddTransactionKindWrapper(kind: .expense)
            } label: {
                Text("Add Expense")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(AppTheme.darkSurface))
            }
            .buttonStyle(ScalePressButtonStyle())
            .accessibilityLabel("Add your first expense")
        }
        .frame(maxWidth: .infinity)
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 26)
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
