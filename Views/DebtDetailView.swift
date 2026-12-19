import SwiftData
import SwiftUI

struct DebtDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]

    let debt: Debt

    @State private var isShowingAddRepayment: Bool = false
    @State private var isShowingEditDebt: Bool = false
    @State private var pendingDeleteRepayment: Repayment? = nil
    @State private var saveErrorMessage: String? = nil

    private var isOverdue: Bool {
        debt.isOverdue()
    }

    private var accentColor: Color {
        if debt.isPaidOff {
            return AppTheme.success
        }
        if isOverdue {
            return AppTheme.danger
        }
        return debt.direction == .iOwe ? AppTheme.danger : AppTheme.success
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: AppTheme.sectionSpacing) {
                topBar

                summaryCard

                if !debt.isPaidOff {
                    addRepaymentButton
                }

                repaymentsSection
            }
            .padding(.horizontal, AppTheme.screenHorizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, 36)
        }
        .background(GlassBackground())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $isShowingAddRepayment) {
            AddRepaymentSheet(debt: debt)
        }
        .sheet(isPresented: $isShowingEditDebt) {
            AddDebtSheet(editingDebt: debt) {
                dismiss()
            }
        }
        .confirmationDialog(
            "Delete repayment?",
            isPresented: Binding(
                get: { pendingDeleteRepayment != nil },
                set: { if !$0 { pendingDeleteRepayment = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete Repayment", role: .destructive) {
                if let repayment = pendingDeleteRepayment {
                    deleteRepayment(repayment)
                }
                pendingDeleteRepayment = nil
            }
            Button("Cancel", role: .cancel) {
                pendingDeleteRepayment = nil
            }
        } message: {
            if let repayment = pendingDeleteRepayment {
                Text("Remove this \(CurrencyFormatter.format(repayment.amount)) repayment and its linked transaction? Account balances will update automatically.")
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
            Text(saveErrorMessage ?? "An unexpected error occurred.")
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack {
            RoundIconButton(systemName: "arrow.left", accessibilityLabel: "Back") {
                dismiss()
            }

            Spacer()

            Text("Utang Details")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer()

            RoundIconButton(systemName: "pencil", accessibilityLabel: "Edit utang") {
                isShowingEditDebt = true
            }
        }
    }

    // MARK: - Summary Card

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(accentColor.opacity(0.14))
                        .frame(width: 46, height: 46)

                    Image(systemName: debt.direction.iconName)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(accentColor)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(debt.personName)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)

                    HStack(spacing: 6) {
                        Text(debt.direction.displayName)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(AppTheme.subtleFill))

                        if debt.isPaidOff {
                            Text("Settled")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(AppTheme.success)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(AppTheme.success.opacity(0.14)))
                        } else if isOverdue {
                            Text("Overdue")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(AppTheme.danger)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(AppTheme.danger.opacity(0.14)))
                        }
                    }
                }

                Spacer()
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Remaining Balance")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)

                Text(CurrencyFormatter.format(debt.remainingBalance))
                    .font(.system(size: 32, weight: .bold).monospacedDigit())
                    .foregroundStyle(debt.isPaidOff ? AppTheme.success : AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            progressBar(fraction: debt.progressFraction, tint: debt.isPaidOff ? AppTheme.success : (isOverdue ? AppTheme.danger : AppTheme.accent))

            HStack(spacing: 12) {
                metricColumn(label: "Total", value: CurrencyFormatter.format(debt.totalAmount))
                metricColumn(label: "Paid So Far", value: CurrencyFormatter.format(debt.totalPaid))
                metricColumn(
                    label: "Due Date",
                    value: debt.dueDate.map { $0.formatted(.dateTime.month(.abbreviated).day().year()) } ?? "None",
                    valueColor: isOverdue ? AppTheme.danger : AppTheme.textPrimary
                )
            }

            let trimmedNote = debt.note.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedNote.isEmpty {
                Divider()
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "note.text")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.top, 2)
                    Text(trimmedNote)
                        .font(.system(size: 13))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 20)
    }

    private func metricColumn(
        label: String,
        value: String,
        valueColor: Color = AppTheme.textPrimary
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            Text(value)
                .font(.system(size: 13, weight: .bold).monospacedDigit())
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func progressBar(fraction: Double, tint: Color) -> some View {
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

    // MARK: - Add Repayment Button

    private var addRepaymentButton: some View {
        Button {
            Haptics.impactLight()
            isShowingAddRepayment = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 17, weight: .semibold))
                Text("Add Repayment")
                    .font(.system(size: 16, weight: .bold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Capsule().fill(AppTheme.darkSurface))
        }
        .buttonStyle(ScalePressButtonStyle())
    }

    // MARK: - Repayments List

    private var repaymentsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Repayments")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)

                Spacer()

                Text("\(debt.repayments.count)")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            if debt.sortedRepayments.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                    Text("No repayments logged yet")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Tap Add Repayment above to record partial or full payments.")
                        .font(.system(size: 13))
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 22)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(debt.sortedRepayments) { repayment in
                        repaymentRow(repayment)
                    }
                }
            }
        }
    }

    private func repaymentRow(_ repayment: Repayment) -> some View {
        let accountName = resolvedAccountName(for: repayment)

        return HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(AppTheme.success.opacity(0.14))
                    .frame(width: 40, height: 40)

                Image(systemName: "checkmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(AppTheme.success)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(CurrencyFormatter.format(repayment.amount))
                    .font(.system(size: 16, weight: .bold).monospacedDigit())
                    .foregroundStyle(AppTheme.textPrimary)

                HStack(spacing: 6) {
                    Text(accountName)
                    Text("·")
                    Text(repayment.date, format: .dateTime.month(.abbreviated).day().year())
                }
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.textSecondary)

                let trimmedNote = repayment.note.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmedNote.isEmpty {
                    Text(trimmedNote)
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.textTertiary)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 8)

            Button(role: .destructive) {
                Haptics.impactLight()
                pendingDeleteRepayment = repayment
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppTheme.danger)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(AppTheme.danger.opacity(0.1)))
            }
            .buttonStyle(ScalePressButtonStyle(pressedScale: 0.9))
            .accessibilityLabel("Delete repayment")
        }
        .opaqueGlassCard(cornerRadius: 20, padding: 14)
    }

    // MARK: - Helpers & Deletion

    private func resolvedAccountName(for repayment: Repayment) -> String {
        if let accountUUID = repayment.accountUUID,
           let match = accounts.first(where: { $0.uuid == accountUUID }) {
            return match.name
        }
        return repayment.accountNameSnapshot.isEmpty ? "Account" : repayment.accountNameSnapshot
    }

    private func deleteRepayment(_ repayment: Repayment) {
        let linkedTxUUID = repayment.linkedTransactionUUID
        let repaymentUUID = repayment.uuid

        if let linkedTransaction = transactions.first(where: { transaction in
            if let linkedTxUUID, transaction.uuid == linkedTxUUID {
                return true
            }
            return transaction.linkedRepaymentUUID == repaymentUUID
        }) {
            modelContext.delete(linkedTransaction)
        }

        debt.isSettledManually = false
        modelContext.delete(repayment)

        do {
            try modelContext.save()
            NotificationScheduler.shared.scheduleDebouncedRebuild()
            Haptics.impactLight()
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }
}

