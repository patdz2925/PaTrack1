import SwiftData
import SwiftUI

enum ProgressSegment: String, CaseIterable, Identifiable {
    case utang = "Utang"
    case installments = "Installments"

    var id: String { rawValue }
}

struct UtangInstallmentsView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Debt.createdAt, order: .reverse) private var debts: [Debt]
    @Query(sort: \Installment.createdAt, order: .reverse) private var installments: [Installment]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Account.sortOrder) private var accounts: [Account]

    @Binding var selectedSegment: ProgressSegment
    var shouldScrollToObligations: Bool = false
    var onSelectDebt: (Debt) -> Void

    @State private var debtFilter: DebtFilter = .all
    @State private var hasAppliedInitialScroll: Bool = false

    @State private var isShowingAddDebt: Bool = false
    @State private var editingDebt: Debt? = nil
    @State private var pendingDeleteDebt: Debt? = nil

    @State private var isShowingAddInstallment: Bool = false
    @State private var editingInstallment: Installment? = nil
    @State private var payingInstallment: Installment? = nil
    @State private var pendingDeleteInstallment: Installment? = nil
    @State private var pendingUndoInstallment: Installment? = nil
    @State private var chartAddKind: ChartAddKindWrapper? = nil
    @State private var isShowingTotalIOweSheet: Bool = false
    @State private var saveErrorMessage: String? = nil

    private struct ChartAddKindWrapper: Identifiable {
        let kind: TransactionKind
        var id: String { kind.rawValue }
    }

    private enum DebtFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case iOwe = "I owe"
        case owedToMe = "Owed to me"

        var id: String { rawValue }

        func matches(_ debt: Debt) -> Bool {
            switch self {
            case .all: return true
            case .iOwe: return debt.direction == .iOwe
            case .owedToMe: return debt.direction == .owedToMe
            }
        }
    }

    // MARK: - Summary Calculations (Decimal)

    private var totalIOweRemaining: Decimal {
        let sum = debts.reduce(Decimal.zero) { partial, debt in
            guard debt.direction == .iOwe, !debt.isPaidOff else { return partial }
            return partial + debt.remainingBalance
        }
        return CurrencyFormatter.rounded(sum)
    }

    private var payLaterOwed: Decimal {
        BalanceCalculator.totalCreditLineOwed(accounts: accounts, transactions: transactions)
    }

    /// Combined total owed: remaining Utang I owe + PayLater credit-line balance owed
    /// (PayLater installment plans are already part of PayLater owed and are not double-counted).
    private var combinedTotalIOwe: Decimal {
        CurrencyFormatter.rounded(totalIOweRemaining + payLaterOwed)
    }

    private var totalOwedToMeRemaining: Decimal {
        let sum = debts.reduce(Decimal.zero) { partial, debt in
            guard debt.direction == .owedToMe, !debt.isPaidOff else { return partial }
            return partial + debt.remainingBalance
        }
        return CurrencyFormatter.rounded(sum)
    }

    private var filteredDebts: [Debt] {
        debts
            .filter { debtFilter.matches($0) }
            .sorted { lhs, rhs in
                let lhsRank = debtSortRank(lhs)
                let rhsRank = debtSortRank(rhs)
                if lhsRank != rhsRank {
                    return lhsRank < rhsRank
                }
                if let lhsDue = lhs.dueDate, let rhsDue = rhs.dueDate, lhsDue != rhsDue {
                    return lhsDue < rhsDue
                }
                return lhs.createdAt > rhs.createdAt
            }
    }

    private var sortedInstallments: [Installment] {
        installments.sorted { lhs, rhs in
            let lhsRank = installmentSortRank(lhs)
            let rhsRank = installmentSortRank(rhs)
            if lhsRank != rhsRank {
                return lhsRank < rhsRank
            }
            if let lhsNext = lhs.nextDueDate(), let rhsNext = rhs.nextDueDate(), lhsNext != rhsNext {
                return lhsNext < rhsNext
            }
            return lhs.createdAt > rhs.createdAt
        }
    }

    var body: some View {
        ScrollViewReader { scrollProxy in
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: AppTheme.sectionSpacing) {
                    topBar

                    MonthlyAnalyticsSection(
                        transactions: transactions,
                        accounts: accounts,
                        installments: installments,
                        debts: debts
                    ) { kind in
                        chartAddKind = ChartAddKindWrapper(kind: kind)
                    }

                    mainSegmentedControl
                        .id("utangInstallmentsAnchor")

                    if selectedSegment == .utang {
                        utangSection
                    } else {
                        installmentsSection
                    }
                }
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.top, 12)
                .padding(.bottom, AppTheme.floatingTabBarClearance)
            }
            .onAppear {
                guard shouldScrollToObligations, !hasAppliedInitialScroll else { return }
                hasAppliedInitialScroll = true
                DispatchQueue.main.async {
                    scrollProxy.scrollTo("utangInstallmentsAnchor", anchor: .top)
                }
            }
        }
        .background(GlassBackground())
        .sheet(isPresented: $isShowingAddDebt) {
            AddDebtSheet()
        }
        .sheet(item: $editingDebt) { debt in
            AddDebtSheet(editingDebt: debt)
        }
        .sheet(isPresented: $isShowingAddInstallment) {
            AddInstallmentSheet()
        }
        .sheet(item: $editingInstallment) { installment in
            AddInstallmentSheet(editingInstallment: installment)
        }
        .sheet(item: $payingInstallment) { installment in
            MarkInstallmentPaidSheet(installment: installment)
        }
        .sheet(item: $chartAddKind) { wrapper in
            AddTransactionSheet(initialKind: wrapper.kind)
        }
        .sheet(isPresented: $isShowingTotalIOweSheet) {
            TotalIOweBreakdownSheet(
                utangOwed: totalIOweRemaining,
                payLaterOwed: payLaterOwed,
                debts: debts,
                installments: installments
            )
        }
        .confirmationDialog(
            "Delete utang?",
            isPresented: Binding(
                get: { pendingDeleteDebt != nil },
                set: { if !$0 { pendingDeleteDebt = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete Utang", role: .destructive) {
                if let debt = pendingDeleteDebt {
                    deleteDebt(debt)
                }
                pendingDeleteDebt = nil
            }
            Button("Cancel", role: .cancel) {
                pendingDeleteDebt = nil
            }
        } message: {
            if let debt = pendingDeleteDebt {
                Text("Remove \(debt.personName)'s utang record? Existing transactions stay in your history.")
            }
        }
        .confirmationDialog(
            "Delete installment?",
            isPresented: Binding(
                get: { pendingDeleteInstallment != nil },
                set: { if !$0 { pendingDeleteInstallment = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete Installment", role: .destructive) {
                if let installment = pendingDeleteInstallment {
                    deleteInstallment(installment)
                }
                pendingDeleteInstallment = nil
            }
            Button("Cancel", role: .cancel) {
                pendingDeleteInstallment = nil
            }
        } message: {
            if let installment = pendingDeleteInstallment {
                Text("Remove \"\(installment.itemName)\"? Past expense transactions it created will stay in your transaction list.")
            }
        }
        .confirmationDialog(
            "Undo last payment?",
            isPresented: Binding(
                get: { pendingUndoInstallment != nil },
                set: { if !$0 { pendingUndoInstallment = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Undo Last Payment", role: .destructive) {
                if let installment = pendingUndoInstallment {
                    undoLastPayment(for: installment)
                }
                pendingUndoInstallment = nil
            }
            Button("Cancel", role: .cancel) {
                pendingUndoInstallment = nil
            }
        } message: {
            if let installment = pendingUndoInstallment {
                Text("Move \"\(installment.itemName)\" back from \(installment.safePaidPayments) of \(installment.safeTotalPayments) and remove its linked payment transaction(s)?")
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

    // MARK: - Top Bar & Summary

    private var topBar: some View {
        HStack {
            Text("Progress")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)
                .lineLimit(1)

            Spacer(minLength: 10)

            RoundIconButton(
                systemName: "plus",
                accessibilityLabel: selectedSegment == .utang ? "Add utang" : "Add installment"
            ) {
                if selectedSegment == .utang {
                    isShowingAddDebt = true
                } else {
                    isShowingAddInstallment = true
                }
            }
        }
        .padding(.top, 4)
    }

    private var utangSummaryPair: some View {
        HStack(alignment: .top, spacing: 10) {
            Button {
                Haptics.impactLight()
                isShowingTotalIOweSheet = true
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 4) {
                        Text("Total I owe")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)

                        Spacer(minLength: 2)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(AppTheme.textTertiary)
                    }

                    Text(CurrencyFormatter.format(combinedTotalIOwe))
                        .font(.system(size: 15, weight: .bold).monospacedDigit())
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    Text("Utang \(CurrencyFormatter.format(totalIOweRemaining)) · PayLater \(CurrencyFormatter.format(payLaterOwed))")
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, minHeight: 74, alignment: .topLeading)
                .glassCard(cornerRadius: 20, padding: 14)
            }
            .buttonStyle(ScalePressButtonStyle(pressedScale: 0.97))
            .accessibilityLabel("Total I owe breakdown")

            VStack(alignment: .leading, spacing: 5) {
                Text("Owed to me")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)

                Text(CurrencyFormatter.format(totalOwedToMeRemaining))
                    .font(.system(size: 15, weight: .bold).monospacedDigit())
                    .foregroundStyle(AppTheme.incomeAmount)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 74, alignment: .topLeading)
            .glassCard(cornerRadius: 20, padding: 14)
        }
    }

    // MARK: - Main Segmented Control

    private var mainSegmentedControl: some View {
        HStack(spacing: 6) {
            ForEach(ProgressSegment.allCases) { segment in
                let isSelected = selectedSegment == segment
                Button {
                    guard selectedSegment != segment else { return }
                    Haptics.selection()
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedSegment = segment
                    }
                } label: {
                    Text(segment.rawValue)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(isSelected ? .white : AppTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(isSelected ? AppTheme.accent : Color.clear)
                                .shadow(
                                    color: isSelected ? AppTheme.accent.opacity(0.22) : Color.clear,
                                    radius: 6,
                                    x: 0,
                                    y: 2
                                )
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .glassCardSurface(cornerRadius: 20)
    }

    // MARK: - Utang Section

    private var utangSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            utangSummaryPair

            HStack(spacing: 8) {
                ForEach(DebtFilter.allCases) { filter in
                    let isSelected = debtFilter == filter
                    Button {
                        Haptics.selection()
                        debtFilter = filter
                    } label: {
                        Text(filter.rawValue)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(isSelected ? .white : AppTheme.textSecondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .glassPill(isSelected: isSelected)
                    }
                    .buttonStyle(ScalePressButtonStyle(pressedScale: 0.95))
                }
                Spacer(minLength: 0)
            }

            if filteredDebts.isEmpty {
                emptyStateCard(
                    iconName: "person.2.fill",
                    title: debtFilter == .all ? "No utang tracked yet" : "No matching utang",
                    subtitle: debtFilter == .all
                        ? "Keep track of money you owe or money owed to you with partial repayments."
                        : "Switch back to All or add a new utang entry.",
                    buttonTitle: debtFilter == .all ? "Add Utang" : "Show All"
                ) {
                    if debtFilter == .all {
                        isShowingAddDebt = true
                    } else {
                        debtFilter = .all
                    }
                }
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(filteredDebts) { debt in
                        utangCard(debt)
                    }
                }
            }
        }
    }

    private func utangCard(_ debt: Debt) -> some View {
        let overdue = debt.isOverdue()
        let barColor: Color = overdue ? AppTheme.danger : AppTheme.accent

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(overdue ? AppTheme.danger.opacity(0.12) : AppTheme.iconChipBackground)
                        .frame(width: 44, height: 44)

                    Image(systemName: debt.direction.iconName)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(overdue ? AppTheme.danger : AppTheme.iconForeground)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(debt.personName)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)

                        if debt.isPaidOff {
                            HStack(spacing: 3) {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 9, weight: .bold))
                                Text("Settled")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .foregroundStyle(AppTheme.ink)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(AppTheme.hairline))
                        } else if overdue {
                            Text("Overdue")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(AppTheme.danger)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .overlay(Capsule().strokeBorder(AppTheme.danger, lineWidth: 1))
                        }
                    }

                    Text(debt.direction.displayName)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer(minLength: 6)

                Menu {
                    Button {
                        onSelectDebt(debt)
                    } label: {
                        Label("View & Repay", systemImage: "list.bullet.rectangle")
                    }

                    Button {
                        editingDebt = debt
                    } label: {
                        Label("Edit", systemImage: "pencil")
                    }

                    Divider()

                    Button(role: .destructive) {
                        pendingDeleteDebt = debt
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(AppTheme.subtleFill))
                }
            }

            HStack(spacing: 8) {
                amountLabelColumn(title: "Total", value: CurrencyFormatter.format(debt.totalAmount))
                amountLabelColumn(title: "Paid", value: CurrencyFormatter.format(debt.totalPaid))
                amountLabelColumn(
                    title: "Remaining",
                    value: CurrencyFormatter.format(debt.remainingBalance),
                    color: overdue ? AppTheme.danger : AppTheme.textPrimary
                )
            }

            progressBar(fraction: debt.progressFraction, tint: barColor)

            HStack {
                if let dueDate = debt.dueDate {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.system(size: 11, weight: .semibold))
                        Text(overdue ? "Due \(dueDate.formatted(.dateTime.month(.abbreviated).day())) (Overdue)" : "Due \(dueDate.formatted(.dateTime.month(.abbreviated).day().year()))")
                            .font(.system(size: 12, weight: overdue ? .semibold : .regular))
                    }
                    .foregroundStyle(overdue ? AppTheme.danger : AppTheme.textSecondary)
                } else {
                    Text("No due date")
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.textTertiary)
                }

                Spacer()

                HStack(spacing: 3) {
                    Text(debt.repayments.count == 1 ? "1 repayment" : "\(debt.repayments.count) repayments")
                        .font(.system(size: 12, weight: .semibold))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(AppTheme.accent)
            }
        }
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
        .contentShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
        .onTapGesture {
            Haptics.impactLight()
            onSelectDebt(debt)
        }
    }

    // MARK: - Installments Section

    private var installmentsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if sortedInstallments.isEmpty {
                emptyStateCard(
                    iconName: "calendar.badge.clock",
                    title: "No installments yet",
                    subtitle: "Track monthly installment plans, due dates, and payment progress here.",
                    buttonTitle: "Add Installment"
                ) {
                    isShowingAddInstallment = true
                }
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(sortedInstallments) { installment in
                        installmentCard(installment)
                    }
                }
            }
        }
    }

    private func installmentCard(_ installment: Installment) -> some View {
        let overdue = installment.isOverdue()
        let completed = installment.isCompleted
        let barTint: Color = overdue ? AppTheme.danger : AppTheme.accent
        let displayPayment = installment.displayMonthlyPayment
        let displayInterest = installment.displayMonthlyInterest
        let showLegacyFee = !installment.hasComputedMonthlyTotal && installment.paidWithPayLater && installment.safeMonthlyFee > .zero

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(overdue ? AppTheme.danger.opacity(0.12) : AppTheme.iconChipBackground)
                        .frame(width: 44, height: 44)

                    Image(systemName: installment.iconName)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(overdue ? AppTheme.danger : AppTheme.iconForeground)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(installment.itemName)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)

                        if installment.paidWithPayLater {
                            Text("PayLater")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(AppTheme.textSecondary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(AppTheme.subtleFill))
                        }
                    }

                    Text(
                        showLegacyFee
                            ? "\(installment.storeName.isEmpty ? "PayLater Plan" : installment.storeName) · +\(CurrencyFormatter.format(installment.safeMonthlyFee)) fee/mo"
                            : (installment.storeName.isEmpty ? (installment.paidWithPayLater ? "PayLater Plan" : "Installment Plan") : installment.storeName)
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
                }

                Spacer(minLength: 6)

                VStack(alignment: .trailing, spacing: 2) {
                    Text("-\(CurrencyFormatter.format(displayPayment))")
                        .font(.system(size: 15, weight: .bold).monospacedDigit())
                        .foregroundStyle(completed ? AppTheme.textSecondary : (overdue ? AppTheme.danger : AppTheme.textPrimary))

                    if installment.hasComputedMonthlyTotal && displayInterest > .zero {
                        Text("incl. interest \(CurrencyFormatter.format(displayInterest))")
                            .font(.system(size: 10, weight: .medium).monospacedDigit())
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    }

                    if completed {
                        HStack(spacing: 3) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .bold))
                            Text("Paid")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundStyle(AppTheme.ink)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(AppTheme.hairline))
                    } else if let nextDue = installment.nextDueDate() {
                        Text(overdue ? "Overdue · \(nextDue.formatted(.dateTime.month(.abbreviated).day()))" : "Due \(nextDue.formatted(.dateTime.month(.abbreviated).day()))")
                            .font(.system(size: 12, weight: overdue ? .bold : .regular))
                            .foregroundStyle(overdue ? AppTheme.danger : AppTheme.textSecondary)
                    }
                }

                Menu {
                    Button {
                        editingInstallment = installment
                    } label: {
                        Label("Edit", systemImage: "pencil")
                    }

                    if installment.safePaidPayments > 0 {
                        Button {
                            pendingUndoInstallment = installment
                        } label: {
                            Label("Undo last payment", systemImage: "arrow.uturn.backward")
                        }
                    }

                    Divider()

                    Button(role: .destructive) {
                        pendingDeleteInstallment = installment
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(AppTheme.subtleFill))
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                progressBar(fraction: installment.progressFraction, tint: barTint)

                HStack {
                    Text("Total \(CurrencyFormatter.format(installment.totalAmount))")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    Text(completed ? "Paid in full" : "Remaining \(CurrencyFormatter.format(installment.remainingAmount))")
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            Divider()

            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: "clock.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(overdue ? AppTheme.danger : AppTheme.textSecondary)

                    Text(installment.installmentStatusLabel)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(overdue ? AppTheme.danger : AppTheme.textSecondary)
                }

                if overdue {
                    Text("Overdue")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(AppTheme.danger)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .overlay(Capsule().strokeBorder(AppTheme.danger, lineWidth: 1))
                }

                Spacer(minLength: 6)

                if completed {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                        Text("Paid")
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppTheme.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(AppTheme.hairline))
                } else {
                    Button {
                        Haptics.impactLight()
                        payingInstallment = installment
                    } label: {
                        Text("Mark as paid")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(overdue ? AppTheme.danger : AppTheme.accent)
                            .padding(.horizontal, overdue ? 10 : 4)
                            .padding(.vertical, overdue ? 5 : 2)
                            .overlay(
                                Capsule()
                                    .strokeBorder(overdue ? AppTheme.danger : Color.clear, lineWidth: 1)
                            )
                    }
                    .buttonStyle(ScalePressButtonStyle(pressedScale: 0.94))
                }
            }
        }
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    // MARK: - Shared Helpers

    private func amountLabelColumn(
        title: String,
        value: String,
        color: Color = AppTheme.textPrimary
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
            Text(value)
                .font(.system(size: 13, weight: .bold).monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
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
        .frame(height: 7)
    }

    private func emptyStateCard(
        iconName: String,
        title: String,
        subtitle: String,
        buttonTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(AppTheme.iconChipBackground)
                    .frame(width: 54, height: 54)
                Image(systemName: iconName)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(AppTheme.iconForeground)
            }

            VStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            Button {
                Haptics.impactLight()
                action()
            } label: {
                Text(buttonTitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(AppTheme.darkSurface))
            }
            .buttonStyle(ScalePressButtonStyle())
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 24)
    }

    private func debtSortRank(_ debt: Debt) -> Int {
        if debt.isPaidOff { return 2 }
        if debt.isOverdue() { return 0 }
        return 1
    }

    private func installmentSortRank(_ installment: Installment) -> Int {
        if installment.isCompleted { return 2 }
        if installment.isOverdue() { return 0 }
        return 1
    }

    // MARK: - Mutations

    private func deleteDebt(_ debt: Debt) {
        modelContext.delete(debt)
        do {
            try modelContext.save()
            NotificationScheduler.shared.scheduleDebouncedRebuild()
            Haptics.impactLight()
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }

    private func deleteInstallment(_ installment: Installment) {
        // Past linked expense transactions intentionally remain in transaction history.
        modelContext.delete(installment)
        do {
            try modelContext.save()
            NotificationScheduler.shared.scheduleDebouncedRebuild()
            Haptics.impactLight()
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }

    private func undoLastPayment(for installment: Installment) {
        do {
            try InstallmentPaymentHelper.undoLastPayment(
                for: installment,
                transactions: transactions,
                in: modelContext
            )
            Haptics.impactLight()
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }
}

// MARK: - Total I Owe Breakdown Sheet

private struct TotalIOweBreakdownSheet: View {
    @Environment(\.dismiss) private var dismiss

    let utangOwed: Decimal
    let payLaterOwed: Decimal
    let debts: [Debt]
    let installments: [Installment]

    private struct UpcomingDueItem: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let amount: Decimal
        let dueDate: Date
        let isOverdue: Bool
        let iconName: String
    }

    private var combinedTotal: Decimal {
        CurrencyFormatter.rounded(utangOwed + payLaterOwed)
    }

    private var upcomingPayments: [UpcomingDueItem] {
        var items: [UpcomingDueItem] = []

        for plan in installments where plan.paidWithPayLater && !plan.isCompleted {
            guard let nextDue = plan.nextDueDate() else { continue }
            let overdue = plan.isOverdue()
            let extraNote: String
            if plan.hasComputedMonthlyTotal && plan.nextPaymentInterestAmount > .zero {
                extraNote = " · incl. interest \(CurrencyFormatter.format(plan.nextPaymentInterestAmount))"
            } else if !plan.hasComputedMonthlyTotal && plan.safeMonthlyFee > .zero {
                extraNote = " · +\(CurrencyFormatter.format(plan.safeMonthlyFee)) fee"
            } else {
                extraNote = ""
            }
            items.append(
                UpcomingDueItem(
                    id: "plan-\(plan.uuid.uuidString)",
                    title: plan.itemName,
                    subtitle: "PayLater · \(plan.progressText)\(extraNote)",
                    amount: plan.nextPaymentTotalWithFee,
                    dueDate: nextDue,
                    isOverdue: overdue,
                    iconName: "creditcard.fill"
                )
            )
        }

        for debt in debts where debt.direction == .iOwe && !debt.isPaidOff {
            guard let dueDate = debt.dueDate else { continue }
            items.append(
                UpcomingDueItem(
                    id: "debt-\(debt.uuid.uuidString)",
                    title: debt.personName,
                    subtitle: "Utang (I owe)",
                    amount: debt.remainingBalance,
                    dueDate: dueDate,
                    isOverdue: debt.isOverdue(),
                    iconName: debt.direction.iconName
                )
            )
        }

        return items.sorted { lhs, rhs in
            if lhs.isOverdue != rhs.isOverdue {
                return lhs.isOverdue && !rhs.isOverdue
            }
            if lhs.dueDate != rhs.dueDate {
                return lhs.dueDate < rhs.dueDate
            }
            return lhs.title < rhs.title
        }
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
                        Text("Total I Owe")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Color.clear.frame(width: 44, height: 44)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Combined Remaining Balance")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)

                        Text(CurrencyFormatter.format(combinedTotal))
                            .font(.system(size: 32, weight: .bold).monospacedDigit())
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)

                        Divider()

                        HStack {
                            Label("Utang (I owe)", systemImage: "person.2.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            Text(CurrencyFormatter.format(utangOwed))
                                .font(.system(size: 14, weight: .bold).monospacedDigit())
                                .foregroundStyle(AppTheme.textPrimary)
                        }

                        HStack {
                            Label("TikTok PayLater", systemImage: "creditcard.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            Text(CurrencyFormatter.format(payLaterOwed))
                                .font(.system(size: 14, weight: .bold).monospacedDigit())
                                .foregroundStyle(AppTheme.textPrimary)
                        }

                        Text("PayLater installment plans are included in the PayLater balance and are not counted twice.")
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Next payments due")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)

                        if upcomingPayments.isEmpty {
                            HStack(spacing: 10) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(AppTheme.iconForeground)
                                Text("No upcoming due dates from Utang or PayLater plans.")
                                    .font(.system(size: 13))
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .opaqueGlassCard(cornerRadius: 18, padding: 16)
                        } else {
                            VStack(spacing: 10) {
                                ForEach(upcomingPayments) { item in
                                    HStack(spacing: 12) {
                                        ZStack {
                                            Circle()
                                                .fill(item.isOverdue ? AppTheme.danger.opacity(0.12) : AppTheme.iconChipBackground)
                                                .frame(width: 40, height: 40)
                                            Image(systemName: item.iconName)
                                                .font(.system(size: 15, weight: .semibold))
                                                .foregroundStyle(item.isOverdue ? AppTheme.danger : AppTheme.iconForeground)
                                        }

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.title)
                                                .font(.system(size: 14, weight: .semibold))
                                                .foregroundStyle(AppTheme.textPrimary)
                                                .lineLimit(1)

                                            Text(item.subtitle)
                                                .font(.system(size: 12))
                                                .foregroundStyle(AppTheme.textSecondary)
                                                .lineLimit(1)
                                        }

                                        Spacer(minLength: 6)

                                        VStack(alignment: .trailing, spacing: 2) {
                                            Text(CurrencyFormatter.format(item.amount))
                                                .font(.system(size: 14, weight: .bold).monospacedDigit())
                                                .foregroundStyle(item.isOverdue ? AppTheme.danger : AppTheme.textPrimary)
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.75)

                                            Text(
                                                item.isOverdue
                                                    ? "Overdue · \(item.dueDate.formatted(.dateTime.month(.abbreviated).day()))"
                                                    : "Due \(item.dueDate.formatted(.dateTime.month(.abbreviated).day()))"
                                            )
                                            .font(.system(size: 11, weight: item.isOverdue ? .bold : .medium))
                                            .foregroundStyle(item.isOverdue ? AppTheme.danger : AppTheme.textSecondary)
                                        }
                                    }
                                    .opaqueGlassCard(cornerRadius: 18, padding: 14)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
        }
        .presentationDetents([.medium, .large])
    }
}

#Preview("Utang") {
    NavigationStack {
        UtangInstallmentsView(selectedSegment: .constant(.utang)) { _ in }
    }
    .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}

#Preview("Installments") {
    NavigationStack {
        UtangInstallmentsView(selectedSegment: .constant(.installments)) { _ in }
    }
    .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}
