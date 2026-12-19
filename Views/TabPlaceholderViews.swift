import SwiftData
import SwiftUI

struct ProgressPlaceholderView: View {
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Installment.createdAt, order: .reverse) private var installments: [Installment]
    @Query(sort: \Debt.createdAt, order: .reverse) private var debts: [Debt]

    private var monthlySpent: Decimal {
        BalanceCalculator.monthlySpent(transactions: transactions)
    }

    private var monthlyIncome: Decimal {
        BalanceCalculator.monthlyIncome(transactions: transactions)
    }

    private var totalOverdue: Decimal {
        BalanceCalculator.totalOverdue(installments: installments, debts: debts)
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: AppTheme.sectionSpacing) {
                Text("Progress")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.top, 8)

                HStack(spacing: 10) {
                    statCard(
                        label: "Spent",
                        value: CurrencyFormatter.format(monthlySpent),
                        valueColor: AppTheme.textPrimary
                    )
                    statCard(
                        label: "Income",
                        value: CurrencyFormatter.format(monthlyIncome),
                        valueColor: AppTheme.success
                    )
                    statCard(
                        label: "Overdue",
                        value: CurrencyFormatter.format(totalOverdue),
                        valueColor: totalOverdue > .zero ? AppTheme.danger : AppTheme.textPrimary
                    )
                }

                VStack(alignment: .leading, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(AppTheme.accent.opacity(0.13))
                            .frame(width: 44, height: 44)

                        Image(systemName: "chart.xyaxis.line")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(AppTheme.accent)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Analytics, Utang & Installments")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)

                        Text("The monthly spending area chart arrives in Phase 5, followed by Utang and installment tracking in Phase 6.")
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 20)
            }
            .padding(.horizontal, AppTheme.screenHorizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, AppTheme.floatingTabBarClearance)
        }
        .background(AppTheme.background.ignoresSafeArea())
    }

    private func statCard(label: String, value: String, valueColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            Text(value)
                .font(.system(size: 14, weight: .bold).monospacedDigit())
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .paTrackCard(cornerRadius: 20, padding: 14)
    }
}

#Preview("Progress Tab") {
    ProgressPlaceholderView()
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}
