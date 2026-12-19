import Charts
import SwiftUI

struct MonthlyAnalyticsSection: View {
    let transactions: [Transaction]
    let accounts: [Account]
    let installments: [Installment]
    let debts: [Debt]
    var onAddTransaction: ((TransactionKind) -> Void)? = nil

    @State private var selectedMonth: Date = AnalyticsCalculator.startOfMonth(for: Date())
    @State private var selectedMetric: AnalyticsMetric = .spent
    @State private var selectedChartDate: Date? = nil

    private var canGoNextMonth: Bool {
        AnalyticsCalculator.canAdvanceMonth(from: selectedMonth)
    }

    private var monthlySpent: Decimal {
        BalanceCalculator.monthlySpent(transactions: transactions, monthOf: selectedMonth)
    }

    private var monthlyIncome: Decimal {
        BalanceCalculator.monthlyIncome(transactions: transactions, monthOf: selectedMonth)
    }

    private var totalOverdue: Decimal {
        BalanceCalculator.totalOverdue(
            installments: installments,
            debts: debts,
            accounts: accounts,
            transactions: transactions
        )
    }

    private var activeMetricTotal: Decimal {
        selectedMetric == .spent ? monthlySpent : monthlyIncome
    }

    private var chartPoints: [DailyCumulativePoint] {
        AnalyticsCalculator.cumulativeDailySeries(
            transactions: transactions,
            metric: selectedMetric,
            monthOf: selectedMonth
        )
    }

    private var selectedPoint: DailyCumulativePoint? {
        guard let selectedChartDate, !chartPoints.isEmpty else { return nil }
        let calendar = Calendar.current
        if let exact = chartPoints.first(where: { calendar.isDate($0.date, inSameDayAs: selectedChartDate) }) {
            return exact
        }
        return chartPoints.min { lhs, rhs in
            abs(lhs.date.timeIntervalSince(selectedChartDate)) < abs(rhs.date.timeIntervalSince(selectedChartDate))
        }
    }

    private var topCategories: [CategoryBreakdownItem] {
        AnalyticsCalculator.topExpenseCategories(
            transactions: transactions,
            monthOf: selectedMonth,
            limit: 5
        )
    }

