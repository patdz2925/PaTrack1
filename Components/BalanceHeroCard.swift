import SwiftUI

struct BalanceHeroCard: View {
    let totalBalance: Decimal
    let accountCount: Int
    @Binding var isBalanceHidden: Bool

    private var accountSummaryLabel: String {
        let noun = accountCount == 1 ? "Account" : "Accounts"
        return "PHP · \(accountCount) \(noun)"
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Outer dark wallet shell
            RoundedRectangle(cornerRadius: AppTheme.heroCornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#262629"), AppTheme.darkSurface],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Upper inner card peeking above the pocket curve
            VStack(spacing: 0) {
                HStack(alignment: .center) {
                    HStack(spacing: 8) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(AppTheme.accent)
                                .frame(width: 26, height: 26)
                            Image(systemName: "pesosign")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                        }

                        Text("PaTrack")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                    }

                    Spacer()

                    Text(accountSummaryLabel)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.72))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.09))
                        )
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 54)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#3A3A3F"), Color(hex: "#2B2B30")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .padding(.horizontal, 12)
                .padding(.top, 12)

                Spacer(minLength: 0)
            }

            // Curved dark front wallet pocket
            WalletPocketShape()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#29292C"), AppTheme.darkSurface],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    WalletPocketShape()
                        .stroke(Color.white.opacity(0.09), lineWidth: 1)
                )
                .frame(height: 126)

            // Total Balance & visibility toggle
            VStack(alignment: .leading, spacing: 6) {
                Text("Total Balance")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.68))

                HStack(alignment: .center, spacing: 10) {
                    Text(isBalanceHidden ? CurrencyFormatter.masked() : CurrencyFormatter.format(totalBalance))
                        .font(.system(size: 30, weight: .bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .contentTransition(.numericText())

                    Button {
                        Haptics.impactLight()
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isBalanceHidden.toggle()
                        }
                    } label: {
                        Image(systemName: isBalanceHidden ? "eye.slash.fill" : "eye.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                            .frame(width: 32, height: 32)
                            .background(
                                Circle()
                                    .fill(Color.white.opacity(0.14))
                            )
                    }
                    .buttonStyle(ScalePressButtonStyle(pressedScale: 0.9))
                    .accessibilityLabel(isBalanceHidden ? "Show balance" : "Hide balance")

                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 22)
        }
        .frame(height: 196)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.heroCornerRadius, style: .continuous))
        .shadow(
            color: Color.black.opacity(0.16),
            radius: 20,
            x: 0,
            y: 10
        )
    }
}

private struct WalletPocketShape: Shape {
    func path(in rect: CGRect) -> Path {
        let width = rect.width
        let height = rect.height
        let notchDepth: CGFloat = 24
        let topShoulderY: CGFloat = 0

        var path = Path()
        path.move(to: CGPoint(x: 0, y: topShoulderY))
        path.addLine(to: CGPoint(x: width * 0.25, y: topShoulderY))

        path.addCurve(
            to: CGPoint(x: width * 0.50, y: notchDepth),
            control1: CGPoint(x: width * 0.34, y: topShoulderY),
            control2: CGPoint(x: width * 0.38, y: notchDepth)
        )

        path.addCurve(
            to: CGPoint(x: width * 0.75, y: topShoulderY),
            control1: CGPoint(x: width * 0.62, y: notchDepth),
            control2: CGPoint(x: width * 0.66, y: topShoulderY)
        )

        path.addLine(to: CGPoint(x: width, y: topShoulderY))
        path.addLine(to: CGPoint(x: width, y: height))
        path.addLine(to: CGPoint(x: 0, y: height))
        path.closeSubpath()

        return path
    }
}

#Preview {
    ZStack {
        AppTheme.background.ignoresSafeArea()
        BalanceHeroCard(
            totalBalance: CurrencyFormatter.decimal(from: "21434.75"),
            accountCount: 2,
            isBalanceHidden: .constant(false)
        )
        .padding(20)
    }
}
