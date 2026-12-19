import SwiftData
import SwiftUI

struct AccountsView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Installment.createdAt, order: .reverse) private var installments: [Installment]

    @State private var isShowingAddAccount: Bool = false
    @State private var isShowingTransfer: Bool = false
    @State private var payBillPreset: PayBillPreset? = nil
    @State private var payAllDueAccount: Account? = nil
    @State private var renamingAccount: Account? = nil
    @State private var editingCreditLineAccount: Account? = nil
    @State private var pendingDeleteAccount: Account? = nil
    @State private var isArchivedExpanded: Bool = false
    @State private var saveErrorMessage: String? = nil

    private struct PayBillPreset: Identifiable {
        let id = UUID()
        let destinationUUID: UUID
        let owedAmount: Decimal
    }

    private var activeAccounts: [Account] {
        accounts.filter { !$0.isArchived }
    }

    private var activeWalletAccounts: [Account] {
        activeAccounts.filter { !$0.isCreditLine }
    }

    private var activeCreditLineAccounts: [Account] {
        activeAccounts.filter { $0.isCreditLine }
    }

    private var archivedAccounts: [Account] {
        accounts.filter { $0.isArchived }
    }

    private var totalActiveBalance: Decimal {
        BalanceCalculator.totalBalance(accounts: accounts, transactions: transactions)
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: AppTheme.sectionSpacing) {
                topBar

                totalSummaryCard

                activeWalletsSection

                if !activeCreditLineAccounts.isEmpty {
                    creditLinesSection
                }

                archivedAccountsSection
            }
            .padding(.horizontal, AppTheme.screenHorizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, AppTheme.floatingTabBarClearance)
        }
        .background(GlassBackground())
        .sheet(isPresented: $isShowingAddAccount) {
            AddAccountSheet(nextSortOrder: (accounts.map(\.sortOrder).max() ?? 0) + 1)
        }
        .sheet(isPresented: $isShowingTransfer) {
            TransferSheet()
        }
        .sheet(item: $payBillPreset) { preset in
            TransferSheet(
                presetDestinationAccountUUID: preset.destinationUUID,
                presetAmount: preset.owedAmount > .zero ? preset.owedAmount : nil
            )
        }
        .sheet(item: $payAllDueAccount) { account in
            let summary = InstallmentPaymentHelper.dueSummary(
                for: account,
                installments: installments,
                transactions: transactions
            )
            PayAllPayLaterDueSheet(
                payLaterAccount: account,
                duePlans: summary.duePlans
            )
        }
        .sheet(item: $renamingAccount) { account in
            RenameAccountSheet(account: account)
        }
        .sheet(item: $editingCreditLineAccount) { account in
            EditCreditLineSheet(account: account)
        }
        .confirmationDialog(
            "Delete account?",
            isPresented: Binding(
                get: { pendingDeleteAccount != nil },
                set: { if !$0 { pendingDeleteAccount = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete Account", role: .destructive) {
                if let account = pendingDeleteAccount {
                    deleteAccount(account)
                }
                pendingDeleteAccount = nil
            }
            Button("Cancel", role: .cancel) {
                pendingDeleteAccount = nil
            }
        } message: {
            if let account = pendingDeleteAccount {
                Text("Permanently remove \"\(account.name)\"? This action cannot be undone.")
            }
        }
        .alert(
            "Could Not Save",
            isPresented: Binding(
                get: { saveErrorMessage != nil },
                set: { if !$0 { saveErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { saveErrorMessage = nil }
        } message: {
            Text(saveErrorMessage ?? "An unexpected error occurred while updating the account.")
        }
    }

    // MARK: - Top Bar & Summary

    private var topBar: some View {
        HStack(spacing: 10) {
            Text("Accounts")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer()

            RoundIconButton(
                systemName: "arrow.left.arrow.right",
                accessibilityLabel: "Transfer between accounts"
            ) {
                isShowingTransfer = true
            }

            RoundIconButton(
                systemName: "plus",
                accessibilityLabel: "Add account"
            ) {
                isShowingAddAccount = true
            }
        }
        .padding(.top, 4)
    }

    private var totalSummaryCard: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Total Wallet & Savings Balance")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.7))

                Text(CurrencyFormatter.format(totalActiveBalance))
                    .font(.system(size: 28, weight: .bold).monospacedDigit())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            Spacer(minLength: 12)

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(activeWalletAccounts.count)")
                    .font(.system(size: 20, weight: .bold).monospacedDigit())
                    .foregroundStyle(.white)
                Text(activeWalletAccounts.count == 1 ? "Wallet" : "Wallets")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.68))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white.opacity(0.1))
            )
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.heroCornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#27272A"), AppTheme.darkSurface],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(color: Color.black.opacity(0.14), radius: 18, x: 0, y: 8)
        )
    }

    // MARK: - Account Sections

    private var activeWalletsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Wallets & Savings")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(AppTheme.textSecondary)

            if activeWalletAccounts.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "wallet.pass.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                    Text("No active wallet accounts")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Tap below to add your first account.")
                        .font(.system(size: 13))
                        .foregroundStyle(AppTheme.textSecondary)

                    Button {
                        Haptics.impactLight()
                        isShowingAddAccount = true
                    } label: {
                        Text("Add Account")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(AppTheme.darkSurface))
                    }
                    .buttonStyle(ScalePressButtonStyle())
                    .padding(.top, 4)
                }
                .frame(maxWidth: .infinity)
                .glassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 24)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(activeWalletAccounts) { account in
                        walletAccountCard(account)
                    }
                }
            }
        }
    }

    private var creditLinesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Credit Lines")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(AppTheme.textSecondary)

            LazyVStack(spacing: 12) {
                ForEach(activeCreditLineAccounts) { account in
                    creditLineCard(account)
                }
            }
        }
    }

    private var archivedAccountsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                Haptics.selection()
                withAnimation(.easeInOut(duration: 0.2)) {
                    isArchivedExpanded.toggle()
                }
            } label: {
                HStack {
                    Text("Archived (\(archivedAccounts.count))")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(AppTheme.textSecondary)

                    Spacer()

                    Image(systemName: isArchivedExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Toggle archived accounts section")

            if isArchivedExpanded || !archivedAccounts.isEmpty {
                if archivedAccounts.isEmpty {
                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(AppTheme.subtleFill)
                                .frame(width: 48, height: 48)
                            Image(systemName: "archivebox.fill")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                        }

                        Text("No archived accounts")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)

                        Text("Archive an account from its menu to hide it without losing transaction history.")
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.textSecondary)
                            .multilineTextAlignment(.center)

                        Button {
                            Haptics.selection()
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isArchivedExpanded = false
                            }
                        } label: {
                            Text("Hide")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(AppTheme.subtleFill))
                        }
                        .buttonStyle(ScalePressButtonStyle())
                    }
                    .frame(maxWidth: .infinity)
                    .glassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 20)
                } else if isArchivedExpanded {
                    LazyVStack(spacing: 12) {
                        ForEach(archivedAccounts) { account in
                            if account.isCreditLine {
                                creditLineCard(account)
                                    .opacity(0.78)
                            } else {
                                walletAccountCard(account)
                                    .opacity(0.78)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Wallet Card

    private func walletAccountCard(_ account: Account) -> some View {
        let balance = BalanceCalculator.balance(for: account, transactions: transactions)
        let accent = Color(hex: account.colorHex)
        let txCount = transactionCount(for: account)

        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(accent.opacity(0.14))
                    .frame(width: 46, height: 46)

                Image(systemName: account.iconName)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(accent)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(account.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    if account.isDefault {
                        Text("Default")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(AppTheme.accent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill(AppTheme.accent.opacity(0.12))
                            )
                    }
                }

                Text(txCount == 1 ? "1 transaction" : "\(txCount) transactions")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer(minLength: 8)

            Text(CurrencyFormatter.format(balance))
                .font(.system(size: 16, weight: .bold).monospacedDigit())
                .foregroundStyle(balance < .zero ? AppTheme.danger : AppTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            accountActionMenu(for: account)
        }
        .glassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 15)
    }

    // MARK: - Credit Line Card

    private func creditLineCard(_ account: Account) -> some View {
        let owed = BalanceCalculator.creditLineOwed(for: account, transactions: transactions)
        let available = BalanceCalculator.creditLineAvailable(for: account, transactions: transactions)
        let usage = BalanceCalculator.creditLineUsageFraction(for: account, transactions: transactions)
        let overdue = BalanceCalculator.isCreditLineOverdue(account, transactions: transactions)
        let dueSummary = InstallmentPaymentHelper.dueSummary(
            for: account,
            installments: installments,
            transactions: transactions
        )
        let isOverLimit = account.creditLimit > .zero && owed > account.creditLimit
        let accent = Color(hex: account.colorHex)
        let barColor: Color = (overdue || isOverLimit) ? AppTheme.danger : accent

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill((overdue ? AppTheme.danger : accent).opacity(0.14))
                        .frame(width: 46, height: 46)

                    Image(systemName: account.iconName)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(overdue ? AppTheme.danger : accent)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(account.name)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)

                        if overdue {
                            Text("Overdue")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(AppTheme.danger))
                        } else if isOverLimit {
                            Text("Over Limit")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(AppTheme.danger)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(AppTheme.danger.opacity(0.14)))
                        }
                    }

                    Text("Credit limit \(CurrencyFormatter.format(account.creditLimit))")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer(minLength: 6)

                accountActionMenu(for: account)
            }

            HStack(spacing: 12) {
                Text("Owed \(CurrencyFormatter.format(owed))")
                    .font(.system(size: 14, weight: .bold).monospacedDigit())
                    .foregroundStyle(
                        (overdue || isOverLimit)
                            ? AppTheme.danger
                            : (owed > .zero ? AppTheme.textPrimary : AppTheme.success)
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 8)

                Text("Available \(CurrencyFormatter.format(available))")
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundStyle(isOverLimit ? AppTheme.danger : AppTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            usageProgressBar(fraction: usage, tint: barColor)

            if !account.isArchived {
                PayLaterDueSection(summary: dueSummary) {
                    payAllDueAccount = account
                }
            }

            Divider()

            HStack(spacing: 8) {
                if let dueText = account.dueDayOrdinalText {
                    HStack(spacing: 5) {
                        Image(systemName: "calendar")
                            .font(.system(size: 11, weight: .semibold))
                        Text(dueText)
                            .font(.system(size: 12, weight: overdue ? .bold : .medium))
                    }
                    .foregroundStyle(overdue ? AppTheme.danger : AppTheme.textSecondary)
                } else {
                    Text("No due day set")
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.textTertiary)
                }

                Spacer(minLength: 8)

                if !account.isArchived {
                    Button {
                        Haptics.impactLight()
                        payBillPreset = PayBillPreset(
                            destinationUUID: account.uuid,
                            owedAmount: owed
                        )
                    } label: {
                        Text("Pay bill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                Capsule()
                                    .fill(overdue ? AppTheme.danger : AppTheme.darkSurface)
                            )
                    }
                    .buttonStyle(ScalePressButtonStyle(pressedScale: 0.94))
                }
            }
        }
        .glassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    private func usageProgressBar(fraction: Double, tint: Color) -> some View {
        let clamped = CGFloat(min(max(fraction, 0.0), 1.0))
        return GeometryReader { geometry in
            let width = max(CGFloat(0), geometry.size.width * clamped)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AppTheme.subtleFill)
                Capsule()
                    .fill(tint)
                    .frame(width: width)
            }
        }
        .frame(height: 8)
    }

    private func accountActionMenu(for account: Account) -> some View {
        let deletable = canDelete(account)
        let protectedAccount = isProtectedAccount(account)
        let archiveDisabled = !account.isArchived && !account.isCreditLine && activeWalletAccounts.count <= 1

        return Menu {
            if account.isCreditLine {
                Button {
                    editingCreditLineAccount = account
                } label: {
                    Label("Edit credit line", systemImage: "slider.horizontal.3")
                }
            }

            Button {
                renamingAccount = account
            } label: {
                Label("Rename", systemImage: "pencil")
            }

            if account.isArchived {
                Button {
                    toggleArchive(account)
                } label: {
                    Label("Unarchive", systemImage: "tray.and.arrow.up")
                }
            } else {
                Button {
                    toggleArchive(account)
                } label: {
                    Label("Archive", systemImage: "archivebox")
                }
                .disabled(archiveDisabled)
            }

            Divider()

            if deletable {
                Button(role: .destructive) {
                    pendingDeleteAccount = account
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            } else if protectedAccount {
                Button {} label: {
                    Label("Starter account cannot be deleted", systemImage: "lock.fill")
                }
                .disabled(true)
            } else {
                Button {} label: {
                    Label("Has transactions (archive instead)", systemImage: "info.circle")
                }
                .disabled(true)
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)
                .frame(width: 32, height: 32)
                .background(
                    Circle()
                        .fill(AppTheme.subtleFill)
                )
        }
        .accessibilityLabel("Account options for \(account.name)")
    }

    // MARK: - Rules & Mutations

    private func isProtectedAccount(_ account: Account) -> Bool {
        account.isProtectedStarterAccount
    }

    private func transactionCount(for account: Account) -> Int {
        transactions.reduce(0) { count, transaction in
            let matchesSource = transaction.account?.uuid == account.uuid
            let matchesDestination = transaction.destinationAccountUUID == account.uuid
            return count + ((matchesSource || matchesDestination) ? 1 : 0)
        }
    }

    private func canDelete(_ account: Account) -> Bool {
        !isProtectedAccount(account) && transactionCount(for: account) == 0
    }

    private func toggleArchive(_ account: Account) {
        if !account.isArchived && !account.isCreditLine && activeWalletAccounts.count <= 1 {
            return
        }
        let previousState = account.isArchived
        account.isArchived.toggle()
        do {
            try modelContext.save()
            NotificationScheduler.shared.scheduleDebouncedRebuild()
            Haptics.impactLight()
        } catch {
            account.isArchived = previousState
            saveErrorMessage = error.localizedDescription
        }
    }

    private func deleteAccount(_ account: Account) {
        guard canDelete(account) else { return }
        modelContext.delete(account)
        do {
            try modelContext.save()
            NotificationScheduler.shared.scheduleDebouncedRebuild()
            Haptics.impactLight()
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }
}

// MARK: - Edit Credit Line Sheet

private struct EditCreditLineSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let account: Account

    @State private var limitInput: AmountInputState
    @State private var hasDueDay: Bool
    @State private var selectedDueDay: Int
    @State private var isSaving: Bool = false
    @State private var saveErrorMessage: String? = nil

    init(account: Account) {
        self.account = account
        _limitInput = State(initialValue: AmountInputState(initialAmount: account.creditLimit))
        let existingDay = account.safeDueDay
        _hasDueDay = State(initialValue: existingDay > 0)
        _selectedDueDay = State(initialValue: existingDay > 0 ? existingDay : 15)
    }

    private var canSave: Bool {
        limitInput.isPositive
    }

    var body: some View {
        ZStack {
            GlassBackground()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        RoundIconButton(systemName: "xmark", accessibilityLabel: "Close") {
                            dismiss()
                        }
                        Spacer()
                        Text("Edit Credit Line")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Color.clear.frame(width: 44, height: 44)
                    }

                    VStack(spacing: 4) {
                        Text("\(account.name) Limit")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)

                        Text(limitInput.formattedDisplay)
                            .font(.system(size: 34, weight: .bold).monospacedDigit())
                            .foregroundStyle(limitInput.isPositive ? AppTheme.textPrimary : AppTheme.textTertiary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                            .contentTransition(.numericText())
                    }
                    .frame(maxWidth: .infinity)
                    .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)

                    AmountKeypadView(input: $limitInput)

                    VStack(alignment: .leading, spacing: 14) {
                        Toggle(isOn: $hasDueDay.animation(.easeInOut(duration: 0.2))) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Monthly Due Day")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text("Optional — used to flag overdue bills.")
                                    .font(.system(size: 12))
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                        }
                        .tint(AppTheme.accent)

                        if hasDueDay {
                            Divider()
                            Stepper(value: $selectedDueDay, in: 1...31) {
                                HStack {
                                    Text("Due Date")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                    Spacer()
                                    Text("Due on the \(Account.ordinalString(for: selectedDueDay))")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(AppTheme.accent)
                                }
                            }
                        }
                    }
                    .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
                }
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                Button {
                    saveCreditLine()
                } label: {
                    Text(isSaving ? "Saving…" : "Save Credit Line")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            Capsule()
                                .fill((canSave && !isSaving) ? AppTheme.darkSurface : AppTheme.textTertiary.opacity(0.45))
                        )
                }
                .buttonStyle(ScalePressButtonStyle())
                .disabled(!canSave || isSaving)
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.top, 10)
                .padding(.bottom, 12)
            }
            .background(AppTheme.background.opacity(0.96))
        }
        .alert(
            "Could Not Save",
            isPresented: Binding(
                get: { saveErrorMessage != nil },
                set: { if !$0 { saveErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { saveErrorMessage = nil }
        } message: {
            Text(saveErrorMessage ?? "An unexpected error occurred while saving credit line settings.")
        }
    }

    private func saveCreditLine() {
        guard !isSaving, canSave else { return }
        isSaving = true
        let previousLimit = account.creditLimit
        let previousDueDay = account.dueDay

        account.creditLimit = limitInput.decimalValue
        account.dueDay = hasDueDay ? selectedDueDay : 0

        do {
            try modelContext.save()
            NotificationScheduler.shared.scheduleDebouncedRebuild()
            Haptics.impactLight()
            dismiss()
        } catch {
            account.creditLimit = previousLimit
            account.dueDay = previousDueDay
            isSaving = false
            saveErrorMessage = error.localizedDescription
        }
    }
}

// MARK: - Add Account Sheet

private struct AddAccountSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let nextSortOrder: Int

    @State private var name: String = ""
    @State private var startingBalanceInput = AmountInputState()
    @State private var selectedIcon: String = "building.columns.fill"
    @State private var selectedColorHex: String = "#2F7DE1"
    @State private var isSaving: Bool = false
    @State private var saveErrorMessage: String? = nil

    private let iconOptions = [
        "building.columns.fill",
        "creditcard.fill",
        "wallet.pass.fill",
        "banknote.fill",
        "iphone",
        "briefcase.fill"
    ]

    private let colorOptions = [
        "#2F7DE1",
        "#10B981",
        "#6366F1",
        "#F97316",
        "#EC4899",
        "#1C1C1E"
    ]

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !trimmedName.isEmpty
    }

    var body: some View {
        ZStack {
            GlassBackground()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    headerBar

                    nameAndStyleCard

                    startingBalanceCard

                    AmountKeypadView(input: $startingBalanceInput)
                }
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                Button {
                    saveAccount()
                } label: {
                    Text(isSaving ? "Saving…" : "Add Account")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            Capsule()
                                .fill((canSave && !isSaving) ? AppTheme.darkSurface : AppTheme.textTertiary.opacity(0.45))
                        )
                }
                .buttonStyle(ScalePressButtonStyle())
                .disabled(!canSave || isSaving)
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.top, 10)
                .padding(.bottom, 12)
            }
            .background(AppTheme.background.opacity(0.96))
        }
        .alert(
            "Could Not Save",
            isPresented: Binding(
                get: { saveErrorMessage != nil },
                set: { if !$0 { saveErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { saveErrorMessage = nil }
        } message: {
            Text(saveErrorMessage ?? "An unexpected error occurred while creating the account.")
        }
    }

    private var headerBar: some View {
        HStack {
            RoundIconButton(systemName: "xmark", accessibilityLabel: "Close") {
                dismiss()
            }
            Spacer()
            Text("New Account")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
    }

    private var nameAndStyleCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Account Name")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                TextField("e.g., Savings Bank, E-Wallet", text: $name)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary)
                    .submitLabel(.done)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("Icon")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                HStack(spacing: 10) {
                    ForEach(iconOptions, id: \.self) { icon in
                        let isSelected = selectedIcon == icon
                        Button {
                            Haptics.selection()
                            selectedIcon = icon
                        } label: {
                            Image(systemName: icon)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(isSelected ? .white : AppTheme.textPrimary)
                                .frame(width: 42, height: 42)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(isSelected ? Color(hex: selectedColorHex) : AppTheme.subtleFill)
                                )
                        }
                        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.92))
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Color")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                HStack(spacing: 12) {
                    ForEach(colorOptions, id: \.self) { hex in
                        let isSelected = selectedColorHex == hex
                        Button {
                            Haptics.selection()
                            selectedColorHex = hex
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 30, height: 30)
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                            }
                        }
                        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.9))
                    }
                }
            }
        }
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    private var startingBalanceCard: some View {
        VStack(spacing: 4) {
            Text("Starting Balance")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            Text(startingBalanceInput.formattedDisplay)
                .font(.system(size: 32, weight: .bold).monospacedDigit())
                .foregroundStyle(AppTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity)
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    private func saveAccount() {
        guard !isSaving, canSave else { return }
        isSaving = true

        let account = Account(
            name: trimmedName,
            iconName: selectedIcon,
            colorHex: selectedColorHex,
            initialBalance: startingBalanceInput.decimalValue,
            isDefault: false,
            isArchived: false,
            sortOrder: nextSortOrder
        )

        modelContext.insert(account)
        do {
            try modelContext.save()
            NotificationScheduler.shared.scheduleDebouncedRebuild()
            Haptics.impactLight()
            dismiss()
        } catch {
            modelContext.delete(account)
            isSaving = false
            saveErrorMessage = error.localizedDescription
        }
    }
}

// MARK: - Rename Account Sheet

private struct RenameAccountSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let account: Account
    @State private var name: String
    @State private var isSaving: Bool = false
    @State private var saveErrorMessage: String? = nil

    init(account: Account) {
        self.account = account
        _name = State(initialValue: account.name)
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ZStack {
            GlassBackground()

            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    RoundIconButton(systemName: "xmark", accessibilityLabel: "Close") {
                        dismiss()
                    }
                    Spacer()
                    Text("Rename Account")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Account Name")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)

                    TextField("Account name", text: $name)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                        .submitLabel(.done)
                }
                .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)

                Button {
                    saveRename()
                } label: {
                    Text(isSaving ? "Saving…" : "Save Name")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            Capsule()
                                .fill((!trimmedName.isEmpty && !isSaving) ? AppTheme.darkSurface : AppTheme.textTertiary.opacity(0.45))
                        )
                }
                .buttonStyle(ScalePressButtonStyle())
                .disabled(trimmedName.isEmpty || isSaving)

                Spacer()
            }
            .padding(.horizontal, AppTheme.screenHorizontalPadding)
            .padding(.top, 14)
        }
        .presentationDetents([.height(290)])
        .alert(
            "Could Not Rename",
            isPresented: Binding(
                get: { saveErrorMessage != nil },
                set: { if !$0 { saveErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { saveErrorMessage = nil }
        } message: {
            Text(saveErrorMessage ?? "An unexpected error occurred while renaming the account.")
        }
    }

    private func saveRename() {
        guard !isSaving, !trimmedName.isEmpty else { return }
        isSaving = true
        let previousName = account.name
        account.name = trimmedName
        do {
            try modelContext.save()
            NotificationScheduler.shared.scheduleDebouncedRebuild()
            Haptics.impactLight()
            dismiss()
        } catch {
            account.name = previousName
            isSaving = false
            saveErrorMessage = error.localizedDescription
        }
    }
}

#Preview {
    AccountsView()
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}
