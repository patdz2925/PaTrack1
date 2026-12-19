import SwiftUI

struct SurfaceCardModifier: ViewModifier {
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(AppTheme.cardBackground)
                    .shadow(
                        color: AppTheme.cardShadowColor,
                        radius: AppTheme.cardShadowRadius,
                        x: 0,
                        y: AppTheme.cardShadowY
                    )
            )
    }
}

extension View {
    func paTrackCardSurface(cornerRadius: CGFloat = AppTheme.cardCornerRadius) -> some View {
        modifier(SurfaceCardModifier(cornerRadius: cornerRadius))
    }

    func paTrackCard(
        cornerRadius: CGFloat = AppTheme.cardCornerRadius,
        padding: CGFloat = 16
    ) -> some View {
        self
            .padding(padding)
            .paTrackCardSurface(cornerRadius: cornerRadius)
    }
}

struct ScalePressButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

struct RoundIconButtonStyle: ButtonStyle {
    var size: CGFloat = 44
    var foregroundColor: Color = AppTheme.textPrimary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(foregroundColor)
            .frame(width: size, height: size)
            .background {
                ZStack {
                    Circle().fill(.ultraThinMaterial)
                    Circle().fill(Color.white.opacity(0.38))
                    Circle().fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.35), Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
                .shadow(
                    color: AppTheme.cardShadowColor,
                    radius: 12,
                    x: 0,
                    y: 4
                )
            }
            .overlay(
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.65), Color.white.opacity(0.12)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
                    .allowsHitTesting(false)
            )
            .scaleEffect(configuration.isPressed ? 0.93 : 1.0)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct RoundIconButton: View {
    let systemName: String
    let accessibilityLabel: String
    var badgeCount: Int = 0
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.impactLight()
            action()
        } label: {
            Image(systemName: systemName)
        }
        .buttonStyle(RoundIconButtonStyle())
        .overlay(alignment: .topTrailing) {
            if badgeCount > 0 {
                Text(badgeCount > 99 ? "99+" : "\(badgeCount)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, badgeCount > 9 ? 5 : 0)
                    .frame(minWidth: 18, minHeight: 18)
                    .background(
                        Capsule()
                            .fill(AppTheme.danger)
                    )
                    .offset(x: 2, y: -2)
                    .allowsHitTesting(false)
            }
        }
        .accessibilityLabel(accessibilityLabel)
    }
}
