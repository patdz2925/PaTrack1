import SwiftUI
import UIKit

enum AppTheme {
    // MARK: - Core Palette (Single Source of Truth)
    static let background = Color(hex: "#F2F2F4")
    static let cardBackground = Color.white
    static let darkSurface = Color(hex: "#1C1C1E")
    static let darkSurfaceElevated = Color(hex: "#27272A")
    static let darkTabActivePill = Color(hex: "#3A3A3D")

    static let accent = Color(hex: "#2F7DE1")
    static let accentLight = Color(hex: "#5AA0F2")
    static let success = Color(hex: "#16A34A")
    static let danger = Color(hex: "#E53935")
    static let warning = Color(hex: "#D97706")
    static let warningFill = Color(hex: "#FEF3C7")
    static let payLaterAccent = Color(hex: "#8B5CF6")

    static let textPrimary = Color(hex: "#1C1C1E")
    static let textSecondary = Color(hex: "#6E6E73")
    static let textTertiary = Color(hex: "#8E8E93")
    static let hairline = Color(hex: "#E5E5EA")
    static let subtleFill = Color(hex: "#ECECEF")
    static let iconChipBackground = Color(hex: "#E5E5EA")
    static let iconForeground = Color(hex: "#1C1C1E")

    // MARK: - Semantic Amount Tokens
    static let expenseAmount = danger
    static let incomeAmount = success
    static let transferAmount = accent

    // MARK: - Ambient Pastel Blobs (GlassBackground)
    static let blobBlue = Color(hex: "#2F7DE1")
    static let blobMint = Color(hex: "#10B981")
    static let blobPurple = Color(hex: "#8B5CF6")
    static let blobPeach = Color(hex: "#FB923C")

    // MARK: - Wallet Card Tokens (Stitched Black Leather, Blue Peso Bills, Blue/Green Cards)
    static let leatherBackTop = Color(hex: "#19191B")
    static let leatherBackBottom = Color(hex: "#0F0F11")
    static let leatherFrontTop = Color(hex: "#2D2D31")
    static let leatherFrontMid = Color(hex: "#1E1E21")
    static let leatherFrontBottom = Color(hex: "#141416")

    static let billBlueLight = Color(hex: "#C8E6FC")
    static let billBlueMid = Color(hex: "#8BC5F2")
    static let billBlueDark = Color(hex: "#589FDB")
    static let billSun = Color(hex: "#FEF3C7")
    static let billInk = Color(hex: "#1E4B7A")

    static let gcashCardBackTop = Color(hex: "#1D4ED8")
    static let gcashCardBackBottom = Color(hex: "#2563EB")
    static let gcashCardFrontTop = Color(hex: "#2F7DE1")
    static let gcashCardFrontBottom = Color(hex: "#5AA8FA")

    static let mayaCardBackTop = Color(hex: "#047857")
    static let mayaCardBackBottom = Color(hex: "#0D9488")
    static let mayaCardFrontTop = Color(hex: "#10B981")
    static let mayaCardFrontBottom = Color(hex: "#34D399")

    static let chipGoldLight = Color(hex: "#FDE68A")
    static let chipGoldDark = Color(hex: "#D97706")

    // MARK: - Category & Account Color Helpers
    static func color(forHex hex: String) -> Color {
        Color(hex: hex)
    }

    static func categoryColor(_ category: ExpenseCategory) -> Color {
        Color(hex: category.colorHex)
    }

    static func incomeCategoryColor(_ category: IncomeCategory) -> Color {
        Color(hex: category.colorHex)
    }

    static func accountColor(_ account: Account) -> Color {
        Color(hex: account.colorHex)
    }

    static func transactionColor(_ transaction: Transaction) -> Color {
        Color(hex: transaction.accentColorHex)
    }

    // MARK: - Radii
    static let cardCornerRadius: CGFloat = 24
    static let heroCornerRadius: CGFloat = 26
    static let quickActionCornerRadius: CGFloat = 22
    static let tabBarCornerRadius: CGFloat = 32

    // MARK: - Layout
    static let screenHorizontalPadding: CGFloat = 20
    static let sectionSpacing: CGFloat = 20
    static let floatingTabBarClearance: CGFloat = 112

    // MARK: - Shadows
    static let cardShadowColor = Color.black.opacity(0.055)
    static let cardShadowRadius: CGFloat = 16
    static let cardShadowY: CGFloat = 6

    static let floatingShadowColor = Color.black.opacity(0.22)
    static let floatingShadowRadius: CGFloat = 20
    static let floatingShadowY: CGFloat = 10
}

extension Color {
    init(hex: String) {
        let cleaned = hex
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")

        var rgbValue: UInt64 = 0
        guard cleaned.count == 6, Scanner(string: cleaned).scanHexInt64(&rgbValue) else {
            self = Color.gray
            return
        }

        let red = Double((rgbValue & 0xFF0000) >> 16) / 255.0
        let green = Double((rgbValue & 0x00FF00) >> 8) / 255.0
        let blue = Double(rgbValue & 0x0000FF) / 255.0

        self.init(.sRGB, red: red, green: green, blue: blue, opacity: 1.0)
    }
}

@MainActor
enum Haptics {
    static func impactLight() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }

    static func impactMedium() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
    }

    static func selection() {
        let generator = UISelectionFeedbackGenerator()
        generator.selectionChanged()
    }

    static func notifySuccess() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }
}
