import SwiftData
import SwiftUI

struct AddTransactionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]

    private let editingTransaction: Transaction?

    @State private var selectedKind: TransactionKind
    @State private var amountInput: AmountInputState
    @State private var selectedExpenseCategory: ExpenseCategory
    @State private var selectedIncomeCategory: IncomeCategory
    @State private var selectedAccountUUID: UUID?
    @State private var date: Date
    @State private var note: String
    @State private var isSaving: Bool = false
    @State private var isShowingDeleteConfirm: Bool = false
    @State private var deleteLinkInfo: TransactionLinkInfo = .none
    @State private var saveErrorMessage: String? = nil

    @FocusState private var isNoteFocused: Bool

    init(initialKind: TransactionKind = .expense, editingTransaction: Transaction? = nil) {
        self.editingTransaction = editingTransaction

        if let transaction = editingTransaction {
            let safeKind: TransactionKind = transaction.kind == .income ? .income : .expense
            _selectedKind = State(initialValue: safeKind)
            _amountInput = State(initialValue: AmountInputState(initialAmount: transaction.amount))
            _selectedExpenseCategory = State(initialValue: transaction.expenseCategory)
            _selectedIncomeCategory = State(initialValue: transaction.incomeCategory)
            _selectedAccountUUID = State(initialValue: transaction.account?.uuid)
            _date = State(initialValue: transaction.date)

            let combinedNote: String
            let trimmedTitle = transaction.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedNote = transaction.note.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedTitle.isEmpty && !trimmedNote.isEmpty {
                combinedNote = "\(trimmedTitle) — \(trimmedNote)"
            } else if !trimmedNote.isEmpty {
                combinedNote = trimmedNote
            } else {
                combinedNote = trimmedTitle
            }
            _note = State(initialValue: combinedNote)
        } else {
            let safeKind: TransactionKind = initialKind == .income ? .income : .expense
            _selectedKind = State(initialValue: safeKind)
            _amountInput = State(initialValue: AmountInputState())
            _selectedExpenseCategory = State(initialValue: .food)
            _selectedIncomeCategory = State(initialValue: .allowance)
            _selectedAccountUUID = State(initialValue: nil)
            _date = State(initialValue: Date())
            _note = State(initialValue: "")
        }
    }

    private var availableAccounts: [Account] {
        let active = accounts.filter { !$0.isArchived }
        if let existingAccount = editingTransaction?.account,
           existingAccount.isArchived,
           !active.contains(where: { $0.uuid == existingAccount.uuid }) {
            return active + [existingAccount]
        }
        return active
    }

    private var selectedAccount: Account? {
        if let selectedAccountUUID,
           let match = availableAccounts.first(where: { $0.uuid == selectedAccountUUID }) {
            return match
        }
        return BalanceCalculator.defaultAccount(from: availableAccounts)
    }

    private var canSave: Bool {
        amountInput.isPositive && selectedAccount != nil
    }

    private var activeAmountColor: Color {
        guard amountInput.isPositive else { return AppTheme.textTertiary }
        return selectedKind == .income ? AppTheme.success : AppTheme.danger
    }

    private var creditLimitWarningMessage: String? {
        guard selectedKind == .expense,
              amountInput.isPositive,
              let account = selectedAccount,
              account.isCreditLine,
              account.creditLimit > .zero else {
            return nil
        }

        var projectedBalance = BalanceCalculator.balance(for: account, transactions: transactions)
        if let existing = editingTransaction,
           existing.account?.uuid == account.uuid {
            switch existing.kind {
            case .expense:
                projectedBalance += existing.amount
            case .income:
                projectedBalance -= existing.amount
            case .transfer:
                projectedBalance += existing.amount
            }
        }
        projectedBalance -= amountInput.decimalValue

        let projectedOwed = projectedBalance < .zero ? CurrencyFormatter.rounded(-projectedBalance) : .zero
        guard projectedOwed > account.creditLimit else {
            return nil
        }

        let overAmount = CurrencyFormatter.rounded(projectedOwed - account.creditLimit)
        return "Exceeds \(account.name) limit of \(CurrencyFormatter.format(account.creditLimit)) by \(CurrencyFormatter.format(overAmount)). You can still save."
    }

    var body: some View {
        ZStack {
            GlassBackground()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    headerBar

                    kindSwitcher

                    amountDisplayCard

                    AmountKeypadView(input: $amountInput)

                    categorySection

                    detailsCard

                    if editingTransaction != nil {
                        deleteTransactionButton
                    }
                }
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
        }
        .safeAreaInset(edge: .bottom) {
            saveFooter
        }
        .onAppear {
            if selectedAccountUUID == nil {
                selectedAccountUUID = BalanceCalculator.defaultAccount(from: availableAccounts)?.uuid
            }
        }
        .confirmationDialog(
            TransactionDeletionHelper.confirmationTitle(for: deleteLinkInfo),
            isPresented: $isShowingDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button(TransactionDeletionHelper.confirmButtonTitle(for: deleteLinkInfo), role: .destructive) {
                deleteEditingTransaction()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let existing = editingTransaction {
                Text(TransactionDeletionHelper.confirmationMessage(for: existing, linkInfo: deleteLinkInfo))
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
            Text(saveErrorMessage ?? "An unexpected error occurred while saving.")
        }
    }

    // MARK: - Header & Kind Switcher

    private var headerBar: some View {
        HStack {
            RoundIconButton(
                systemName: "xmark",
                accessibilityLabel: "Close"
            ) {
                dismiss()
            }

            Spacer()

            Text(editingTransaction == nil ? "Add Transaction" : "Edit Transaction")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer()

            Color.clear
                .frame(width: 44, height: 44)
        }
    }

    private var kindSwitcher: some View {
        HStack(spacing: 6) {
            kindTabButton(title: "Expense", kind: .expense)
            kindTabButton(title: "Income", kind: .income)
        }
        .padding(4)
        .glassCardSurface(cornerRadius: 24)
    }

    private func kindTabButton(title: String, kind: TransactionKind) -> some View {
        let isSelected = selectedKind == kind

        return Button {
            guard selectedKind != kind else { return }
            Haptics.selection()
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedKind = kind
            }
        } label: {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isSelected ? .white : AppTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    Capsule()
                        .fill(isSelected ? AppTheme.darkSurface : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Amount Display

    private var amountDisplayCard: some View {
        VStack(spacing: 4) {
            Text(selectedKind == .expense ? "Expense Amount" : "Income Amount")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            Text(amountInput.formattedDisplay)
                .font(.system(size: 36, weight: .bold).monospacedDigit())
                .foregroundStyle(activeAmountColor)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())

            if let warning = creditLimitWarningMessage {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text(warning)
                        .font(.system(size: 12, weight: .semibold))
                        .multilineTextAlignment(.center)
                }
                .foregroundStyle(AppTheme.danger)
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)
    }

    // MARK: - Category Grid

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Category")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)

            let columns = [
                GridItem(.adaptive(minimum: 104), spacing: 8)
            ]

            if selectedKind == .expense {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(ExpenseCategory.allCases) { category in
                        categoryChip(
                            title: category.displayName,
                            iconName: category.iconName,
                            accentHex: category.colorHex,
                            isSelected: selectedExpenseCategory == category
                        ) {
                            Haptics.selection()
                            selectedExpenseCategory = category
                        }
                    }
                }
            } else {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(IncomeCategory.allCases) { category in
                        categoryChip(
                            title: category.displayName,
                            iconName: category.iconName,
                            accentHex: category.colorHex,
                            isSelected: selectedIncomeCategory == category
                        ) {
                            Haptics.selection()
                            selectedIncomeCategory = category
                        }
                    }
                }
            }
        }
    }

    private func categoryChip(
        title: String,
        iconName: String,
        accentHex: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        let tint = Color(hex: accentHex)

        return Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: iconName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isSelected ? .white : tint)

                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isSelected ? .white : AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(AppTheme.darkSurface)
                        .shadow(color: Color.black.opacity(0.14), radius: 8, x: 0, y: 3)
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(.ultraThinMaterial)
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white.opacity(0.50))
                    }
                    .shadow(color: AppTheme.cardShadowColor, radius: 6, x: 0, y: 2)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        Color.white.opacity(isSelected ? 0.12 : 0.58),
                        lineWidth: 0.7
                    )
                    .allowsHitTesting(false)
            )
        }
        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.95))
    }

    // MARK: - Account, Date, Note

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Account")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                if availableAccounts.isEmpty {
                    Text("No active accounts available.")
                        .font(.system(size: 13))
                        .foregroundStyle(AppTheme.danger)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(availableAccounts) { account in
                                let isSelected = selectedAccount?.uuid == account.uuid
                                let accent = Color(hex: account.colorHex)

                                Button {
                                    Haptics.selection()
                                    selectedAccountUUID = account.uuid
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: account.iconName)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(isSelected ? .white : accent)

                                        Text(account.name)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(isSelected ? .white : AppTheme.textPrimary)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 9)
                                    .background(
                                        Capsule()
                                            .fill(isSelected ? AppTheme.darkSurface : AppTheme.subtleFill)
                                    )
                                }
                                .buttonStyle(ScalePressButtonStyle(pressedScale: 0.95))
                            }
                        }
                    }
                }
            }

            Divider()

            DatePicker(
                "Date",
                selection: $date,
                displayedComponents: [.date]
            )
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(AppTheme.textPrimary)
            .tint(AppTheme.accent)

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Note")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                TextField("Optional note (e.g., Lunch, Jeepney fare)", text: $note)
                    .font(.system(size: 15))
                    .foregroundStyle(AppTheme.textPrimary)
                    .focused($isNoteFocused)
                    .submitLabel(.done)
            }
        }
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    // MARK: - Delete Button & Save Footer

    private var deleteTransactionButton: some View {
        Button(role: .destructive) {
            guard let existing = editingTransaction else { return }
            Haptics.impactLight()
            deleteLinkInfo = TransactionDeletionHelper.linkInfo(for: existing, in: modelContext)
            isShowingDeleteConfirm = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "trash.fill")
                Text("Delete transaction")
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(AppTheme.danger)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .opaqueGlassCardSurface(cornerRadius: 18)
        }
        .buttonStyle(ScalePressButtonStyle())
        .disabled(isSaving)
        .accessibilityLabel("Delete transaction")
    }

    private var saveFooter: some View {
        VStack(spacing: 0) {
            Button {
                saveTransaction()
            } label: {
                Text(isSaving ? "Saving…" : (editingTransaction == nil ? "Save Transaction" : "Save Changes"))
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
        .background(.ultraThinMaterial)
    }

    // MARK: - Persistence

    private func saveTransaction() {
        guard !isSaving, canSave, let account = selectedAccount else { return }
        isSaving = true

        let amount = amountInput.decimalValue
        let categoryRaw = selectedKind == .expense
            ? selectedExpenseCategory.rawValue
            : selectedIncomeCategory.rawValue
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        var insertedTransaction: Transaction? = nil
        if let existing = editingTransaction {
            existing.kind = selectedKind
            existing.amount = amount
            existing.categoryRawValue = categoryRaw
            existing.account = account
            existing.accountNameSnapshot = account.name
            existing.destinationAccountUUID = nil
            existing.destinationAccountName = ""
            existing.date = date
            existing.title = ""
            existing.note = trimmedNote
        } else {
            let newTransaction = Transaction(
                kind: selectedKind,
                amount: amount,
                categoryRawValue: categoryRaw,
                title: "",
                note: trimmedNote,
                date: date,
                accountNameSnapshot: account.name
            )
            modelContext.insert(newTransaction)
            newTransaction.account = account
            insertedTransaction = newTransaction
        }

        do {
            try modelContext.save()
            NotificationScheduler.shared.scheduleDebouncedRebuild()
            Haptics.impactLight()
            dismiss()
        } catch {
            if let insertedTransaction {
                modelContext.delete(insertedTransaction)
            }
            isSaving = false
            saveErrorMessage = error.localizedDescription
        }
    }

    private func deleteEditingTransaction() {
        guard !isSaving, let existing = editingTransaction else { return }
        isSaving = true
        do {
            try TransactionDeletionHelper.delete(transaction: existing, in: modelContext)
            Haptics.impactLight()
            dismiss()
        } catch {
            isSaving = false
            saveErrorMessage = error.localizedDescription
        }
    }
}

#Preview {
    AddTransactionSheet(initialKind: .expense)
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}
