import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Installment.createdAt, order: .reverse) private var installments: [Installment]
    @Query(sort: \Debt.createdAt, order: .reverse) private var debts: [Debt]

    @AppStorage("PaTrack.isBalanceHidden") private var isBalanceHidden: Bool = false
    @AppStorage("PaTrack.dismissedRecapMonthKeys") private var dismissedRecapMonthKeys: String = ""

    var onSeeAllTransactions: () -> Void = {}

    @State private var activeAddKind: AddTransactionKindWrapper? = nil
    @State private var isShowingTransferSheet: Bool = false
    @State private var isShowingPayAllDueSheet: Bool = false
    @State private var isShowingProfileSheet: Bool = false
    @State private var isShowingRemindersSheet: Bool = false
    @State private var isShowingHelpSheet: Bool = false
    @State private var activeRecapData: RecapMonthData? = nil
    @State private var isShowingRecapStory: Bool = false
    @State private var editingExpenseOrIncome: Transaction? = nil
    @State private var editingTransfer: Transaction? = nil
    @State private var pendingDeleteTransaction: Transaction? = nil
    @State private var pendingDeleteLinkInfo: TransactionLinkInfo = .none
    @State private var deleteErrorMessage: String? = nil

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

    private var utangIOweRemaining: Decimal {
        let sum = debts.reduce(Decimal.zero) { partial, debt in
            guard debt.direction == .iOwe, !debt.isPaidOff else { return partial }
            return partial + debt.remainingBalance
        }
        return CurrencyFormatter.rounded(sum)
    }

    private var totalIOweCombined: Decimal {
        CurrencyFormatter.rounded(utangIOweRemaining + payLaterOwed)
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

    private var primaryCreditLineAccount: Account? {
        InstallmentPaymentHelper.payLaterAccount(in: accounts) ?? activeCreditLineAccounts.first
    }

    private var primaryPayLaterDueSummary: PayLaterDueSummary? {
        guard let account = primaryCreditLineAccount else { return nil }
        return InstallmentPaymentHelper.dueSummary(
            for: account,
            installments: installments,
            transactions: transactions
        )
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

    private var readyRecapSummary: RecapMonthSummary? {
        guard let summary = RecapCalculator.readyBannerSummary(from: transactions) else {
            return nil
        }
        let dismissed = Set(
            dismissedRecapMonthKeys
                .split(separator: ",")
                .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        )
        return dismissed.contains(summary.monthKey) ? nil : summary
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
                    if let recapSummary = readyRecapSummary {
                        recapReadyBanner(recapSummary)
                    }

                    if !activeCreditLineAccounts.isEmpty {
                        payLaterOwedCard
                    }

                    if totalIOweCombined > .zero {
                        totalIOweLine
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
        .sheet(isPresented: $isShowingPayAllDueSheet) {
            if let payLater = primaryCreditLineAccount,
               let summary = primaryPayLaterDueSummary {
                PayAllPayLaterDueSheet(
                    payLaterAccount: payLater,
                    duePlans: summary.duePlans
                )
            }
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
        .fullScreenCover(isPresented: $isShowingRecapStory) {
            RecapStoryView(data: activeRecapData)
        }
        .confirmationDialog(
            TransactionDeletionHelper.confirmationTitle(for: pendingDeleteLinkInfo),
            isPresented: Binding(
                get: { pendingDeleteTransaction != nil },
                set: { if !$0 { pendingDeleteTransaction = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(TransactionDeletionHelper.confirmButtonTitle(for: pendingDeleteLinkInfo), role: .destructive) {
                if let target = pendingDeleteTransaction {
                    performDelete(target)
                }
                pendingDeleteTransaction = nil
            }
            Button("Cancel", role: .cancel) {
                pendingDeleteTransaction = nil
            }
        } message: {
            if let target = pendingDeleteTransaction {
                Text(TransactionDeletionHelper.confirmationMessage(for: target, linkInfo: pendingDeleteLinkInfo))
            }
        }
        .alert(
            "Could Not Delete",
            isPresented: Binding(
                get: { deleteErrorMessage != nil },
                set: { if !$0 { deleteErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                deleteErrorMessage = nil
            }
        } message: {
            Text(deleteErrorMessage ?? "An unexpected error occurred while deleting the transaction.")
        }
    }

    // MARK: - Top Row

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                Haptics.impactLight()
                isShowingProfileSheet = true
            } label: {
                Text("P")
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundStyle(AppTheme.textPrimary)
            }
            .buttonStyle(RoundIconButtonStyle())
            .accessibilityLabel("Profile")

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

    // MARK: - Monthly Recap Ready Banner

    private func recapReadyBanner(_ summary: RecapMonthSummary) -> some View {
        HStack(spacing: 12) {
            Button {
                Haptics.impactLight()
                activeRecapData = RecapCalculator.calculate(
                    for: summary.monthStart,
                    transactions: transactions
                )
                isShowingRecapStory = true
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(hex: "#4C9BFF").opacity(0.22))
                            .frame(width: 40, height: 40)

                        Image(systemName: "sparkles")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(Color(hex: "#4C9BFF"))
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Your \(summary.monthName) recap is ready")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)

                        Text("\(summary.personalityTitle) · Tap to play your story")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.76))
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open your \(summary.monthName) recap")

            Button {
                Haptics.selection()
                dismissRecapBanner(for: summary.monthKey)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.72))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.white.opacity(0.14)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss \(summary.monthName) recap banner")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#0E0E0E"), Color(hex: "#18294A")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(color: Color.black.opacity(0.16), radius: 12, x: 0, y: 6)
        )
    }

    private func dismissRecapBanner(for monthKey: String) {
        var existing = dismissedRecapMonthKeys
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !existing.contains(monthKey) {
            existing.append(monthKey)
            dismissedRecapMonthKeys = existing.joined(separator: ",")
        }
    }

    // MARK: - PayLater Summary Strip

    private var payLaterOwedCard: some View {
        let hasOverduePlan = primaryPayLaterDueSummary?.duePlans.contains(where: { $0.isOverdue() }) ?? false
        let showRed = isPayLaterOverdue || hasOverduePlan
        let accent: Color = showRed ? AppTheme.danger : Color(hex: "#8B5CF6")
        let subtitle: String = {
            if isPayLaterOverdue, let due = primaryCreditLineDueText {
                return "Overdue · \(due)"
            }
            if let due = primaryCreditLineDueText {
                return "\(due) · Available \(isBalanceHidden ? CurrencyFormatter.masked() : CurrencyFormatter.format(payLaterAvailable))"
            }
            return "Available \(isBalanceHidden ? CurrencyFormatter.masked() : CurrencyFormatter.format(payLaterAvailable))"
        }()

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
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
                        showRed
                            ? AppTheme.danger
                            : (payLaterOwed > .zero ? AppTheme.textPrimary : AppTheme.success)
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentTransition(.numericText())
            }

            if let summary = primaryPayLaterDueSummary {
                PayLaterDueSection(
                    summary: summary,
                    isMasked: isBalanceHidden
                ) {
                    isShowingPayAllDueSheet = true
                }
            }
        }
        .glassCard(cornerRadius: 20, padding: 14)
    }

    private var totalIOweLine: some View {
        HStack(spacing: 8) {
            Text("Total I owe")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)

            Text("·")
                .foregroundStyle(AppTheme.textTertiary)

            Text(
                isBalanceHidden
                    ? "Utang \(CurrencyFormatter.masked()) · PayLater \(CurrencyFormatter.masked())"
                    : "Utang \(CurrencyFormatter.format(utangIOweRemaining)) · PayLater \(CurrencyFormatter.format(payLaterOwed))"
            )
            .font(.system(size: 11, weight: .medium).monospacedDigit())
            .foregroundStyle(AppTheme.textTertiary)
            .lineLimit(1)
            .minimumScaleFactor(0.75)

            Spacer(minLength: 6)

            Text(isBalanceHidden ? CurrencyFormatter.masked() : CurrencyFormatter.format(totalIOweCombined))
                .font(.system(size: 13, weight: .bold).monospacedDigit())
                .foregroundStyle(AppTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassCardSurface(cornerRadius: 16)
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
                            openEditor(for: transaction)
                        } label: {
                            TransactionRowView(
                                transaction: transaction,
                                accounts: accounts
                            )
                        }
                        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.98))
                        .contextMenu {
                            Button {
                                openEditor(for: transaction)
                            } label: {
                                Label("Edit", systemImage: "pencil")
                            }

                            Button(role: .destructive) {
                                requestDelete(for: transaction)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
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

    // MARK: - Edit & Delete Helpers

    private func openEditor(for transaction: Transaction) {
        if transaction.kind == .transfer {
            editingTransfer = transaction
        } else {
            editingExpenseOrIncome = transaction
        }
    }

    private func requestDelete(for transaction: Transaction) {
        pendingDeleteLinkInfo = TransactionDeletionHelper.linkInfo(for: transaction, in: modelContext)
        pendingDeleteTransaction = transaction
    }

    private func performDelete(_ transaction: Transaction) {
        do {
            try TransactionDeletionHelper.delete(transaction: transaction, in: modelContext)
            Haptics.impactLight()
        } catch {
            deleteErrorMessage = error.localizedDescription
        }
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
