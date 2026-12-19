import SwiftUI

/// Static neutral monochrome background with a faint cool-white gradient
/// and a single barely-visible blue glow at the top (< 8% opacity).
struct GlassBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    AppTheme.backgroundCoolWhite,
                    AppTheme.background,
                    AppTheme.background
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            GeometryReader { geometry in
                let width = geometry.size.width

                Circle()
                    .fill(AppTheme.accent.opacity(0.06))
                    .frame(width: width * 1.05, height: width * 1.05)
                    .blur(radius: 90)
                    .position(x: width * 0.50, y: -width * 0.12)
                    .frame(width: width, height: geometry.size.height)
                    .clipped()
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Reusable frosted glass card modifier with iOS 26 Liquid Glass support
/// and an `.ultraThinMaterial` fallback for iOS 18–25 and Xcode < 26.
struct GlassCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let whiteTintOpacity: Double
    let useNativeGlass: Bool

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if useNativeGlass, #available(iOS 26.0, *) {
            content
                .background {
                    if whiteTintOpacity > 0 {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(Color.white.opacity(whiteTintOpacity))
                    }
                }
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .shadow(
                    color: AppTheme.cardShadowColor,
                    radius: AppTheme.cardShadowRadius,
                    x: 0,
                    y: AppTheme.cardShadowY
                )
        } else {
            materialGlassBody(content)
        }
        #else
        materialGlassBody(content)
        #endif
    }

    @ViewBuilder
    private func materialGlassBody(_ content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)

                    shape.fill(Color.white.opacity(whiteTintOpacity > 0 ? whiteTintOpacity : 0.28))

                    // Subtle top-left inner specular highlight
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.36),
                                Color.white.opacity(0.0)
                            ],
                            startPoint: .topLeading,
                            endPoint: .center
                        )
                    )
                }
                .shadow(
                    color: AppTheme.cardShadowColor,
                    radius: AppTheme.cardShadowRadius,
                    x: 0,
                    y: AppTheme.cardShadowY
                )
            }
            .overlay(
                shape
                    .strokeBorder(AppTheme.hairline, lineWidth: 0.85)
                    .allowsHitTesting(false)
            )
    }
}

struct GlassCapsuleModifier: ViewModifier {
    let isDarkSelected: Bool

    func body(content: Content) -> some View {
        if isDarkSelected {
            content
                .background(
                    Capsule()
                        .fill(AppTheme.accent)
                        .shadow(color: AppTheme.accent.opacity(0.22), radius: 6, x: 0, y: 2)
                )
        } else {
            content
                .background {
                    ZStack {
                        Capsule().fill(.ultraThinMaterial)
                        Capsule().fill(Color.white.opacity(0.72))
                    }
                    .shadow(color: AppTheme.cardShadowColor, radius: 5, x: 0, y: 2)
                }
                .overlay(
                    Capsule()
                        .strokeBorder(AppTheme.hairline, lineWidth: 0.85)
                        .allowsHitTesting(false)
                )
        }
    }
}

extension View {
    func glassCardSurface(cornerRadius: CGFloat = AppTheme.cardCornerRadius) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, whiteTintOpacity: 0.28, useNativeGlass: true))
    }

    func glassCard(
        cornerRadius: CGFloat = AppTheme.cardCornerRadius,
        padding: CGFloat = 16
    ) -> some View {
        self
            .padding(padding)
            .glassCardSurface(cornerRadius: cornerRadius)
    }

    /// Higher-opacity frosted glass (70% white over material) for transaction rows
    /// and Utang/Installment cards so monetary amounts remain crisp and legible.
    func opaqueGlassCardSurface(cornerRadius: CGFloat = AppTheme.cardCornerRadius) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, whiteTintOpacity: 0.70, useNativeGlass: false))
    }

    func opaqueGlassCard(
        cornerRadius: CGFloat = AppTheme.cardCornerRadius,
        padding: CGFloat = 16
    ) -> some View {
        self
            .padding(padding)
            .opaqueGlassCardSurface(cornerRadius: cornerRadius)
    }

    func glassPill(isSelected: Bool = false) -> some View {
        modifier(GlassCapsuleModifier(isDarkSelected: isSelected))
    }
}

#Preview {
    ZStack {
        GlassBackground()
        VStack(spacing: 16) {
            Text("Translucent Glass Card")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .glassCard()

            Text("Opaque Legible Glass Row")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .opaqueGlassCard()
        }
        .padding(20)
    }
}
