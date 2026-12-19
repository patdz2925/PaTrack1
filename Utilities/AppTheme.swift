import SwiftUI
import UIKit

enum AppTheme {
    // MARK: - Palette
    static let background = Color(hex: "#F2F2F4")
    static let cardBackground = Color.white
    static let darkSurface = Color(hex: "#1C1C1E")
    static let darkSurfaceElevated = Color(hex: "#2B2B2E")
    static let darkTabActivePill = Color(hex: "#3A3A3D")

    static let accent = Color(hex: "#2F7DE1")
    static let success = Color(hex: "#16A34A")
    static let danger = Color(hex: "#E53935")

    static let textPrimary = Color(hex: "#1C1C1E")
    static let textSecondary = Color(hex: "#6E6E73")
    static let textTertiary = Color(hex: "#8E8E93")
    static let subtleFill = Color(hex: "#ECECEF")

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
