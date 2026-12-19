import SwiftData
import SwiftUI

struct AccountsView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]

    @State private var isShowingAddAccount: Bool = false
    @State private var isShowingTransfer: Bool = false
    @State private var renamingAccount: Account? = nil
    @State private var pendingDeleteAccount: Account? = nil

    private var activeAccounts: [Account] {
        accounts.filter { !$0.isArchived }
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

                activeAccountsSection

                if !archivedAccounts.isEmpty {
                    archivedAccountsSection
                }
            }
            .padding(.horizontal, AppTheme.screenHorizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, AppTheme.floatingTabBarClearance)
        }
        .background(AppTheme.background.ignoresSafeArea())
        .sheet(isPresented: $isShowingAddAccount) {
            AddAccountSheet(nextSortOrder: (accounts.map(\.sortOrder).max() ?? 0) + 1)
        }
        .sheet(isPresented: $isShowingTransfer) {
            TransferSheet()
        }
        .sheet(item: $renamingAccount) { account in
            RenameAccountSheet(account: account)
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
                Text("Total Across Active Accounts")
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
                Text("\(activeAccounts.count)")
                    .font(.system(size: 20, weight: .bold).monospacedDigit())
                    .foregroundStyle(.white)
                Text(activeAccounts.count == 1 ? "Active" : "Active")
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

    private var activeAccountsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Active Wallets")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(AppTheme.textSecondary)

            if activeAccounts.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "wallet.pass.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                    Text("No active accounts")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Tap the + button to add your first account.")
                        .font(.system(size: 13))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 24)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(activeAccounts) { account in
                        accountCard(account)
                    }
                }
            }
        }
    }

    private var archivedAccountsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Archived")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(AppTheme.textSecondary)

            LazyVStack(spacing: 12) {
                ForEach(archivedAccounts) { account in
                    accountCard(account)
                        .opacity(0.78)
                }
            }
        }
    }

    private func accountCard(_ account: Account) -> some View {
        let balance = BalanceCalculator.balance(for: account, transactions: transactions)
        let accent = Color(hex: account.colorHex)
        let txCount = transactionCount(for: account)
        let deletable = canDelete(account)
        let protectedAccount = isProtectedAccount(account)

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

            Menu {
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
                    .disabled(activeAccounts.count <= 1)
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
                        Label("Cash & GCash cannot be deleted", systemImage: "lock.fill")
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
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 15)
    }

    // MARK: - Rules & Mutations

    private func isProtectedAccount(_ account: Account) -> Bool {
        let lower = account.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return account.isDefault || lower == "cash" || lower == "gcash"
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
        if !account.isArchived && activeAccounts.count <= 1 {
            return
        }
        account.isArchived.toggle()
        do {
            try modelContext.save()
        } catch {
            assertionFailure("Failed to toggle account archive state: \(error)")
        }
        Haptics.impactLight()
    }

    private func deleteAccount(_ account: Account) {
        guard canDelete(account) else { return }
        modelContext.delete(account)
        do {
            try modelContext.save()
        } catch {
            assertionFailure("Failed to delete account: \(error)")
        }
        Haptics.impactLight()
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
            AppTheme.background.ignoresSafeArea()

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
                    Text("Add Account")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            Capsule()
                                .fill(canSave ? AppTheme.darkSurface : AppTheme.textTertiary.opacity(0.45))
                        )
                }
                .buttonStyle(ScalePressButtonStyle())
                .disabled(!canSave)
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.top, 10)
                .padding(.bottom, 12)
            }
            .background(AppTheme.background.opacity(0.96))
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
        guard canSave else { return }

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
        } catch {
            assertionFailure("Failed to create account: \(error)")
        }

        Haptics.impactLight()
        dismiss()
    }
}

// MARK: - Rename Account Sheet

private struct RenameAccountSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let account: Account
    @State private var name: String

    init(account: Account) {
        self.account = account
        _name = State(initialValue: account.name)
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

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
                    Text("Save Name")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            Capsule()
                                .fill(!trimmedName.isEmpty ? AppTheme.darkSurface : AppTheme.textTertiary.opacity(0.45))
                        )
                }
                .buttonStyle(ScalePressButtonStyle())
                .disabled(trimmedName.isEmpty)

                Spacer()
            }
            .padding(.horizontal, AppTheme.screenHorizontalPadding)
            .padding(.top, 14)
        }
        .presentationDetents([.height(290)])
    }

    private func saveRename() {
        guard !trimmedName.isEmpty else { return }
        account.name = trimmedName
        do {
            try modelContext.save()
        } catch {
            assertionFailure("Failed to rename account: \(error)")
        }
        Haptics.impactLight()
        dismiss()
    }
}

#Preview {
    AccountsView()
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}
