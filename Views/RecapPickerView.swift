import SwiftData
import SwiftUI

struct RecapPickerView: View {
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]

    @State private var selectedMonthData: RecapMonthData? = nil

    private var availableMonths: [RecapMonthSummary] {
        RecapCalculator.availableMonths(from: transactions)
    }

    var body: some View {
        ZStack {
            GlassBackground()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    headerBar

                    if availableMonths.isEmpty {
                        emptyStateCard
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(availableMonths) { summary in
                                monthRowCard(summary)
                            }
                        }
                    }
                }
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
        }
        .fullScreenCover(item: $selectedMonthData) { data in
            RecapStoryView(data: data)
        }
    }

    private var headerBar: some View {
        HStack {
            RoundIconButton(systemName: "xmark", accessibilityLabel: "Close recaps") {
                dismiss()
            }

            Spacer()

            Text("Monthly Recaps")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer()

            Color.clear.frame(width: 44, height: 44)
        }
    }

    private func monthRowCard(_ summary: RecapMonthSummary) -> some View {
        let subtitleMetric: String = {
            if summary.totalSpent > .zero {
                return "Spent \(CurrencyFormatter.format(summary.totalSpent))"
            }
            return "Income \(CurrencyFormatter.format(summary.totalIncome))"
        }()

        return Button {
            Haptics.impactLight()
            selectedMonthData = RecapCalculator.calculate(
                for: summary.monthStart,
                transactions: transactions
            )
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#0E0E0E"), Color(hex: "#1E3A8A")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 52, height: 52)

                    Image(systemName: "sparkles")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Color(hex: "#4C9BFF"))
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(summary.displayPeriodTitle)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)

                    Text(summary.personalityTitle)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)

                    Text("\(subtitleMetric) · \(summary.transactionCount) \(summary.transactionCount == 1 ? "entry" : "entries")")
                        .font(.system(size: 12).monospacedDigit())
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: 6)

                Image(systemName: "play.circle.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
            }
        }
        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.97))
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
        .accessibilityLabel("Open \(summary.displayPeriodTitle) recap")
    }

    private var emptyStateCard: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(AppTheme.accent.opacity(0.14))
                    .frame(width: 56, height: 56)
                Image(systemName: "sparkles")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
            }

            Text("No Monthly Recaps Yet")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            Text("Add an expense or income and your recap will appear here.")
                .font(.system(size: 13))
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 26)
    }
}
