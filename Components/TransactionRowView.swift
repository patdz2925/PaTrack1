import SwiftUI

struct TransactionRowView: View {
    let transaction: Transaction
    let accounts: [Account]

    private var accentColor: Color {
        Color(hex: transaction.accentColorHex)
    }

    private var amountColor: Color {
        switch transaction.kind {
        case .expense:
            return AppTheme.danger
        case .income:
            return AppTheme.success
        case .transfer:
            return AppTheme.accent
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(accentColor.opacity(0.13))
                    .frame(width: 44, height: 44)

                Image(systemName: transaction.iconName)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(accentColor)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(transaction.displayTitle(accounts: accounts))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)

                Text(transaction.accountSubtitle(accounts: accounts))
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text(CurrencyFormatter.formatSigned(transaction.amount, kind: transaction.kind))
                    .font(.system(size: 15, weight: .semibold).monospacedDigit())
                    .foregroundStyle(amountColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(transaction.date, format: .dateTime.day().month(.abbreviated).year())
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
            }
        }
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 14)
    }
}
