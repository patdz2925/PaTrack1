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
    @State private var isCustomPayLaterTerm: Bool
    @State private var dueDayOfMonth: Int
    @State private var startMonth: Int
    @State private var startYear: Int
    @State private var selectedIcon: String
    @State private var note: String
    @State private var paidWithPayLater: Bool
    @State private var recordPurchaseOnPayLaterNow: Bool
    @State private var flatMonthlyRateText: String
    @State private var actualMonthlyOverrideText: String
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
            let clampedMonths = installment.paidWithPayLater
                ? min(max(installment.safeTotalPayments, 1), 12)
                : min(max(installment.safeTotalPayments, 2), 36)

            let isCustomTerm = installment.paidWithPayLater && clampedMonths != 1 && clampedMonths != 3

            let initialRateText: String
            let initialOverrideText: String
            if installment.paidWithPayLater && installment.hasComputedMonthlyTotal {
                let rate = installment.safeFlatMonthlyRate
                initialRateText = Self.plainRateInputString(rate)
                let formulaCheck = PayLaterInstallmentCalculator.calculate(
                    price: installment.totalAmount,
                    months: clampedMonths,
                    flatMonthlyRatePercent: rate
                )
                if formulaCheck.monthlyPayment != installment.safeMonthlyPaymentTotal {
                    initialOverrideText = BackupExporter.plainDecimalString(installment.safeMonthlyPaymentTotal)
                } else {
                    initialOverrideText = ""
                }
            } else {
                initialRateText = "6"
                initialOverrideText = ""
            }

            _itemName = State(initialValue: installment.itemName)
            _storeName = State(initialValue: installment.storeName)
            _amountInput = State(initialValue: AmountInputState(initialAmount: installment.totalAmount))
            _totalPayments = State(initialValue: clampedMonths)
            _isCustomPayLaterTerm = State(initialValue: isCustomTerm)
            _dueDayOfMonth = State(initialValue: installment.safeDueDayOfMonth)
            _startMonth = State(initialValue: comps.month ?? 1)
            _startYear = State(initialValue: comps.year ?? calendar.component(.year, from: Date()))
            _selectedIcon = State(initialValue: installment.iconName)
            _note = State(initialValue: installment.note)
            _paidWithPayLater = State(initialValue: installment.paidWithPayLater)
            _recordPurchaseOnPayLaterNow = State(initialValue: false)
            _flatMonthlyRateText = State(initialValue: initialRateText)
            _actualMonthlyOverrideText = State(initialValue: initialOverrideText)
        } else {
            let now = Date()
            let comps = calendar.dateComponents([.year, .month, .day], from: now)

            _itemName = State(initialValue: "")
            _storeName = State(initialValue: "")
            _amountInput = State(initialValue: AmountInputState())
            _totalPayments = State(initialValue: 4)
            _isCustomPayLaterTerm = State(initialValue: false)
            _dueDayOfMonth = State(initialValue: min(max(comps.day ?? 15, 1), 31))
            _startMonth = State(initialValue: comps.month ?? 1)
            _startYear = State(initialValue: comps.year ?? 2026)
            _selectedIcon = State(initialValue: "bag.fill")
            _note = State(initialValue: "")
            _paidWithPayLater = State(initialValue: false)
            _recordPurchaseOnPayLaterNow = State(initialValue: true)
            _flatMonthlyRateText = State(initialValue: "6")
            _actualMonthlyOverrideText = State(initialValue: "")
        }
    }

    private var payLaterAccount: Account? {
        InstallmentPaymentHelper.payLaterAccount(for: editingInstallment, in: accounts)
    }

    private var parsedFlatMonthlyRate: Decimal {
        let cleaned = flatMonthlyRateText
            .replacingOccurrences(of: "%", with: "")
            .replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty,
              let value = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")),
              !value.isNaN,
              value >= .zero else {
            return .zero
        }
        return PayLaterInstallmentCalculator.roundHalfUp(value, scale: 4)
    }

    private var parsedActualMonthlyOverride: Decimal? {
        guard paidWithPayLater else { return nil }
        let trimmed = actualMonthlyOverrideText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let parsed = CurrencyFormatter.parse(trimmed),
              parsed > .zero else {
            return nil
        }
        return parsed
    }

    private var payLaterCalculation: PayLaterInstallmentCalculation {
        PayLaterInstallmentCalculator.calculate(
            price: amountInput.decimalValue,
            months: max(1, totalPayments),
            flatMonthlyRatePercent: parsedFlatMonthlyRate,
            actualMonthlyOverride: parsedActualMonthlyOverride
        )
    }

    private var trimmedItemName: String {
        itemName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var validPaymentsRange: ClosedRange<Int> {
        paidWithPayLater ? 1...12 : 2...36
    }

    private var canSave: Bool {
        guard !trimmedItemName.isEmpty,
              amountInput.isPositive,
              validPaymentsRange.contains(totalPayments) else {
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
        return CurrencyFormatter.rounded(amountInput.decimalValue / Decimal(max(1, totalPayments)))
    }

    private var previewFinalPayment: Decimal {
        guard amountInput.isPositive else { return .zero }
        let priorTotal = CurrencyFormatter.rounded(previewPerPayment * Decimal(max(0, totalPayments - 1)))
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

                    if paidWithPayLater && amountInput.isPositive {
                        payLaterBreakdownCard
                    }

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
            if isPayLater {
                if editingInstallment == nil {
                    if totalPayments != 1 && totalPayments != 3 {
                        totalPayments = 3
                        isCustomPayLaterTerm = false
                    }
                    if let payLater = payLaterAccount, payLater.safeDueDay > 0 {
                        dueDayOfMonth = payLater.safeDueDay
                    }
                } else {
                    totalPayments = min(max(totalPayments, 1), 12)
                    isCustomPayLaterTerm = (totalPayments != 1 && totalPayments != 3)
                }
            } else {
                isCustomPayLaterTerm = false
                if totalPayments < 2 {
                    totalPayments = 3
                }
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
            Text(paidWithPayLater ? "Original Price" : "Total Price")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            Text(amountInput.formattedDisplay)
                .font(.system(size: 36, weight: .bold).monospacedDigit())
                .foregroundStyle(amountInput.isPositive ? AppTheme.textPrimary : AppTheme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())

            if amountInput.isPositive {
                if paidWithPayLater {
                    let calc = payLaterCalculation
                    let termLabel = calc.months == 1 ? "1 month" : "\(calc.months) months"
                    Text("\(CurrencyFormatter.format(calc.monthlyPayment))/mo × \(termLabel) · Interest \(CurrencyFormatter.format(calc.totalInterest))")
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Color(hex: "#8B5CF6"))
                        .multilineTextAlignment(.center)
                } else if previewFinalPayment != previewPerPayment {
                    Text("\(CurrencyFormatter.format(previewPerPayment))/mo · Last \(CurrencyFormatter.format(previewFinalPayment))")
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundStyle(AppTheme.accent)
                        .multilineTextAlignment(.center)
                } else {
                    Text("\(CurrencyFormatter.format(previewPerPayment)) × \(totalPayments) payments")
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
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
                        Text("Computes flat-rate monthly payments and splits principal & interest.")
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
                            Text("Logs the original price once on PayLater (without interest). Turn off if already counted.")
                                .font(.system(size: 11))
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }
                    .tint(AppTheme.accent)
                }

                Divider()

                // Term chips: 1 month, 3 months, Custom (2-12)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Term")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)

                    HStack(spacing: 8) {
                        termChip(title: "1 month", isSelected: !isCustomPayLaterTerm && totalPayments == 1) {
                            isCustomPayLaterTerm = false
                            totalPayments = 1
                        }
                        termChip(title: "3 months", isSelected: !isCustomPayLaterTerm && totalPayments == 3) {
                            isCustomPayLaterTerm = false
                            totalPayments = 3
                        }
                        termChip(title: isCustomPayLaterTerm ? "Custom (\(totalPayments)m)" : "Custom", isSelected: isCustomPayLaterTerm) {
                            isCustomPayLaterTerm = true
                            if totalPayments < 2 || totalPayments > 12 {
                                totalPayments = 6
                            }
                        }
                    }

                    if isCustomPayLaterTerm {
                        Stepper(value: $totalPayments, in: 2...12) {
                            HStack {
                                Text("Custom Term")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                                Text("\(totalPayments) months")
                                    .font(.system(size: 13, weight: .bold).monospacedDigit())
                                    .foregroundStyle(Color(hex: "#8B5CF6"))
                            }
                        }
                    }
                }

                Divider()

                // Flat monthly rate (%)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Flat monthly rate")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                        Spacer()
                        if parsedActualMonthlyOverride != nil {
                            Text("Overridden by actual amount")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Color(hex: "#8B5CF6"))
                        }
                    }

                    HStack(spacing: 6) {
                        TextField("6", text: $flatMonthlyRateText)
                            .font(.system(size: 15, weight: .medium).monospacedDigit())
                            .foregroundStyle(parsedActualMonthlyOverride != nil ? AppTheme.textTertiary : AppTheme.textPrimary)
                            .keyboardType(.decimalPad)
                            .disabled(parsedActualMonthlyOverride != nil)

                        Text("% / month")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }

                Divider()

                // Optional actual monthly amount from TikTok override
                VStack(alignment: .leading, spacing: 6) {
                    Text("Actual monthly amount from TikTok (optional)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)

                    HStack(spacing: 6) {
                        Text(CurrencyFormatter.symbol)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(AppTheme.textSecondary)

                        TextField("Leave blank to auto-calculate", text: $actualMonthlyOverrideText)
                            .font(.system(size: 15, weight: .medium).monospacedDigit())
                            .foregroundStyle(AppTheme.textPrimary)
                            .keyboardType(.decimalPad)

                        if !actualMonthlyOverrideText.isEmpty {
                            Button {
                                actualMonthlyOverrideText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 16))
                                    .foregroundStyle(AppTheme.textTertiary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Clear actual monthly override")
                        }
                    }
                }
            }
        }
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    private func termChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isSelected ? .white : AppTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(
                    Capsule()
                        .fill(isSelected ? AppTheme.darkSurface : AppTheme.subtleFill)
                )
        }
        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.95))
    }

    // MARK: - PayLater Live Breakdown Card

    private var payLaterBreakdownCard: some View {
        let calc = payLaterCalculation
        let monthsLabel = calc.months == 1 ? "1 month" : "\(calc.months) months"
        let rateLabel = calc.isOverridden ? "Effective flat monthly rate" : "Flat monthly rate"

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "function")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color(hex: "#8B5CF6"))
                Text("PayLater Breakdown")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                if calc.isOverridden {
                    Text("Custom monthly")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color(hex: "#8B5CF6"))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color(hex: "#8B5CF6").opacity(0.14)))
                }
            }

            Divider()

            breakdownRow(
                label: "Original price",
                value: CurrencyFormatter.format(calc.originalPrice)
            )
            breakdownRow(
                label: "Monthly installment (\(monthsLabel))",
                value: CurrencyFormatter.format(calc.monthlyPayment),
                valueColor: Color(hex: "#8B5CF6"),
                isEmphasized: true
            )
            breakdownRow(
                label: "Total amount paid",
                value: CurrencyFormatter.format(calc.totalPaid),
                isEmphasized: true
            )
            breakdownRow(
                label: "Total interest paid",
                value: CurrencyFormatter.format(calc.totalInterest),
                valueColor: calc.totalInterest > .zero ? AppTheme.danger : AppTheme.textPrimary
            )
            breakdownRow(
                label: "Monthly interest amount",
                value: CurrencyFormatter.format(calc.monthlyInterestDisplay)
            )
            breakdownRow(
                label: rateLabel,
                value: "\(PayLaterInstallmentCalculator.formatPercent(calc.flatMonthlyRatePercent))/mo"
            )
            breakdownRow(
                label: "Total markup",
                value: PayLaterInstallmentCalculator.formatPercent(calc.totalMarkupPercent)
            )
        }
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    private func breakdownRow(
        label: String,
        value: String,
        valueColor: Color = AppTheme.textPrimary,
        isEmphasized: Bool = false
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .font(.system(size: 13, weight: isEmphasized ? .semibold : .regular))
                .foregroundStyle(isEmphasized ? AppTheme.textPrimary : AppTheme.textSecondary)

            Spacer(minLength: 6)

            Text(value)
                .font(.system(size: 13, weight: isEmphasized ? .bold : .semibold).monospacedDigit())
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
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

                TextField("e.g., TikTok Shop, Tech Store", text: $storeName)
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
            if !paidWithPayLater {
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
            }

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

        let originalPrice = amountInput.decimalValue
        let trimmedStore = storeName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let targetPayLater = paidWithPayLater ? payLaterAccount : nil

        let resolvedFlatRate: Decimal
        let resolvedMonthlyTotal: Decimal
        if paidWithPayLater {
            let calc = payLaterCalculation
            resolvedFlatRate = calc.flatMonthlyRatePercent
            resolvedMonthlyTotal = calc.monthlyPayment
        } else {
            resolvedFlatRate = .zero
            resolvedMonthlyTotal = .zero
        }

        var insertedInstallment: Installment? = nil
        var insertedPurchaseTx: Transaction? = nil

        if let existing = editingInstallment {
            existing.itemName = trimmedItemName
            existing.storeName = trimmedStore
            existing.iconName = selectedIcon
            existing.totalAmount = originalPrice
            existing.totalPayments = totalPayments
            existing.paidPayments = min(existing.safePaidPayments, totalPayments)
            existing.dueDayOfMonth = dueDayOfMonth
            existing.startDate = resolvedStartDate
            existing.note = trimmedNote
            existing.paidWithPayLater = paidWithPayLater
            existing.payLaterAccountUUID = paidWithPayLater ? (existing.payLaterAccountUUID ?? targetPayLater?.uuid) : nil
            existing.flatMonthlyRate = resolvedFlatRate
            existing.monthlyPaymentTotal = resolvedMonthlyTotal
            if resolvedMonthlyTotal > .zero || !paidWithPayLater {
                existing.monthlyFee = .zero
            }
        } else {
            let installment = Installment(
                itemName: trimmedItemName,
                storeName: trimmedStore,
                iconName: selectedIcon,
                totalAmount: originalPrice,
                totalPayments: totalPayments,
                paidPayments: 0,
                dueDayOfMonth: dueDayOfMonth,
                startDate: resolvedStartDate,
                category: .shopping,
                note: trimmedNote,
                paidWithPayLater: paidWithPayLater,
                payLaterAccountUUID: targetPayLater?.uuid,
                monthlyFee: .zero,
                flatMonthlyRate: resolvedFlatRate,
                monthlyPaymentTotal: resolvedMonthlyTotal
            )
            modelContext.insert(installment)
            insertedInstallment = installment

            // Record original price ONLY (not including interest) on PayLater when enabled
            if paidWithPayLater, recordPurchaseOnPayLaterNow, let payLater = targetPayLater {
                let purchaseTx = Transaction(
                    kind: .expense,
                    amount: originalPrice,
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
            NotificationScheduler.shared.scheduleDebouncedRebuild()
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
            NotificationScheduler.shared.scheduleDebouncedRebuild()
            Haptics.impactLight()
            dismiss()
        } catch {
            isSaving = false
            saveErrorMessage = error.localizedDescription
        }
    }

    private static func plainRateInputString(_ rate: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 4
        return formatter.string(from: NSDecimalNumber(decimal: rate)) ?? "6"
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

    private var interestAmount: Decimal {
        installment.hasComputedMonthlyTotal ? installment.nextPaymentInterestAmount : .zero
    }

    private var legacyMonthlyFee: Decimal {
        (installment.paidWithPayLater && !installment.hasComputedMonthlyTotal)
            ? installment.safeMonthlyFee
            : .zero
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

                VStack(spacing: 8) {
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
                        .padding(.top, 2)

                    if installment.paidWithPayLater && installment.hasComputedMonthlyTotal {
                        VStack(spacing: 6) {
                            Divider()

                            HStack {
                                Text("Principal (Transfer to PayLater)")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(AppTheme.textSecondary)
                                Spacer()
                                Text(CurrencyFormatter.format(principalAmount))
                                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                                    .foregroundStyle(AppTheme.textPrimary)
                            }

                            HStack {
                                Text("Interest (Bills expense)")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(AppTheme.textSecondary)
                                Spacer()
                                Text(CurrencyFormatter.format(interestAmount))
                                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                                    .foregroundStyle(interestAmount > .zero ? AppTheme.danger : AppTheme.textPrimary)
                            }
                        }
                        .padding(.top, 4)
                    } else if installment.paidWithPayLater {
                        if legacyMonthlyFee > .zero {
                            Text("Transfers \(CurrencyFormatter.format(principalAmount)) to PayLater + \(CurrencyFormatter.format(legacyMonthlyFee)) Bills fee.")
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
        .presentationDetents([.height(500), .medium])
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
            NotificationScheduler.shared.scheduleDebouncedRebuild()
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
