import SwiftUI

/// Static ambient pastel background used behind main screens and sheets.
/// Blobs are fixed (non-animated) so scrolling stays smooth at 60fps.
struct GlassBackground: View {
    var body: some View {
        ZStack {
            AppTheme.background

            GeometryReader { geometry in
                let width = geometry.size.width
                let height = geometry.size.height

                ZStack {
                    // Soft sky blue (top-left)
                    Circle()
                        .fill(Color(hex: "#2F7DE1").opacity(0.20))
                        .frame(width: width * 0.92, height: width * 0.92)
                        .blur(radius: 80)
                        .position(x: width * 0.14, y: height * 0.10)

                    // Soft mint green (upper-right)
                    Circle()
                        .fill(Color(hex: "#10B981").opacity(0.18))
                        .frame(width: width * 0.82, height: width * 0.82)
                        .blur(radius: 82)
                        .position(x: width * 0.90, y: height * 0.28)

                    // Soft lavender purple (mid-left)
                    Circle()
                        .fill(Color(hex: "#8B5CF6").opacity(0.17))
                        .frame(width: width * 0.88, height: width * 0.88)
                        .blur(radius: 88)
                        .position(x: width * 0.12, y: height * 0.62)

                    // Subtle warm peach (bottom-right)
                    Circle()
                        .fill(Color(hex: "#FB923C").opacity(0.16))
                        .frame(width: width * 0.80, height: width * 0.80)
                        .blur(radius: 84)
                        .position(x: width * 0.86, y: height * 0.88)
                }
                .frame(width: width, height: height)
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
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.60),
                                Color.white.opacity(0.24),
                                Color.white.opacity(0.04)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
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
                        .fill(AppTheme.darkSurface)
                        .shadow(color: Color.black.opacity(0.14), radius: 8, x: 0, y: 3)
                )
        } else {
            content
                .background {
                    ZStack {
                        Capsule().fill(.ultraThinMaterial)
                        Capsule().fill(Color.white.opacity(0.38))
                    }
                    .shadow(color: AppTheme.cardShadowColor, radius: 6, x: 0, y: 2)
                }
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.58), Color.white.opacity(0.12)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.8
                        )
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
