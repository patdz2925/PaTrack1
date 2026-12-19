import SwiftData
import SwiftUI

struct TransferSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Account.sortOrder) private var accounts: [Account]

    private let editingTransaction: Transaction?

    @State private var fromAccountUUID: UUID?
    @State private var toAccountUUID: UUID?
    @State private var amountInput: AmountInputState
    @State private var date: Date
    @State private var note: String

    init(editingTransaction: Transaction? = nil) {
        self.editingTransaction = editingTransaction

        if let transaction = editingTransaction {
            _fromAccountUUID = State(initialValue: transaction.account?.uuid)
            _toAccountUUID = State(initialValue: transaction.destinationAccountUUID)
            _amountInput = State(initialValue: AmountInputState(initialAmount: transaction.amount))
            _date = State(initialValue: transaction.date)
            _note = State(initialValue: transaction.note)
        } else {
            _fromAccountUUID = State(initialValue: nil)
            _toAccountUUID = State(initialValue: nil)
            _amountInput = State(initialValue: AmountInputState())
            _date = State(initialValue: Date())
            _note = State(initialValue: "")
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

    private var fromAccount: Account? {
        guard let fromAccountUUID else { return nil }
        return availableAccounts.first { $0.uuid == fromAccountUUID }
    }

    private var toAccount: Account? {
        guard let toAccountUUID else { return nil }
        return availableAccounts.first { $0.uuid == toAccountUUID }
    }

    private var canSave: Bool {
        guard amountInput.isPositive,
              let from = fromAccount,
              let to = toAccount else {
            return false
        }
        return from.uuid != to.uuid
    }

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    headerBar

                    accountsCard

                    amountDisplayCard

                    AmountKeypadView(input: $amountInput)

                    detailsCard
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

            Text(editingTransaction == nil ? "Transfer" : "Edit Transfer")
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
            if availableAccounts.count < 2 {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(AppTheme.danger)
                    Text("You need at least two active accounts to make a transfer.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            } else {
                accountSelectorRow(
                    label: "From",
                    selectedUUID: fromAccountUUID,
                    onSelect: selectFromAccount
                )

                HStack {
                    Rectangle()
                        .fill(AppTheme.subtleFill)
                        .frame(height: 1)

                    Button {
                        Haptics.selection()
                        let previousFrom = fromAccountUUID
                        fromAccountUUID = toAccountUUID
                        toAccountUUID = previousFrom
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(AppTheme.accent)
                            .frame(width: 32, height: 32)
                            .background(
                                Circle()
                                    .fill(AppTheme.accent.opacity(0.12))
                            )
                    }
                    .buttonStyle(ScalePressButtonStyle(pressedScale: 0.9))
                    .accessibilityLabel("Swap accounts")

                    Rectangle()
                        .fill(AppTheme.subtleFill)
                        .frame(height: 1)
                }

                accountSelectorRow(
                    label: "To",
                    selectedUUID: toAccountUUID,
                    onSelect: selectToAccount
                )
            }
        }
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    private func accountSelectorRow(
        label: String,
        selectedUUID: UUID?,
        onSelect: @escaping (Account) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(availableAccounts) { account in
                        let isSelected = selectedUUID == account.uuid
                        let accent = Color(hex: account.colorHex)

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
            Text("Transfer Amount")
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

    // MARK: - Save Footer

    private var saveFooter: some View {
        VStack(spacing: 0) {
            Button {
                saveTransfer()
            } label: {
                Text(editingTransaction == nil ? "Save Transfer" : "Save Changes")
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

    // MARK: - Helpers & Persistence

    private func assignDefaultAccountsIfNeeded() {
        guard availableAccounts.count >= 2 else { return }

        if fromAccountUUID == nil {
            fromAccountUUID = BalanceCalculator.defaultAccount(from: availableAccounts)?.uuid
                ?? availableAccounts.first?.uuid
        }

        if toAccountUUID == nil || toAccountUUID == fromAccountUUID {
            toAccountUUID = availableAccounts.first(where: { $0.uuid != fromAccountUUID })?.uuid
        }
    }

    private func selectFromAccount(_ account: Account) {
        if account.uuid == toAccountUUID {
            toAccountUUID = fromAccountUUID
        }
        fromAccountUUID = account.uuid
    }

    private func selectToAccount(_ account: Account) {
        if account.uuid == fromAccountUUID {
            fromAccountUUID = toAccountUUID
        }
        toAccountUUID = account.uuid
    }

    private func saveTransfer() {
        guard canSave, let from = fromAccount, let to = toAccount else { return }

        let amount = amountInput.decimalValue
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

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
        }

        do {
            try modelContext.save()
        } catch {
            assertionFailure("Failed to save transfer: \(error)")
        }

        Haptics.impactLight()
        dismiss()
    }
}

#Preview {
    TransferSheet()
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}
