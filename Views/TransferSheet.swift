import SwiftData
import SwiftUI

struct TransferSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Account.sortOrder) private var accounts: [Account]

    private let editingTransaction: Transaction?
    private let isBillPaymentPreset: Bool

    @State private var fromAccountUUID: UUID?
    @State private var toAccountUUID: UUID?
    @State private var amountInput: AmountInputState
    @State private var date: Date
    @State private var note: String
    @State private var isSaving: Bool = false
    @State private var isShowingDeleteConfirm: Bool = false
    @State private var saveErrorMessage: String? = nil

    init(
        editingTransaction: Transaction? = nil,
        presetDestinationAccountUUID: UUID? = nil,
        presetAmount: Decimal? = nil
    ) {
        self.editingTransaction = editingTransaction
        self.isBillPaymentPreset = editingTransaction == nil && presetDestinationAccountUUID != nil

        if let transaction = editingTransaction {
            _fromAccountUUID = State(initialValue: transaction.account?.uuid)
            _toAccountUUID = State(initialValue: transaction.destinationAccountUUID)
            _amountInput = State(initialValue: AmountInputState(initialAmount: transaction.amount))
            _date = State(initialValue: transaction.date)
            _note = State(initialValue: transaction.note)
        } else {
            _fromAccountUUID = State(initialValue: nil)
            _toAccountUUID = State(initialValue: presetDestinationAccountUUID)
            if let presetAmount, presetAmount > .zero {
                _amountInput = State(initialValue: AmountInputState(initialAmount: presetAmount))
            } else {
                _amountInput = State(initialValue: AmountInputState())
            }
            _date = State(initialValue: Date())
            _note = State(initialValue: presetDestinationAccountUUID != nil ? "PayLater bill payment" : "")
        }
    }

    private var availableAccounts: [Account] {
        var result = accounts.filter { !$0.isArchived }
        if let existingFrom = editingTransaction?.account,
           existingFrom.isArchived,
           !result.contains(where: { $0.uuid == existingFrom.uuid }) {
            result.append(existingFrom)
        }
        if let existingToUUID = editingTransaction?.destinationAccountUUID,
           let existingTo = accounts.first(where: { $0.uuid == existingToUUID }),
           existingTo.isArchived,
           !result.contains(where: { $0.uuid == existingTo.uuid }) {
            result.append(existingTo)
        }
        return result
    }

    /// Source account picker never offers credit-line accounts.
    private var sourceAccounts: [Account] {
        availableAccounts.filter { !$0.isCreditLine }
    }

    /// Destination picker includes all active accounts (including PayLater for bill payments).
    private var destinationAccounts: [Account] {
        availableAccounts
    }

    private var fromAccount: Account? {
        guard let fromAccountUUID else { return nil }
        return sourceAccounts.first { $0.uuid == fromAccountUUID }
    }

    private var toAccount: Account? {
        guard let toAccountUUID else { return nil }
        return destinationAccounts.first { $0.uuid == toAccountUUID }
    }

    private var canSwap: Bool {
        guard let to = toAccount, fromAccount != nil else { return false }
        return !to.isCreditLine
    }

    private var hasValidAccountPair: Bool {
        !sourceAccounts.isEmpty && destinationAccounts.count >= 2
    }

    private var canSave: Bool {
        guard amountInput.isPositive,
              let from = fromAccount,
              let to = toAccount,
              !from.isCreditLine else {
            return false
        }
        return from.uuid != to.uuid
    }

    private var sheetTitle: String {
        if editingTransaction != nil {
            return "Edit Transfer"
        }
        return isBillPaymentPreset ? "Pay Bill" : "Transfer"
    }

    var body: some View {
        ZStack {
            GlassBackground()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    headerBar

                    accountsCard

                    amountDisplayCard

                    AmountKeypadView(input: $amountInput)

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
            assignDefaultAccountsIfNeeded()
        }
        .confirmationDialog(
            "Delete this transaction?",
            isPresented: $isShowingDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete Transaction", role: .destructive) {
                deleteEditingTransfer()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Delete this transaction? This can't be undone. Both accounts will be updated.")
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
            Text(saveErrorMessage ?? "An unexpected error occurred while saving the transfer.")
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack {
            RoundIconButton(
                systemName: "xmark",
                accessibilityLabel: "Close"
            ) {
                dismiss()
            }

            Spacer()

            Text(sheetTitle)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer()

            Color.clear
                .frame(width: 44, height: 44)
        }
    }

    // MARK: - Account Pickers

    private var accountsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !hasValidAccountPair {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(AppTheme.danger)
                    Text("You need at least one non-credit wallet and another account to record a transfer.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            } else {
                accountSelectorRow(
                    label: "From",
                    options: sourceAccounts,
                    selectedUUID: fromAccountUUID,
                    onSelect: selectFromAccount
                )

                HStack {
                    Rectangle()
                        .fill(AppTheme.subtleFill)
                        .frame(height: 1)

                    Button {
                        guard canSwap else { return }
                        Haptics.selection()
                        let previousFrom = fromAccountUUID
                        fromAccountUUID = toAccountUUID
                        toAccountUUID = previousFrom
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(canSwap ? AppTheme.accent : AppTheme.textTertiary)
                            .frame(width: 32, height: 32)
                            .background(
                                Circle()
                                    .fill(canSwap ? AppTheme.accent.opacity(0.12) : AppTheme.subtleFill)
                            )
                    }
                    .buttonStyle(ScalePressButtonStyle(pressedScale: 0.9))
                    .disabled(!canSwap)
                    .accessibilityLabel("Swap accounts")

                    Rectangle()
                        .fill(AppTheme.subtleFill)
                        .frame(height: 1)
                }

                accountSelectorRow(
                    label: "To",
                    options: destinationAccounts,
                    selectedUUID: toAccountUUID,
                    onSelect: selectToAccount
                )
            }
        }
        .glassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    private func accountSelectorRow(
        label: String,
        options: [Account],
        selectedUUID: UUID?,
        onSelect: @escaping (Account) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(options) { account in
                        let isSelected = selectedUUID == account.uuid
                        let accent = AppTheme.accountColor(account)

                        Button {
                            Haptics.selection()
                            onSelect(account)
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

    // MARK: - Amount Display

    private var amountDisplayCard: some View {
        VStack(spacing: 4) {
            Text(isBillPaymentPreset ? "Payment Amount" : "Transfer Amount")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            Text(amountInput.formattedDisplay)
                .font(.system(size: 36, weight: .bold).monospacedDigit())
                .foregroundStyle(amountInput.isPositive ? AppTheme.accent : AppTheme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity)
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)
    }

    // MARK: - Date & Note

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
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

                TextField("Optional note (e.g., Cash-in to GCash)", text: $note)
                    .font(.system(size: 15))
                    .foregroundStyle(AppTheme.textPrimary)
                    .submitLabel(.done)
            }
        }
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    // MARK: - Delete Button & Save Footer

    private var deleteTransactionButton: some View {
        Button(role: .destructive) {
            Haptics.impactLight()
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
                saveTransfer()
            } label: {
                Text(isSaving ? "Saving…" : (editingTransaction == nil ? (isBillPaymentPreset ? "Confirm Payment" : "Save Transfer") : "Save Changes"))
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

    // MARK: - Helpers & Persistence

    private func assignDefaultAccountsIfNeeded() {
        guard hasValidAccountPair else { return }

        if fromAccountUUID == nil || !sourceAccounts.contains(where: { $0.uuid == fromAccountUUID }) {
            let preferredSource = BalanceCalculator.defaultAccount(from: sourceAccounts)
            if let preferredSource, preferredSource.uuid != toAccountUUID {
                fromAccountUUID = preferredSource.uuid
            } else {
                fromAccountUUID = sourceAccounts.first(where: { $0.uuid != toAccountUUID })?.uuid
                    ?? sourceAccounts.first?.uuid
            }
        }

        if toAccountUUID == nil || toAccountUUID == fromAccountUUID {
            toAccountUUID = destinationAccounts.first(where: { $0.uuid != fromAccountUUID })?.uuid
        }
    }

    private func selectFromAccount(_ account: Account) {
        guard !account.isCreditLine else { return }
        if account.uuid == toAccountUUID {
            toAccountUUID = destinationAccounts.first(where: { $0.uuid != account.uuid })?.uuid
        }
        fromAccountUUID = account.uuid
    }

    private func selectToAccount(_ account: Account) {
        if account.uuid == fromAccountUUID {
            fromAccountUUID = sourceAccounts.first(where: { $0.uuid != account.uuid })?.uuid
        }
        toAccountUUID = account.uuid
    }

    private func saveTransfer() {
        guard !isSaving, canSave, let from = fromAccount, let to = toAccount else { return }
        isSaving = true

        let amount = amountInput.decimalValue
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        var insertedTransfer: Transaction? = nil
        if let existing = editingTransaction {
            existing.kind = .transfer
            existing.amount = amount
            existing.categoryRawValue = "Transfer"
            existing.account = from
            existing.accountNameSnapshot = from.name
            existing.destinationAccountUUID = to.uuid
            existing.destinationAccountName = to.name
            existing.date = date
            existing.title = ""
            existing.note = trimmedNote
        } else {
            let transfer = Transaction(
                kind: .transfer,
                amount: amount,
                categoryRawValue: "Transfer",
                title: "",
                note: trimmedNote,
                date: date,
                accountNameSnapshot: from.name,
                destinationAccountUUID: to.uuid,
                destinationAccountName: to.name
            )
            modelContext.insert(transfer)
            transfer.account = from
            insertedTransfer = transfer
        }

        do {
            try modelContext.save()
            NotificationScheduler.shared.scheduleDebouncedRebuild()
            Haptics.impactLight()
            dismiss()
        } catch {
            if let insertedTransfer {
                modelContext.delete(insertedTransfer)
            }
            isSaving = false
            saveErrorMessage = error.localizedDescription
        }
    }

    private func deleteEditingTransfer() {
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
    TransferSheet()
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}
