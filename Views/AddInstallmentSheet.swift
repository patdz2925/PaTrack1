import SwiftData
import SwiftUI

struct AddInstallmentSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    private let editingInstallment: Installment?

    @State private var itemName: String
    @State private var storeName: String
    @State private var amountInput: AmountInputState
    @State private var totalPayments: Int
    @State private var dueDayOfMonth: Int
    @State private var startMonth: Int
    @State private var startYear: Int
    @State private var selectedIcon: String
    @State private var note: String
    @State private var isShowingDeleteConfirm: Bool = false
    @State private var isSaving: Bool = false
    @State private var saveErrorMessage: String? = nil

    private let paymentPresets = [3, 4, 6, 12, 24]
    private let iconOptions = [
        "bag.fill",
        "headphones",
        "keyboard.fill",
        "laptopcomputer",
        "iphone",
        "tv.fill"
    ]

    init(editingInstallment: Installment? = nil) {
        self.editingInstallment = editingInstallment

        let calendar = Calendar.current
        if let installment = editingInstallment {
            let firstDue = installment.firstDueDate(calendar: calendar)
            let comps = calendar.dateComponents([.year, .month], from: firstDue)

            _itemName = State(initialValue: installment.itemName)
            _storeName = State(initialValue: installment.storeName)
            _amountInput = State(initialValue: AmountInputState(initialAmount: installment.totalAmount))
            _totalPayments = State(initialValue: min(max(installment.safeTotalPayments, 2), 36))
            _dueDayOfMonth = State(initialValue: installment.safeDueDayOfMonth)
            _startMonth = State(initialValue: comps.month ?? 1)
            _startYear = State(initialValue: comps.year ?? calendar.component(.year, from: Date()))
            _selectedIcon = State(initialValue: installment.iconName)
            _note = State(initialValue: installment.note)
        } else {
            let now = Date()
            let comps = calendar.dateComponents([.year, .month, .day], from: now)

            _itemName = State(initialValue: "")
            _storeName = State(initialValue: "")
            _amountInput = State(initialValue: AmountInputState())
            _totalPayments = State(initialValue: 4)
            _dueDayOfMonth = State(initialValue: min(max(comps.day ?? 15, 1), 31))
            _startMonth = State(initialValue: comps.month ?? 1)
            _startYear = State(initialValue: comps.year ?? 2026)
            _selectedIcon = State(initialValue: "bag.fill")
            _note = State(initialValue: "")
        }
    }

    private var trimmedItemName: String {
        itemName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !trimmedItemName.isEmpty && amountInput.isPositive && (2...36).contains(totalPayments)
    }

    private var yearRange: [Int] {
        let currentYear = Calendar.current.component(.year, from: Date())
        let lower = min(currentYear - 2, startYear)
        let upper = max(currentYear + 2, startYear)
        return Array(lower...upper)
    }

    private let monthNames = [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    ]

    private var previewPerPayment: Decimal {
        guard amountInput.isPositive else { return .zero }
        return CurrencyFormatter.rounded(amountInput.decimalValue / Decimal(totalPayments))
    }

    private var previewFinalPayment: Decimal {
        guard amountInput.isPositive else { return .zero }
        let priorTotal = CurrencyFormatter.rounded(previewPerPayment * Decimal(totalPayments - 1))
        let remainder = amountInput.decimalValue - priorTotal
        return remainder > .zero ? CurrencyFormatter.rounded(remainder) : .zero
    }

    private var resolvedStartDate: Date {
        var components = DateComponents()
        components.year = startYear
        components.month = startMonth
        components.day = 1
        return Calendar.current.date(from: components) ?? Date()
    }

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    headerBar

                    amountDisplayCard

                    AmountKeypadView(input: $amountInput)

                    itemDetailsCard

                    scheduleCard

                    if editingInstallment != nil {
                        deleteButton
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
        .confirmationDialog(
            "Delete installment?",
            isPresented: $isShowingDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete Installment", role: .destructive) {
                deleteInstallment()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Remove \"\(trimmedItemName.isEmpty ? "this installment" : trimmedItemName)\"? Past expense transactions you already logged will stay in your transaction list.")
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

    // MARK: - Header

    private var headerBar: some View {
        HStack {
            RoundIconButton(systemName: "xmark", accessibilityLabel: "Close") {
                dismiss()
            }

            Spacer()

            Text(editingInstallment == nil ? "Add Installment" : "Edit Installment")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer()

            Color.clear.frame(width: 44, height: 44)
        }
    }

    // MARK: - Amount Display

    private var amountDisplayCard: some View {
        VStack(spacing: 6) {
            Text("Total Price")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            Text(amountInput.formattedDisplay)
                .font(.system(size: 36, weight: .bold).monospacedDigit())
                .foregroundStyle(amountInput.isPositive ? AppTheme.textPrimary : AppTheme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())

            if amountInput.isPositive {
                if previewFinalPayment != previewPerPayment {
                    Text("\(CurrencyFormatter.format(previewPerPayment))/mo · Last payment \(CurrencyFormatter.format(previewFinalPayment))")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                        .multilineTextAlignment(.center)
                } else {
                    Text("\(CurrencyFormatter.format(previewPerPayment)) × \(totalPayments) payments")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)
    }

    // MARK: - Item Details

    private var itemDetailsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Item Name")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                TextField("e.g., Wireless Earbuds", text: $itemName)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary)
                    .submitLabel(.done)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Store")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                TextField("e.g., Online Market, Tech Store", text: $storeName)
                    .font(.system(size: 15))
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
                                        .fill(isSelected ? AppTheme.darkSurface : AppTheme.subtleFill)
                                )
                        }
                        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.92))
                    }
                }
            }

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

    // MARK: - Schedule Card

    private var scheduleCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Stepper(value: $totalPayments, in: 2...36) {
                    HStack {
                        Text("Payments")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Text("\(totalPayments) months")
                            .font(.system(size: 14, weight: .bold).monospacedDigit())
                            .foregroundStyle(AppTheme.accent)
                    }
                }

                HStack(spacing: 8) {
                    ForEach(paymentPresets, id: \.self) { count in
                        let isSelected = totalPayments == count
                        Button {
                            Haptics.selection()
                            totalPayments = count
                        } label: {
                            Text("\(count)x")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(isSelected ? .white : AppTheme.textSecondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? AppTheme.darkSurface : AppTheme.subtleFill)
                                )
                        }
                        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.94))
                    }
                }
            }

            Divider()

            Stepper(value: $dueDayOfMonth, in: 1...31) {
                HStack {
                    Text("Due Day Each Month")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Text("Day \(dueDayOfMonth)")
                        .font(.system(size: 14, weight: .bold).monospacedDigit())
                        .foregroundStyle(AppTheme.accent)
                }
            }

            Divider()

            HStack {
                Text("Start Month")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)

                Spacer()

                Picker("Month", selection: $startMonth) {
                    ForEach(1...12, id: \.self) { month in
                        Text(monthNames[month - 1]).tag(month)
                    }
                }
                .pickerStyle(.menu)
                .tint(AppTheme.accent)

                Picker("Year", selection: $startYear) {
                    ForEach(yearRange, id: \.self) { year in
                        Text(String(year)).tag(year)
                    }
                }
                .pickerStyle(.menu)
                .tint(AppTheme.accent)
            }
        }
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            Haptics.impactLight()
            isShowingDeleteConfirm = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "trash.fill")
                Text("Delete Installment")
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(AppTheme.danger)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .paTrackCardSurface(cornerRadius: 18)
        }
        .buttonStyle(ScalePressButtonStyle())
    }

    // MARK: - Save Footer

    private var saveFooter: some View {
        VStack(spacing: 0) {
            Button {
                saveInstallment()
            } label: {
                Text(isSaving ? "Saving…" : (editingInstallment == nil ? "Save Installment" : "Save Changes"))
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

    // MARK: - Persistence

    private func saveInstallment() {
        guard !isSaving, canSave else { return }
        isSaving = true

        let amount = amountInput.decimalValue
        let trimmedStore = storeName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        var insertedInstallment: Installment? = nil
        if let existing = editingInstallment {
            existing.itemName = trimmedItemName
            existing.storeName = trimmedStore
            existing.iconName = selectedIcon
            existing.totalAmount = amount
            existing.totalPayments = totalPayments
            existing.paidPayments = min(existing.safePaidPayments, totalPayments)
            existing.dueDayOfMonth = dueDayOfMonth
            existing.startDate = resolvedStartDate
            existing.note = trimmedNote
        } else {
            let installment = Installment(
                itemName: trimmedItemName,
                storeName: trimmedStore,
                iconName: selectedIcon,
                totalAmount: amount,
                totalPayments: totalPayments,
                paidPayments: 0,
                dueDayOfMonth: dueDayOfMonth,
                startDate: resolvedStartDate,
                category: .shopping,
                note: trimmedNote
            )
            modelContext.insert(installment)
            insertedInstallment = installment
        }

        do {
            try modelContext.save()
            Haptics.impactLight()
            dismiss()
        } catch {
            if let insertedInstallment {
                modelContext.delete(insertedInstallment)
            }
            isSaving = false
            saveErrorMessage = error.localizedDescription
        }
    }

    private func deleteInstallment() {
        guard !isSaving, let existing = editingInstallment else { return }
        isSaving = true
        modelContext.delete(existing)
        do {
            try modelContext.save()
            Haptics.impactLight()
            dismiss()
        } catch {
            isSaving = false
            saveErrorMessage = error.localizedDescription
        }
    }
}

// MARK: - Mark As Paid Confirmation Sheet

struct MarkInstallmentPaidSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Account.sortOrder) private var accounts: [Account]

    let installment: Installment

    @State private var selectedAccountUUID: UUID? = nil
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

    private var nextPaymentNumber: Int {
        min(installment.safePaidPayments + 1, installment.safeTotalPayments)
    }

    private var paymentAmount: Decimal {
        installment.nextPaymentAmount
    }

    private var canConfirm: Bool {
        !installment.isCompleted && paymentAmount > .zero && selectedAccount != nil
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
                    Text("Mark as Paid")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }

                VStack(spacing: 6) {
                    Text(installment.itemName)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)

                    Text("Payment \(nextPaymentNumber) of \(installment.safeTotalPayments)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)

                    Text(CurrencyFormatter.format(paymentAmount))
                        .font(.system(size: 34, weight: .bold).monospacedDigit())
                        .foregroundStyle(AppTheme.danger)
                        .padding(.top, 4)

                    Text("Creates a Shopping expense and advances progress.")
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Pay From Account")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)

                    if activeAccounts.isEmpty {
                        Text("No active accounts available.")
                            .font(.system(size: 13))
                            .foregroundStyle(AppTheme.danger)
                    } else {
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
                }
                .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)

                Spacer(minLength: 0)

                Button {
                    confirmPayment()
                } label: {
                    Text(isSaving ? "Saving…" : "Confirm Payment")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            Capsule()
                                .fill((canConfirm && !isSaving) ? AppTheme.darkSurface : AppTheme.textTertiary.opacity(0.45))
                        )
                }
                .buttonStyle(ScalePressButtonStyle())
                .disabled(!canConfirm || isSaving)
            }
            .padding(.horizontal, AppTheme.screenHorizontalPadding)
            .padding(.top, 14)
            .padding(.bottom, 16)
        }
        .presentationDetents([.height(440), .medium])
        .onAppear {
            if selectedAccountUUID == nil {
                if let preferred = installment.defaultAccountUUID,
                   activeAccounts.contains(where: { $0.uuid == preferred }) {
                    selectedAccountUUID = preferred
                } else {
                    selectedAccountUUID = BalanceCalculator.defaultAccount(from: activeAccounts)?.uuid
                }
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
            Text(saveErrorMessage ?? "An unexpected error occurred while marking the installment paid.")
        }
    }

    private func confirmPayment() {
        guard !isSaving, canConfirm, let account = selectedAccount else { return }
        isSaving = true

        let previousPaid = installment.paidPayments
        let previousLastPaid = installment.lastPaidDate
        let previousDefaultAccount = installment.defaultAccountUUID

        let paidStep = nextPaymentNumber
        let amount = paymentAmount
        let now = Date()
        let expenseNote = "\(installment.itemName) \(paidStep) of \(installment.safeTotalPayments)"

        let expense = Transaction(
            kind: .expense,
            amount: amount,
            categoryRawValue: ExpenseCategory.shopping.rawValue,
            title: "",
            note: expenseNote,
            date: now,
            accountNameSnapshot: account.name,
            linkedInstallmentUUID: installment.uuid
        )

        modelContext.insert(expense)
        expense.account = account

        installment.paidPayments = paidStep
        installment.lastPaidDate = now
        installment.defaultAccountUUID = account.uuid

        do {
            try modelContext.save()
            Haptics.notifySuccess()
            dismiss()
        } catch {
            modelContext.delete(expense)
            installment.paidPayments = previousPaid
            installment.lastPaidDate = previousLastPaid
            installment.defaultAccountUUID = previousDefaultAccount
            isSaving = false
            saveErrorMessage = error.localizedDescription
        }
    }
}

#Preview {
    AddInstallmentSheet()
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}
