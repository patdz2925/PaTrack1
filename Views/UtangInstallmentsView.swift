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
        .background(AppTheme.background.ignoresSafeArea())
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
                Text("Move \"\(installment.itemName)\" back from \(installment.safePaidPayments) of \(installment.safeTotalPayments) and remove its linked expense transaction?")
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
        HStack(spacing: 10) {
            summaryStatCard(
                label: "I owe",
                value: CurrencyFormatter.format(totalIOweRemaining),
                valueColor: AppTheme.textPrimary
            )

            summaryStatCard(
                label: "Owed to me",
                value: CurrencyFormatter.format(totalOwedToMeRemaining),
                valueColor: AppTheme.success
            )
        }
    }

    private func summaryStatCard(label: String, value: String, valueColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
                .lineLimit(1)

            Text(value)
                .font(.system(size: 14, weight: .bold).monospacedDigit())
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .paTrackCard(cornerRadius: 20, padding: 14)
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
                        .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(isSelected ? AppTheme.cardBackground : Color.clear)
                                .shadow(
                                    color: isSelected ? AppTheme.cardShadowColor : Color.clear,
                                    radius: 8,
                                    x: 0,
                                    y: 3
                                )
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppTheme.subtleFill)
        )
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
                            .background(
                                Capsule()
                                    .fill(isSelected ? AppTheme.darkSurface : AppTheme.cardBackground)
                                    .shadow(color: AppTheme.cardShadowColor, radius: 6, x: 0, y: 2)
                            )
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
        let tint: Color = debt.isPaidOff
            ? AppTheme.success
            : (overdue ? AppTheme.danger : (debt.direction == .iOwe ? AppTheme.danger : AppTheme.success))
        let barColor: Color = debt.isPaidOff ? AppTheme.success : (overdue ? AppTheme.danger : AppTheme.accent)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(tint.opacity(0.13))
                        .frame(width: 44, height: 44)

                    Image(systemName: debt.direction.iconName)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(tint)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(debt.personName)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)

                        if debt.isPaidOff {
                            Text("Settled")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(AppTheme.success)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(AppTheme.success.opacity(0.14)))
                        } else if overdue {
                            Text("Overdue")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(AppTheme.danger)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(AppTheme.danger.opacity(0.14)))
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
                    color: debt.isPaidOff ? AppTheme.success : (overdue ? AppTheme.danger : AppTheme.textPrimary)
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
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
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
        let tint: Color = completed ? AppTheme.success : (overdue ? AppTheme.danger : AppTheme.accent)
        let displayPayment = completed ? installment.perPaymentAmount : installment.nextPaymentAmount

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(tint.opacity(0.13))
                        .frame(width: 44, height: 44)

                    Image(systemName: installment.iconName)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(tint)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(installment.itemName)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    Text(installment.storeName.isEmpty ? "Installment Plan" : installment.storeName)
                        .font(.system(size: 13))
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                VStack(alignment: .trailing, spacing: 3) {
                    Text("-\(CurrencyFormatter.format(displayPayment))")
                        .font(.system(size: 15, weight: .bold).monospacedDigit())
                        .foregroundStyle(completed ? AppTheme.textSecondary : (overdue ? AppTheme.danger : AppTheme.textPrimary))

                    if completed {
                        Text("Completed")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppTheme.success)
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
                progressBar(fraction: installment.progressFraction, tint: tint)

                HStack {
                    Text("Total \(CurrencyFormatter.format(installment.totalAmount))")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    Text(completed ? "Paid in full" : "Remaining \(CurrencyFormatter.format(installment.remainingAmount))")
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(completed ? AppTheme.success : AppTheme.textSecondary)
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
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(AppTheme.danger))
                }

                Spacer(minLength: 6)

                if completed {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                        Text("Paid Off")
                    }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(AppTheme.success)
                } else {
                    Button {
                        Haptics.impactLight()
                        payingInstallment = installment
                    } label: {
                        Text("Mark as paid")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(overdue ? .white : AppTheme.accent)
                            .padding(.horizontal, overdue ? 12 : 4)
                            .padding(.vertical, overdue ? 6 : 2)
                            .background(
                                Capsule()
                                    .fill(overdue ? AppTheme.danger : Color.clear)
                            )
                    }
                    .buttonStyle(ScalePressButtonStyle(pressedScale: 0.94))
                }
            }
        }
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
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
                    .fill(AppTheme.accent.opacity(0.12))
                    .frame(width: 54, height: 54)
                Image(systemName: iconName)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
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
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 24)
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
            Haptics.impactLight()
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }

    private func undoLastPayment(for installment: Installment) {
        let currentPaid = installment.safePaidPayments
        guard currentPaid > 0 else { return }

        let linkedTransactions = transactions
            .filter { $0.linkedInstallmentUUID == installment.uuid }
            .sorted { lhs, rhs in
                if lhs.createdAt != rhs.createdAt {
                    return lhs.createdAt > rhs.createdAt
                }
                return lhs.date > rhs.date
            }

        let expectedNote = "\(installment.itemName) \(currentPaid) of \(installment.safeTotalPayments)"
        let targetTransaction = linkedTransactions.first(where: { $0.note == expectedNote })
            ?? linkedTransactions.first

        if let targetTransaction {
            modelContext.delete(targetTransaction)
        }

        let newPaidCount = max(0, currentPaid - 1)
        installment.paidPayments = newPaidCount
        if newPaidCount == 0 {
            installment.lastPaidDate = nil
        } else {
            let remainingLinked = linkedTransactions.filter { $0.uuid != targetTransaction?.uuid }
            installment.lastPaidDate = remainingLinked.first?.date
        }

        do {
            try modelContext.save()
            Haptics.impactLight()
        } catch {
            saveErrorMessage = error.localizedDescription
        }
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