    private var monthTitle: String {
        selectedMonth.formatted(.dateTime.month(.wide).year())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            monthSelectorBar

            chartCard

            statCardsRow

            topCategoriesCard
        }
    }

    // MARK: - Month Selector

    private var monthSelectorBar: some View {
        HStack(spacing: 12) {
            Button {
                Haptics.selection()
                selectedChartDate = nil
                withAnimation(.easeInOut(duration: 0.2)) {
                    selectedMonth = AnalyticsCalculator.monthByAdding(-1, to: selectedMonth)
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .frame(width: 36, height: 36)
                    .background {
                        ZStack {
                            Circle().fill(.ultraThinMaterial)
                            Circle().fill(Color.white.opacity(0.42))
                        }
                        .shadow(color: AppTheme.cardShadowColor, radius: 8, x: 0, y: 3)
                    }
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(0.6), lineWidth: 0.8)
                            .allowsHitTesting(false)
                    )
            }
            .buttonStyle(ScalePressButtonStyle(pressedScale: 0.92))
            .accessibilityLabel("Previous month")

            Spacer()

            Text(monthTitle)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer()

            Button {
                guard canGoNextMonth else { return }
                Haptics.selection()
                selectedChartDate = nil
                withAnimation(.easeInOut(duration: 0.2)) {
                    selectedMonth = AnalyticsCalculator.monthByAdding(1, to: selectedMonth)
                }
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(canGoNextMonth ? AppTheme.textPrimary : AppTheme.textTertiary.opacity(0.45))
                    .frame(width: 36, height: 36)
                    .background {
                        ZStack {
                            Circle().fill(.ultraThinMaterial)
                            Circle().fill(Color.white.opacity(0.42))
                        }
                        .shadow(color: AppTheme.cardShadowColor, radius: 8, x: 0, y: 3)
                    }
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(0.6), lineWidth: 0.8)
                            .allowsHitTesting(false)
                    )
            }
            .buttonStyle(ScalePressButtonStyle(pressedScale: 0.92))
            .disabled(!canGoNextMonth)
            .accessibilityLabel("Next month")
        }
    }

    // MARK: - Total, Toggle & Line Chart

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(selectedMetric == .spent ? "Monthly Spent" : "Monthly Income")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)

                    Text(CurrencyFormatter.format(activeMetricTotal))
                        .font(.system(size: 30, weight: .bold).monospacedDigit())
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .contentTransition(.numericText())
                }

                Spacer(minLength: 6)

                metricTogglePill
            }

            if chartPoints.isEmpty {
                chartEmptyState
            } else {
                cumulativeChartView
                    .frame(height: 190)

                if let firstDate = chartPoints.first?.date,
                   let lastDate = chartPoints.last?.date {
                    HStack {
                        Text(firstDate, format: .dateTime.month(.abbreviated).day().year())
                        Spacer()
                        Text(lastDate, format: .dateTime.month(.abbreviated).day().year())
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
        .glassCard(cornerRadius: AppTheme.heroCornerRadius, padding: 18)
    }

    private var metricTogglePill: some View {
        HStack(spacing: 3) {
            ForEach(AnalyticsMetric.allCases) { metric in
                let isSelected = selectedMetric == metric
                Button {
                    guard selectedMetric != metric else { return }
                    Haptics.selection()
                    selectedChartDate = nil
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedMetric = metric
                    }
                } label: {
                    Text(metric.rawValue)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isSelected ? .white : AppTheme.textSecondary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(
                            Capsule()
                                .fill(isSelected ? AppTheme.accent : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Capsule().fill(Color.white.opacity(0.85)))
        .overlay(
            Capsule()
                .strokeBorder(AppTheme.hairline, lineWidth: 0.85)
                .allowsHitTesting(false)
        )
    }

    private var cumulativeChartView: some View {
        Chart {
            ForEach(chartPoints) { point in
                AreaMark(
                    x: .value("Date", point.date, unit: .day),
                    y: .value("Total", point.cumulativeAmount)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            AppTheme.accent.opacity(0.14),
                            AppTheme.accent.opacity(0.01)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LineMark(
                    x: .value("Date", point.date, unit: .day),
                    y: .value("Total", point.cumulativeAmount)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(AppTheme.accent)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

                if point.dailyAmount > .zero {
                    PointMark(
                        x: .value("Date", point.date, unit: .day),
                        y: .value("Total", point.cumulativeAmount)
                    )
                    .symbol {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 7, height: 7)
                            .overlay(
                                Circle()
                                    .stroke(AppTheme.accent, lineWidth: 2)
                            )
                    }
                }
            }

            if let activePoint = selectedPoint {
                RuleMark(x: .value("Selected", activePoint.date, unit: .day))
                    .foregroundStyle(AppTheme.accent.opacity(0.7))
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
                    .annotation(
                        position: .top,
                        spacing: 8,
                        overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
                    ) {
                        chartTooltip(for: activePoint)
                    }

                PointMark(
                    x: .value("Selected", activePoint.date, unit: .day),
                    y: .value("Selected Total", activePoint.cumulativeAmount)
                )
                .symbol {
                    Circle()
                        .fill(AppTheme.accent)
                        .frame(width: 11, height: 11)
                        .overlay(
                            Circle()
                                .stroke(Color.white, lineWidth: 2.5)
                        )
                        .shadow(color: AppTheme.accent.opacity(0.35), radius: 4, x: 0, y: 2)
                }
            }
        }
        .chartXSelection(value: $selectedChartDate)
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.6, dash: [3, 3]))
                    .foregroundStyle(AppTheme.textTertiary.opacity(0.28))
                AxisValueLabel {
                    if let decimalValue = value.as(Decimal.self) {
                        Text(CurrencyFormatter.formatCompact(decimalValue))
                            .font(.system(size: 11, weight: .medium).monospacedDigit())
                            .foregroundStyle(AppTheme.textSecondary)
                    } else if let intValue = value.as(Int.self) {
                        Text(CurrencyFormatter.formatCompact(Decimal(intValue)))
                            .font(.system(size: 11, weight: .medium).monospacedDigit())
                            .foregroundStyle(AppTheme.textSecondary)
                    } else if let doubleValue = value.as(Double.self) {
                        Text(CurrencyFormatter.formatCompact(Decimal(doubleValue)))
                            .font(.system(size: 11, weight: .medium).monospacedDigit())
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
            }
        }
        .padding(.top, 26)
    }

    private func chartTooltip(for point: DailyCumulativePoint) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(CurrencyFormatter.format(point.cumulativeAmount))
                .font(.system(size: 13, weight: .bold).monospacedDigit())
                .foregroundStyle(AppTheme.textPrimary)

            Text(point.date, format: .dateTime.month(.abbreviated).day().year())
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            if point.dailyAmount > .zero {
                Text("+\(CurrencyFormatter.format(point.dailyAmount)) that day")
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(AppTheme.accent)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AppTheme.cardBackground)
                .shadow(color: Color.black.opacity(0.12), radius: 10, x: 0, y: 4)
        )
    }

    private var chartEmptyState: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(AppTheme.iconChipBackground)
                    .frame(width: 48, height: 48)
                Image(systemName: "chart.xyaxis.line")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(AppTheme.iconForeground)
            }

            Text(selectedMetric == .spent ? "No expenses in \(monthTitle)" : "No income in \(monthTitle)")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)

            Text("Add transactions in this month to see your cumulative curve.")
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)

            if canGoNextMonth {
                Button {
                    Haptics.selection()
                    selectedChartDate = nil
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedMonth = AnalyticsCalculator.startOfMonth(for: Date())
                    }
                } label: {
                    Text("Jump to This Month")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(AppTheme.darkSurface))
                }
                .buttonStyle(ScalePressButtonStyle())
            } else if let onAddTransaction {
                Button {
                    Haptics.impactLight()
                    onAddTransaction(selectedMetric == .spent ? .expense : .income)
                } label: {
                    Text(selectedMetric == .spent ? "Add Expense" : "Add Income")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(AppTheme.darkSurface))
                }
                .buttonStyle(ScalePressButtonStyle())
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 176)
    }

    // MARK: - Stat Cards

    private var statCardsRow: some View {
        HStack(spacing: 10) {
            statCard(
                label: "Spent",
                value: CurrencyFormatter.format(monthlySpent),
                valueColor: AppTheme.textPrimary
            )

            statCard(
                label: "Income",
                value: CurrencyFormatter.format(monthlyIncome),
                valueColor: AppTheme.incomeAmount
            )

            statCard(
                label: "Overdue",
                value: CurrencyFormatter.format(totalOverdue),
                valueColor: totalOverdue > .zero ? AppTheme.danger : AppTheme.textPrimary
            )
        }
    }

    private func statCard(label: String, value: String, valueColor: Color) -> some View {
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
        .glassCard(cornerRadius: 20, padding: 14)
    }

    // MARK: - Top Categories

    private var topCategoriesCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Top categories")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)

                Spacer()

                Text(monthTitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            if topCategories.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "chart.pie.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppTheme.textTertiary)
                    Text("No expense categories recorded for \(monthTitle).")
                        .font(.system(size: 13))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .padding(.vertical, 6)
            } else {
                VStack(spacing: 14) {
                    ForEach(Array(topCategories.enumerated()), id: \.element.id) { index, item in
                        categoryBreakdownRow(item, isTop: index == 0, rank: index)
                    }
                }
            }
        }
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)
    }

    private func categoryBreakdownRow(_ item: CategoryBreakdownItem, isTop: Bool, rank: Int) -> some View {
        let barColor: Color = isTop
            ? AppTheme.chartPrimary
            : (rank == 1 ? AppTheme.chartSecondary : AppTheme.chartTertiary)
        let clampedFraction = CGFloat(min(max(item.shareFraction, 0.0), 1.0))

        return VStack(spacing: 7) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(AppTheme.iconChipBackground)
                        .frame(width: 34, height: 34)

                    Image(systemName: item.category.iconName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.iconForeground)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(item.category.displayName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("\(item.percentage)% of monthly spending")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer(minLength: 8)

                Text(CurrencyFormatter.format(item.amount))
                    .font(.system(size: 14, weight: .bold).monospacedDigit())
                    .foregroundStyle(AppTheme.textPrimary)
            }

            GeometryReader { geometry in
                let barWidth = max(CGFloat(0), geometry.size.width * clampedFraction)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(AppTheme.chartTrack)
                    Capsule()
                        .fill(barColor)
                        .frame(width: barWidth)
                }
            }
            .frame(height: 6)
        }
    }
}

#Preview {
    ScrollView {
        MonthlyAnalyticsSection(
            transactions: [],
            accounts: [],
            installments: [],
            debts: []
        )
        .padding(20)
    }
    .background(AppTheme.background)
}
