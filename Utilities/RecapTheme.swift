import SwiftUI

/// Monochrome + minimal blue accent tokens dedicated to the dark PaTrack Recap
/// story and 1080x1920 share card. All Recap colors live here.
enum RecapTheme {
    static let baseBlack = Color(hex: "#0E0E0E")
    static let backgroundMid = Color(hex: "#141820")
    static let cardSurface = Color(hex: "#18181B")
    static let cardElevated = Color(hex: "#242428")

    static let accent = Color(hex: "#4C9BFF")
    static let accentDeep = Color(hex: "#2563EB")
    static let inkWhite = Color.white
    static let lightGray = Color(hex: "#D1D1D6")
    static let mutedGray = Color(hex: "#8E8E93")
    static let midGray = Color(hex: "#636366")
    static let darkGray = Color(hex: "#2C2C2E")

    /// Donut & category bar palette: top item in blue, remainder in grays.
    static let categoryBarColors: [Color] = [
        accent,
        lightGray,
        midGray
    ]

    /// Grayscale calendar heatmap cells
    static let heatEmpty = Color.white.opacity(0.08)
    static let heatBusiest = Color.white
    static let heatBusiestText = Color(hex: "#0E0E0E")
    static func heatCellFill(intensity: Double) -> Color {
        Color.white.opacity(0.18 + min(max(intensity, 0.0), 1.0) * 0.56)
    }

    /// Subtle dark monochrome + blue glow palettes per slide
    static func palette(for slide: RecapSlideKind) -> RecapSlidePalette {
        switch slide {
        case .intro:
            return RecapSlidePalette(
                baseDark: baseBlack,
                primaryAccent: accent,
                secondaryAccent: Color(hex: "#1E293B"),
                tertiaryAccent: Color(hex: "#2C2C2E"),
                wipeColor: accent
            )
        case .totalSpent:
            return RecapSlidePalette(
                baseDark: baseBlack,
                primaryAccent: Color(hex: "#3A3A3D"),
                secondaryAccent: accent,
                tertiaryAccent: Color(hex: "#1C1C1E"),
                wipeColor: Color(hex: "#2C2C2E")
            )
        case .topCategory:
            return RecapSlidePalette(
                baseDark: baseBlack,
                primaryAccent: accent,
                secondaryAccent: Color(hex: "#2C2C2E"),
                tertiaryAccent: Color(hex: "#1C1C1E"),
                wipeColor: accent
            )
        case .biggestPurchase:
            return RecapSlidePalette(
                baseDark: baseBlack,
                primaryAccent: Color(hex: "#48484A"),
                secondaryAccent: Color(hex: "#2C2C2E"),
                tertiaryAccent: accent,
                wipeColor: Color(hex: "#3A3A3D")
            )
        case .busiestDay:
            return RecapSlidePalette(
                baseDark: baseBlack,
                primaryAccent: Color(hex: "#3A3A3D"),
                secondaryAccent: Color(hex: "#242428"),
                tertiaryAccent: accent,
                wipeColor: Color(hex: "#2C2C2E")
            )
        case .moneyFlow:
            return RecapSlidePalette(
                baseDark: baseBlack,
                primaryAccent: accent,
                secondaryAccent: Color(hex: "#2C2C2E"),
                tertiaryAccent: Color(hex: "#1E293B"),
                wipeColor: accent
            )
        case .loggingStreak:
            return RecapSlidePalette(
                baseDark: baseBlack,
                primaryAccent: Color(hex: "#48484A"),
                secondaryAccent: accent,
                tertiaryAccent: Color(hex: "#242428"),
                wipeColor: Color(hex: "#3A3A3D")
            )
        case .share:
            return RecapSlidePalette(
                baseDark: baseBlack,
                primaryAccent: accent,
                secondaryAccent: Color(hex: "#1E293B"),
                tertiaryAccent: Color(hex: "#2C2C2E"),
                wipeColor: accent
            )
        }
    }
}
