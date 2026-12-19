import SwiftData
import SwiftUI

struct AddInstallmentSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Account.sortOrder) private var accounts: [Account]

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
    @State private var paidWithPayLater: Bool
    @State private var recordPurchaseOnPayLaterNow: Bool
    @State private var monthlyFeeText: String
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
            _paidWithPayLater = State(initialValue: installment.paidWithPayLater)
            _recordPurchaseOnPayLaterNow = State(initialValue: false)
            _monthlyFeeText = State(
                initialValue: installment.safeMonthlyFee > .zero
                    ? BackupExporter.plainDecimalString(installment.safeMonthlyFee)
                    : ""
            )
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
            _paidWithPayLater = State(initialValue: false)
            _recordPurchaseOnPayLaterNow = State(initialValue: true)
            _monthlyFeeText = State(initialValue: "")
        }
    }

    private var payLaterAccount: Account? {
        InstallmentPaymentHelper.payLaterAccount(for: editingInstallment, in: accounts)
    }

    private var parsedMonthlyFee: Decimal {
        guard paidWithPayLater else { return .zero }
        let trimmed = monthlyFeeText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let parsed = CurrencyFormatter.parse(trimmed) else {
            return .zero
        }
        return CurrencyFormatter.nonNegative(parsed)
    }

    private var trimmedItemName: String {
        itemName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        guard !trimmedItemName.isEmpty,
              amountInput.isPositive,
              (2...36).contains(totalPayments) else {
            return false
        }
        if paidWithPayLater && payLaterAccount == nil {
            return false
        }
        return true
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
            GlassBackground()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    headerBar

                    amountDisplayCard

                    AmountKeypadView(input: $amountInput)

                    payLaterCard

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
        .onChange(of: paidWithPayLater) { _, isPayLater in
            if isPayLater,
               editingInstallment == nil,
               let payLater = payLaterAccount,
               payLater.safeDueDay > 0 {
                dueDayOfMonth = payLater.safeDueDay
            }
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
                let feeSuffix = parsedMonthlyFee > .zero
                    ? " + \(CurrencyFormatter.format(parsedMonthlyFee)) fee"
                    : ""

                if previewFinalPayment != previewPerPayment {
                    Text("\(CurrencyFormatter.format(previewPerPayment))\(feeSuffix)/mo · Last \(CurrencyFormatter.format(previewFinalPayment))")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                        .multilineTextAlignment(.center)
                } else {
                    Text("\(CurrencyFormatter.format(previewPerPayment))\(feeSuffix) × \(totalPayments) payments")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)
    }

    // MARK: - TikTok PayLater Card

    private var payLaterCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle(isOn: $paidWithPayLater.animation(.easeInOut(duration: 0.2))) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color(hex: "#8B5CF6").opacity(0.14))
                            .frame(width: 34, height: 34)
                        Image(systemName: "creditcard.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color(hex: "#8B5CF6"))
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Paid with TikTok PayLater")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("Monthly payments transfer from a wallet to PayLater.")
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
            }
            .tint(AppTheme.accent)

            if paidWithPayLater {
                Divider()

                if let payLater = payLaterAccount {
                    HStack {
                        Text("Credit Line Account")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)
                        Spacer()
                        Text(payLater.name)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Color(hex: "#8B5CF6"))
                    }
                } else {
                    Text("No PayLater credit-line account found.")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.danger)
                }

                if editingInstallment == nil {
                    Divider()

                    Toggle(isOn: $recordPurchaseOnPayLaterNow) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Record the purchase on PayLater now")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("Turn off if this purchase is already counted in your PayLater balance.")
                                .font(.system(size: 11))
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }
                    .tint(AppTheme.accent)
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Text("Monthly Fee (optional)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)

                    HStack(spacing: 6) {
                        Text(CurrencyFormatter.symbol)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(AppTheme.textSecondary)

                        TextField("0.00", text: $monthlyFeeText)
                            .font(.system(size: 15, weight: .medium).monospacedDigit())
                            .foregroundStyle(AppTheme.textPrimary)
                            .keyboardType(.decimalPad)
                    }
                }
            }
        }
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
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
            .opaqueGlassCardSurface(cornerRadius: 18)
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
        .background(.ultraThinMaterial)
    }

    // MARK: - Persistence

    private func saveInstallment() {
        guard !isSaving, canSave else { return }
        isSaving = true

        let amount = amountInput.decimalValue
        let trimmedStore = storeName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedFee = parsedMonthlyFee
        let targetPayLater = paidWithPayLater ? payLaterAccount : nil

        var insertedInstallment: Installment? = nil
        var insertedPurchaseTx: Transaction? = nil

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
            existing.paidWithPayLater = paidWithPayLater
            existing.payLaterAccountUUID = paidWithPayLater ? (existing.payLaterAccountUUID ?? targetPayLater?.uuid) : nil
            existing.monthlyFee = resolvedFee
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
                note: trimmedNote,
                paidWithPayLater: paidWithPayLater,
                payLaterAccountUUID: targetPayLater?.uuid,
                monthlyFee: resolvedFee
            )
            modelContext.insert(installment)
            insertedInstallment = installment

            if paidWithPayLater, recordPurchaseOnPayLaterNow, let payLater = targetPayLater {
                let purchaseTx = Transaction(
                    kind: .expense,
                    amount: amount,
                    categoryRawValue: ExpenseCategory.shopping.rawValue,
                    title: "",
                    note: trimmedItemName,
                    date: Date(),
                    accountNameSnapshot: payLater.name
                )
                modelContext.insert(purchaseTx)
                purchaseTx.account = payLater
                insertedPurchaseTx = purchaseTx
            }
        }

        do {
            try modelContext.save()
            Haptics.impactLight()
            dismiss()
        } catch {
            if let insertedPurchaseTx {
                modelContext.delete(insertedPurchaseTx)
            }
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

    private var eligibleAccounts: [Account] {
        let active = accounts.filter { !$0.isArchived }
        if installment.paidWithPayLater {
            return active.filter { !$0.isCreditLine }
        }
        return active
    }

    private var selectedAccount: Account? {
        if let selectedAccountUUID,
           let match = eligibleAccounts.first(where: { $0.uuid == selectedAccountUUID }) {
            return match
        }
        return BalanceCalculator.defaultAccount(from: eligibleAccounts)
    }

    private var nextPaymentNumber: Int {
        min(installment.safePaidPayments + 1, installment.safeTotalPayments)
    }

    private var principalAmount: Decimal {
        installment.nextPaymentAmount
    }

    private var monthlyFee: Decimal {
        installment.paidWithPayLater ? installment.safeMonthlyFee : .zero
    }

    private var totalOutflow: Decimal {
        installment.nextPaymentTotalWithFee
    }

    private var canConfirm: Bool {
        guard !installment.isCompleted, principalAmount > .zero, selectedAccount != nil else {
            return false
        }
        if installment.paidWithPayLater {
            return InstallmentPaymentHelper.payLaterAccount(for: installment, in: accounts) != nil
        }
        return true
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
                    Text(installment.paidWithPayLater ? "Pay PayLater Plan" : "Mark as Paid")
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

                    Text(CurrencyFormatter.format(totalOutflow))
                        .font(.system(size: 34, weight: .bold).monospacedDigit())
                        .foregroundStyle(installment.paidWithPayLater ? AppTheme.accent : AppTheme.danger)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .padding(.top, 4)

                    if installment.paidWithPayLater {
                        if monthlyFee > .zero {
                            Text("Transfers \(CurrencyFormatter.format(principalAmount)) to PayLater + \(CurrencyFormatter.format(monthlyFee)) Bills fee.")
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.textSecondary)
                                .multilineTextAlignment(.center)
                        } else {
                            Text("Transfers \(CurrencyFormatter.format(principalAmount)) to TikTok PayLater and advances progress.")
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                    } else {
                        Text("Creates a Shopping expense and advances progress.")
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)

                VStack(alignment: .leading, spacing: 10) {
                    Text(installment.paidWithPayLater ? "Source Account" : "Pay From Account")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)

                    if eligibleAccounts.isEmpty {
                        Text("No eligible wallet accounts available.")
                            .font(.system(size: 13))
                            .foregroundStyle(AppTheme.danger)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(eligibleAccounts) { account in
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
        .presentationDetents([.height(470), .medium])
        .onAppear {
            if selectedAccountUUID == nil {
                if let preferred = installment.defaultAccountUUID,
                   eligibleAccounts.contains(where: { $0.uuid == preferred }) {
                    selectedAccountUUID = preferred
                } else {
                    selectedAccountUUID = BalanceCalculator.defaultAccount(from: eligibleAccounts)?.uuid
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

        var stagedTransactions: [Transaction] = []
        do {
            stagedTransactions = try InstallmentPaymentHelper.stagePayment(
                for: installment,
                sourceAccount: account,
                allAccounts: accounts,
                in: modelContext
            )
            try modelContext.save()
            Haptics.notifySuccess()
            dismiss()
        } catch {
            for tx in stagedTransactions {
                modelContext.delete(tx)
            }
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
