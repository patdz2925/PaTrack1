import SwiftData
import SwiftUI

struct PayLaterDueSection: View {
    let summary: PayLaterDueSummary
    var isMasked: Bool = false
    var onPayAllDue: () -> Void

    private var hasOverduePlans: Bool {
        summary.duePlans.contains { $0.isOverdue() }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !summary.duePlans.isEmpty {
                Divider()

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Due this month")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(hasOverduePlans ? AppTheme.danger : AppTheme.textPrimary)

                        if let nextDue = summary.nextDueDate {
                            Text("Next due \(nextDue.formatted(.dateTime.month(.abbreviated).day()))")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(hasOverduePlans ? AppTheme.danger : AppTheme.textSecondary)
                        }
                    }

                    Spacer(minLength: 6)

                    Text(isMasked ? CurrencyFormatter.masked() : CurrencyFormatter.format(summary.totalDueThisMonth))
                        .font(.system(size: 15, weight: .bold).monospacedDigit())
                        .foregroundStyle(hasOverduePlans ? AppTheme.danger : AppTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                VStack(spacing: 8) {
                    ForEach(summary.duePlans) { plan in
                        duePlanRow(plan)
                    }
                }

                Button {
                    Haptics.impactLight()
                    onPayAllDue()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text(summary.duePlans.count == 1 ? "Pay due plan" : "Pay all due (\(summary.duePlans.count))")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        Capsule()
                            .fill(hasOverduePlans ? AppTheme.danger : AppTheme.darkSurface)
                    )
                }
                .buttonStyle(ScalePressButtonStyle(pressedScale: 0.96))
                .accessibilityLabel("Pay all due PayLater plans")
            } else if !summary.activePlans.isEmpty {
                Divider()

                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.iconForeground)

                    Text("Nothing due this month")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)

                    Spacer()

                    if let nextDue = summary.nextDueDate {
                        Text("Next \(nextDue.formatted(.dateTime.month(.abbreviated).day()))")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AppTheme.textTertiary)
                    }
                }
            }

            if summary.hasConsistencyMismatch {
                consistencyNotice
            }
        }
    }

    private func duePlanRow(_ plan: Installment) -> some View {
        let overdue = plan.isOverdue()
        let dueText: String = {
            guard let due = plan.nextDueDate() else { return "" }
            let dateStr = due.formatted(.dateTime.month(.abbreviated).day())
            return overdue ? "Overdue · \(dateStr)" : "Due \(dateStr)"
        }()

        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(plan.itemName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(overdue ? AppTheme.danger : AppTheme.textPrimary)
                        .lineLimit(1)

                    Text(plan.progressText)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(overdue ? AppTheme.danger : AppTheme.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(overdue ? AppTheme.danger.opacity(0.12) : AppTheme.subtleFill)
                        )
                }

                HStack(spacing: 6) {
                    Text(dueText)
                        .font(.system(size: 11, weight: overdue ? .bold : .regular))
                        .foregroundStyle(overdue ? AppTheme.danger : AppTheme.textSecondary)

                    if plan.hasComputedMonthlyTotal && plan.nextPaymentInterestAmount > .zero {
                        Text("incl. interest \(CurrencyFormatter.format(plan.nextPaymentInterestAmount))")
                            .font(.system(size: 10, weight: .medium).monospacedDigit())
                            .foregroundStyle(AppTheme.textTertiary)
                    } else if !plan.hasComputedMonthlyTotal && plan.safeMonthlyFee > .zero {
                        Text("incl. \(CurrencyFormatter.format(plan.safeMonthlyFee)) fee")
                            .font(.system(size: 10, weight: .medium).monospacedDigit())
                            .foregroundStyle(AppTheme.textTertiary)
                    }
                }
            }

            Spacer(minLength: 6)

            Text(isMasked ? CurrencyFormatter.masked() : CurrencyFormatter.format(plan.nextPaymentTotalWithFee))
                .font(.system(size: 13, weight: .bold).monospacedDigit())
                .foregroundStyle(overdue ? AppTheme.danger : AppTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(overdue ? AppTheme.danger.opacity(0.08) : Color.white.opacity(0.55))
        )
    }

    private var consistencyNotice: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.top, 1)

            Text(
                "Owed (\(CurrencyFormatter.format(summary.owedBalance))) differs from active PayLater plans (\(CurrencyFormatter.format(summary.activePlansRemaining))). This is informational and can happen from non-installment PayLater purchases or plans added without recording the purchase."
            )
            .font(.system(size: 11))
            .foregroundStyle(AppTheme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AppTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(AppTheme.hairline, lineWidth: 1)
                )
        )
    }
}

