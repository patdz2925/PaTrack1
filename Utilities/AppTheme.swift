import SwiftUI
import UIKit

enum AppTheme {
    // MARK: - Core Monochrome Palette (Single Source of Truth)
    static let background = Color(hex: "#F2F2F4")
    static let backgroundCoolWhite = Color(hex: "#FAFBFD")
    static let cardBackground = Color.white
    static let ink = Color(hex: "#1C1C1E")
    static let black = Color(hex: "#0E0E0E")

    static let darkSurface = Color(hex: "#1C1C1E")
    static let darkSurfaceElevated = Color(hex: "#2B2B2E")
    static let darkTabActivePill = Color(hex: "#3A3A3D")

    static let textPrimary = Color(hex: "#1C1C1E")
    /// Accessible secondary text (~5.9:1 on white, ~5.2:1 on #F2F2F4)
    static let textSecondary = Color(hex: "#636366")
    static let textTertiary = Color(hex: "#8E8E93")
    static let hairline = Color(hex: "#E5E5EA")
    static let subtleFill = Color(hex: "#E5E5EA")

    /// Minimal blue accent (matches the app logo's dot)
    static let accent = Color(hex: "#4C9BFF")
    /// Danger red: destructive actions, overdue, and over-credit-limit states only
    static let danger = Color(hex: "#DC2626")

    // MARK: - Semantic Tokens
    static let iconChipBackground = Color(hex: "#E5E5EA")
    static let iconForeground = Color(hex: "#1C1C1E")

    static let expenseAmount = Color(hex: "#1C1C1E")
    static let incomeAmount = Color(hex: "#4C9BFF")
    static let transferAmount = Color(hex: "#636366")

    // MARK: - Chart Tokens (Blue Top / Grayscale Remainder)
    static let chartPrimary = Color(hex: "#4C9BFF")
    static let chartSecondary = Color(hex: "#8E8E93")
    static let chartTertiary = Color(hex: "#C7C7CC")
    static let chartTrack = Color(hex: "#E5E5EA")

    // MARK: - Wallet Card Tokens (Black Leather, Blue-Gray Bills, Gray/White Cards)
    static let leatherBackTop = Color(hex: "#19191B")
    static let leatherBackBottom = Color(hex: "#0F0F11")
    static let leatherFrontTop = Color(hex: "#2D2D31")
    static let leatherFrontMid = Color(hex: "#1E1E21")
    static let leatherFrontBottom = Color(hex: "#141416")
    static let leatherStitch = Color(hex: "#8E8E93")

    static let billBlueGrayLight = Color(hex: "#D6E3F0")
    static let billBlueGrayMid = Color(hex: "#A8C1DA")
    static let billBlueGrayDark = Color(hex: "#7A99B8")
    static let billInk = Color(hex: "#2C4259")

    static let peekCardWhiteTop = Color(hex: "#F8F8FA")
    static let peekCardWhiteBottom = Color(hex: "#E5E5EA")
    static let peekCardGrayTop = Color(hex: "#D1D1D6")
    static let peekCardGrayBottom = Color(hex: "#AEAEB2")
    static let peekCardDarkGrayTop = Color(hex: "#636366")
    static let peekCardDarkGrayBottom = Color(hex: "#48484A")
    static let peekCardChipLight = Color(hex: "#D1D1D6")
    static let peekCardChipDark = Color(hex: "#8E8E93")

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
    static let cardShadowColor = Color.black.opacity(0.05)
    static let cardShadowRadius: CGFloat = 14
    static let cardShadowY: CGFloat = 5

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
