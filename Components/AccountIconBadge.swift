import SwiftUI

enum AccountLogoAsset {
    static func assetName(for accountName: String) -> String? {
        let lower = accountName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        if lower == "gcash" || lower.contains("gcash") {
            return "LogoGCash"
        }
        if lower == "maya savings" || lower == "maya" || lower.contains("maya") {
            return "LogoMaya"
        }
        if lower == "tiktok paylater" || lower.contains("tiktok") || lower.contains("paylater") {
            return "LogoTikTok"
        }
        return nil
    }
}

/// Circular account badge that renders the GCash, Maya, or TikTok logo asset
/// when matched by account name, falling back to a tinted SF Symbol circle.
struct AccountIconBadge: View {
    let accountName: String
    let fallbackIconName: String
    let tintColor: Color
    var size: CGFloat = 46
    var iconFontSize: CGFloat = 18

    init(
        account: Account,
        overrideTint: Color? = nil,
        size: CGFloat = 46,
        iconFontSize: CGFloat = 18
    ) {
        self.accountName = account.name
        self.fallbackIconName = account.iconName
        self.tintColor = overrideTint ?? AppTheme.accountColor(account)
        self.size = size
        self.iconFontSize = iconFontSize
    }

    init(
        accountName: String,
        fallbackIconName: String,
        tintColor: Color,
        size: CGFloat = 46,
        iconFontSize: CGFloat = 18
    ) {
        self.accountName = accountName
        self.fallbackIconName = fallbackIconName
        self.tintColor = tintColor
        self.size = size
        self.iconFontSize = iconFontSize
    }

    var body: some View {
        if let assetName = AccountLogoAsset.assetName(for: accountName) {
            Image(assetName)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .strokeBorder(Color.black.opacity(0.08), lineWidth: 0.75)
                )
        } else {
            ZStack {
                Circle()
                    .fill(tintColor.opacity(0.14))
                    .frame(width: size, height: size)

                Image(systemName: fallbackIconName)
                    .font(.system(size: iconFontSize, weight: .semibold))
                    .foregroundStyle(tintColor)
            }
        }
    }
}

/// Compact inline logo or SF Symbol for account picker pills and wallet headers.
struct AccountChipIcon: View {
    let account: Account
    let isSelected: Bool
    var size: CGFloat = 18

    var body: some View {
        if let assetName = AccountLogoAsset.assetName(for: account.name) {
            Image(assetName)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
        } else {
            Image(systemName: account.iconName)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isSelected ? .white : AppTheme.accountColor(account))
        }
    }
}