// MARK: - Add Repayment Sheet

private struct AddRepaymentSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Account.sortOrder) private var accounts: [Account]

    let debt: Debt

    @State private var amountInput = AmountInputState()
    @State private var date: Date = Date()
    @State private var selectedAccountUUID: UUID? = nil
    @State private var note: String = ""
    @State private var isSaving: Bool = false
    @State private var saveErrorMessage: String? = nil

    private var activeAccounts: [Account] {
        accounts.filter { !$0.isArchived }
    }

    private var selectedAccount: Account? {
        if let selectedAccountUUID,
           let match = activeAccounts.first(where: { $0.uuid == selectedAccountUUID }) {
            return match
        }
        return BalanceCalculator.defaultAccount(from: activeAccounts)
    }

    private var remainingBalance: Decimal {
        debt.remainingBalance
    }

    private var exceedsRemaining: Bool {
        amountInput.decimalValue > remainingBalance
    }

    private var canSave: Bool {
        amountInput.isPositive && !exceedsRemaining && selectedAccount != nil
    }

    var body: some View {
        ZStack {
            GlassBackground()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    headerBar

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
            VStack(spacing: 0) {
                Button {
                    saveRepayment()
                } label: {
                    Text(isSaving ? "Saving…" : "Save Repayment")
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
        .onAppear {
            if selectedAccountUUID == nil {
                selectedAccountUUID = BalanceCalculator.defaultAccount(from: activeAccounts)?.uuid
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
            Text(saveErrorMessage ?? "An unexpected error occurred while saving the repayment.")
        }
    }

    private var headerBar: some View {
        HStack {
            RoundIconButton(systemName: "xmark", accessibilityLabel: "Close") {
                dismiss()
            }
            Spacer()
            Text("Add Repayment")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
    }

    private var amountDisplayCard: some View {
        VStack(spacing: 8) {
            Text("Remaining: \(CurrencyFormatter.format(remainingBalance))")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)

            Text(amountInput.formattedDisplay)
                .font(.system(size: 34, weight: .bold).monospacedDigit())
                .foregroundStyle(
                    exceedsRemaining
                        ? AppTheme.danger
                        : (amountInput.isPositive ? AppTheme.textPrimary : AppTheme.textTertiary)
                )
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())

            if exceedsRemaining {
                Text("Repayment cannot exceed remaining balance.")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.danger)
            } else {
                Button {
                    Haptics.selection()
                    amountInput = AmountInputState(initialAmount: remainingBalance)
                } label: {
                    Text("Fill full remaining (\(CurrencyFormatter.format(remainingBalance)))")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(AppTheme.accent.opacity(0.12)))
                }
                .buttonStyle(ScalePressButtonStyle())
            }
        }
        .frame(maxWidth: .infinity)
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(debt.direction == .iOwe ? "Pay From Account" : "Receive Into Account")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(activeAccounts) { account in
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

            Divider()

            DatePicker("Date", selection: $date, displayedComponents: [.date])
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)
                .tint(AppTheme.accent)

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Note")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                TextField("Optional note", text: $note)
                    .font(.system(size: 15))
                    .foregroundStyle(AppTheme.textPrimary)
                    .submitLabel(.done)
            }
        }
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    private func saveRepayment() {
        guard !isSaving, canSave, let account = selectedAccount else { return }
        isSaving = true

        let amount = amountInput.decimalValue
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        let repaymentUUID = UUID()
        let transactionUUID = UUID()
        let transactionKind: TransactionKind = debt.direction == .iOwe ? .expense : .income
        let categoryRaw: String = debt.direction == .iOwe
            ? ExpenseCategory.others.rawValue
            : IncomeCategory.others.rawValue
        let transactionTitle = debt.direction == .iOwe
            ? "Utang payment to \(debt.personName)"
            : "Utang payment from \(debt.personName)"

        let linkedTransaction = Transaction(
            uuid: transactionUUID,
            kind: transactionKind,
            amount: amount,
            categoryRawValue: categoryRaw,
            title: transactionTitle,
            note: trimmedNote,
            date: date,
            accountNameSnapshot: account.name,
            linkedDebtUUID: debt.uuid,
            linkedRepaymentUUID: repaymentUUID
        )

        let repayment = Repayment(
            uuid: repaymentUUID,
            amount: amount,
            date: date,
            note: trimmedNote,
            accountUUID: account.uuid,
            accountNameSnapshot: account.name,
            linkedTransactionUUID: transactionUUID
        )

        modelContext.insert(linkedTransaction)
        linkedTransaction.account = account

        modelContext.insert(repayment)
        repayment.debt = debt

        do {
            try modelContext.save()
            NotificationScheduler.shared.scheduleDebouncedRebuild()
            Haptics.notifySuccess()
            dismiss()
        } catch {
            modelContext.delete(repayment)
            modelContext.delete(linkedTransaction)
            isSaving = false
            saveErrorMessage = error.localizedDescription
        }
    }
}