// MARK: - Pay All Due Sheet

struct PayAllPayLaterDueSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Account.sortOrder) private var accounts: [Account]

    let payLaterAccount: Account
    let duePlans: [Installment]

    @State private var selectedSourceUUID: UUID? = nil
    @State private var isSaving: Bool = false
    @State private var saveErrorMessage: String? = nil

    private var sourceAccounts: [Account] {
        accounts.filter { !$0.isArchived && !$0.isCreditLine }
    }

    private var selectedSourceAccount: Account? {
        if let selectedSourceUUID,
           let match = sourceAccounts.first(where: { $0.uuid == selectedSourceUUID }) {
            return match
        }
        return BalanceCalculator.defaultAccount(from: sourceAccounts)
    }

    private var totalPrincipal: Decimal {
        CurrencyFormatter.rounded(duePlans.reduce(Decimal.zero) { $0 + $1.nextPaymentAmount })
    }

    private var totalInterestAndFees: Decimal {
        CurrencyFormatter.rounded(duePlans.reduce(Decimal.zero) { $0 + $1.nextPaymentExtraAmount })
    }

    private var grandTotal: Decimal {
        CurrencyFormatter.rounded(duePlans.reduce(Decimal.zero) { $0 + $1.nextPaymentTotalWithFee })
    }

    private var extraSummaryLabel: String {
        let hasInterest = duePlans.contains { $0.hasComputedMonthlyTotal && $0.nextPaymentInterestAmount > .zero }
        let hasLegacyFee = duePlans.contains { !$0.hasComputedMonthlyTotal && $0.safeMonthlyFee > .zero }
        if hasInterest && hasLegacyFee {
            return "Bills interest & fees"
        }
        return hasInterest ? "Bills interest" : "Bills fees"
    }

    private var canConfirm: Bool {
        !duePlans.isEmpty && grandTotal > .zero && selectedSourceAccount != nil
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
                        Text("Pay All Due")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Color.clear.frame(width: 44, height: 44)
                    }

                    VStack(spacing: 6) {
                        Text("\(payLaterAccount.name) · \(duePlans.count) \(duePlans.count == 1 ? "plan" : "plans") due")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(AppTheme.textSecondary)

                        Text(CurrencyFormatter.format(grandTotal))
                            .font(.system(size: 34, weight: .bold).monospacedDigit())
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)

                        if totalInterestAndFees > .zero {
                            Text("Transfers \(CurrencyFormatter.format(totalPrincipal)) to PayLater + \(CurrencyFormatter.format(totalInterestAndFees)) \(extraSummaryLabel).")
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.textSecondary)
                                .multilineTextAlignment(.center)
                        } else {
                            Text("Transfers \(CurrencyFormatter.format(totalPrincipal)) to \(payLaterAccount.name) and advances all due plans.")
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Source Account")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(AppTheme.textSecondary)

                        if sourceAccounts.isEmpty {
                            Text("No non-credit wallet accounts available.")
                                .font(.system(size: 13))
                                .foregroundStyle(AppTheme.danger)
                        } else {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(sourceAccounts) { account in
                                        let isSelected = selectedSourceAccount?.uuid == account.uuid

                                        Button {
                                            Haptics.selection()
                                            selectedSourceUUID = account.uuid
                                        } label: {
                                            HStack(spacing: 6) {
                                                Image(systemName: account.iconName)
                                                    .font(.system(size: 13, weight: .semibold))
                                                    .foregroundStyle(isSelected ? .white : AppTheme.iconForeground)

                                                Text(account.name)
                                                    .font(.system(size: 13, weight: .semibold))
                                                    .foregroundStyle(isSelected ? .white : AppTheme.textPrimary)
                                            }
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 9)
                                            .background(
                                                Capsule()
                                                    .fill(isSelected ? AppTheme.accent : AppTheme.subtleFill)
                                            )
                                        }
                                        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.95))
                                    }
                                }
                            }
                        }
                    }
                    .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Included Plans")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(AppTheme.textSecondary)

                        ForEach(duePlans) { plan in
                            let overdue = plan.isOverdue()
                            let nextNum = min(plan.safePaidPayments + 1, plan.safeTotalPayments)

                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(plan.itemName)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(overdue ? AppTheme.danger : AppTheme.textPrimary)

                                    let extraSuffix: String = {
                                        if plan.hasComputedMonthlyTotal && plan.nextPaymentInterestAmount > .zero {
                                            return " · incl. interest \(CurrencyFormatter.format(plan.nextPaymentInterestAmount))"
                                        }
                                        if !plan.hasComputedMonthlyTotal && plan.safeMonthlyFee > .zero {
                                            return " · +\(CurrencyFormatter.format(plan.safeMonthlyFee)) fee"
                                        }
                                        return ""
                                    }()

                                    Text("Payment \(nextNum) of \(plan.safeTotalPayments)\(extraSuffix)")
                                        .font(.system(size: 12))
                                        .foregroundStyle(AppTheme.textSecondary)
                                }

                                Spacer(minLength: 6)

                                Text(CurrencyFormatter.format(plan.nextPaymentTotalWithFee))
                                    .font(.system(size: 14, weight: .bold).monospacedDigit())
                                    .foregroundStyle(overdue ? AppTheme.danger : AppTheme.textPrimary)
                            }
                            .padding(.vertical, 4)

                            if plan.uuid != duePlans.last?.uuid {
                                Divider()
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
                    payAllDue()
                } label: {
                    Text(isSaving ? "Saving…" : "Confirm Pay All Due")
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
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.top, 10)
                .padding(.bottom, 12)
            }
            .background(.ultraThinMaterial)
        }
        .onAppear {
            if selectedSourceUUID == nil {
                selectedSourceUUID = BalanceCalculator.defaultAccount(from: sourceAccounts)?.uuid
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
            Text(saveErrorMessage ?? "An unexpected error occurred while paying due plans.")
        }
    }

    private func payAllDue() {
        guard !isSaving, canConfirm, let source = selectedSourceAccount else { return }
        isSaving = true

        let snapshots = duePlans.map { plan in
            (plan, plan.paidPayments, plan.lastPaidDate, plan.defaultAccountUUID)
        }
        var createdTransactions: [Transaction] = []
        let now = Date()

        do {
            for plan in duePlans where !plan.isCompleted {
                let staged = try InstallmentPaymentHelper.stagePayment(
                    for: plan,
                    sourceAccount: source,
                    allAccounts: accounts,
                    in: modelContext,
                    date: now
                )
                createdTransactions.append(contentsOf: staged)
            }

            try modelContext.save()
            NotificationScheduler.shared.scheduleDebouncedRebuild()
            Haptics.notifySuccess()
            dismiss()
        } catch {
            for tx in createdTransactions {
                modelContext.delete(tx)
            }
            for (plan, prevPaid, prevLastPaid, prevDefaultAccount) in snapshots {
                plan.paidPayments = prevPaid
                plan.lastPaidDate = prevLastPaid
                plan.defaultAccountUUID = prevDefaultAccount
            }
            isSaving = false
            saveErrorMessage = error.localizedDescription
        }
    }
}
