import SwiftUI

enum WalletContentsStyle: Equatable {
    case total
    case cash
    case gcash
    case mayaSavings
    case custom(colorHex: String)
}

struct WalletCardItem: Identifiable, Equatable {
    let id: String
    let name: String
    let totalLabel: String
    let iconName: String
    let balance: Decimal
    let contentsStyle: WalletContentsStyle
}

struct WalletCardView: View {
    let item: WalletCardItem
    let isActive: Bool
    let isInitialLaunch: Bool
    let replayToken: Int
    @Binding var isBalanceHidden: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.paTrackAnimationsDisabled) private var animationsDisabled

    @State private var cardVisible: Bool = false
    @State private var itemRevealed: [Bool] = [false, false, false]
    @State private var displayedBalance: Decimal = .zero
    @State private var hasCompletedOpenAnimation: Bool = false

    private var skipAnimations: Bool {
        reduceMotion || animationsDisabled
    }

    private var headerTitle: String {
        item.contentsStyle == .total ? "Wallet" : item.name
    }

    private var formattedAmountParts: (whole: String, fraction: String) {
        let full = CurrencyFormatter.format(displayedBalance)
        if let dotIndex = full.lastIndex(of: ".") {
            let whole = String(full[..<dotIndex])
            let fraction = String(full[dotIndex...])
            return (whole, fraction)
        }
        return (full, "")
    }

    private var totalHeight: CGFloat { 252 }
    private var pocketHeight: CGFloat { 142 }

    var body: some View {
        let outerShape = RoundedRectangle(cornerRadius: 28, style: .continuous)

        ZStack(alignment: .bottom) {
            // 1. Dark wallet rear shell
            outerShape
                .fill(
                    LinearGradient(
                        colors: [AppTheme.walletBodyTop, AppTheme.walletBodyBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            // Centered subtle "Wallet" / account title at the top of the dark shell
            VStack {
                Text(headerTitle)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.62))
                    .padding(.top, 14)
                Spacer()
            }
            .allowsHitTesting(false)

            // 2. Pop-up fanned cards layer (extends behind frosted glass pocket so colors softly glow through)
            contentsLayer
                .frame(height: totalHeight - 24)
                .allowsHitTesting(false)

            // 3. Frosted translucent glass front pocket
            frostedGlassPocket
                .frame(height: pocketHeight)
                .padding(.horizontal, 4)
                .padding(.bottom, 4)
        }
        .frame(height: totalHeight)
        .clipShape(outerShape)
        .overlay(
            outerShape
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                .allowsHitTesting(false)
        )
        .padding(5)
        .background(
            RoundedRectangle(cornerRadius: 33, style: .continuous)
                .fill(AppTheme.walletOuterHalo.opacity(0.14))
        )
        .shadow(color: Color.black.opacity(0.18), radius: 20, x: 0, y: 10)
        .offset(y: cardVisible ? 0 : 28)
        .opacity(cardVisible ? 1 : 0)
        .task(id: "\(item.id)-\(isActive)-\(replayToken)-\(skipAnimations)") {
            await runAnimationSequence()
        }
        .onChange(of: item.balance) { _, newValue in
            if hasCompletedOpenAnimation || skipAnimations {
                displayedBalance = newValue
            }
        }
    }

    // MARK: - Pop-Up Fanned Cards Layer

    @ViewBuilder
    private var contentsLayer: some View {
        switch item.contentsStyle {
        case .total:
            // Cash, Maya, and GCash cards fan and pop up in sequence on app open
            ZStack(alignment: .top) {
                // 1. Back card: Cash (blue peso-bill card, tilted left)
                PesoBillCardView(tintStrength: 0.96, showsNumber: true, badgeText: "CASH")
                    .frame(height: 156)
                    .padding(.horizontal, 26)
                    .offset(y: itemRevealed[0] ? 16 : 112)
                    .rotationEffect(.degrees(itemRevealed[0] ? -6.5 : 0))
                    .opacity(itemRevealed[0] ? 1 : 0)

                // 2. Middle card: Maya Savings (emerald/mint card, tilted slightly right)
                WalletAccountCardView(
                    colors: [AppTheme.mayaCardBackTop, AppTheme.mayaCardFrontBottom],
                    title: "MAYA",
                    iconName: "building.columns.fill",
                    showsChip: false
                )
                .frame(height: 156)
                .padding(.horizontal, 18)
                .offset(y: itemRevealed[1] ? 36 : 120)
                .rotationEffect(.degrees(itemRevealed[1] ? 3.2 : 0))
                .opacity(itemRevealed[1] ? 1 : 0)

                // 3. Front card: GCash (electric blue card, level)
                WalletAccountCardView(
                    colors: [AppTheme.gcashCardBackTop, AppTheme.gcashCardFrontBottom],
                    title: "GCASH",
                    iconName: "iphone",
                    showsChip: true
                )
                .frame(height: 156)
                .padding(.horizontal, 12)
                .offset(y: itemRevealed[2] ? 58 : 128)
                .rotationEffect(.degrees(itemRevealed[2] ? -0.8 : 0))
                .opacity(itemRevealed[2] ? 1 : 0)
            }

        case .cash:
            ZStack(alignment: .top) {
                PesoBillCardView(tintStrength: 0.78, showsNumber: false, badgeText: nil)
                    .frame(height: 152)
                    .padding(.horizontal, 26)
                    .offset(y: itemRevealed[0] ? 18 : 112)
                    .rotationEffect(.degrees(itemRevealed[0] ? -6.0 : 0))
                    .opacity(itemRevealed[0] ? 1 : 0)

                PesoBillCardView(tintStrength: 0.90, showsNumber: false, badgeText: nil)
                    .frame(height: 152)
                    .padding(.horizontal, 20)
                    .offset(y: itemRevealed[1] ? 36 : 120)
                    .rotationEffect(.degrees(itemRevealed[1] ? 3.0 : 0))
                    .opacity(itemRevealed[1] ? 1 : 0)

                PesoBillCardView(tintStrength: 1.0, showsNumber: true, badgeText: "CASH")
                    .frame(height: 156)
                    .padding(.horizontal, 14)
                    .offset(y: itemRevealed[2] ? 54 : 128)
                    .rotationEffect(.degrees(itemRevealed[2] ? -1.2 : 0))
                    .opacity(itemRevealed[2] ? 1 : 0)
            }

        case .gcash:
            ZStack(alignment: .top) {
                WalletAccountCardView(
                    colors: [AppTheme.gcashCardBackTop, AppTheme.gcashCardBackBottom],
                    title: "WALLET",
                    iconName: "iphone",
                    showsChip: false
                )
                .frame(height: 154)
                .padding(.horizontal, 24)
                .offset(y: itemRevealed[0] ? 26 : 114)
                .rotationEffect(.degrees(itemRevealed[0] ? -4.5 : 0))
                .opacity(itemRevealed[0] ? 1 : 0)

                WalletAccountCardView(
                    colors: [AppTheme.gcashCardFrontTop, AppTheme.gcashCardFrontBottom],
                    title: "GCASH",
                    iconName: "iphone",
                    showsChip: true
                )
                .frame(height: 156)
                .padding(.horizontal, 14)
                .offset(y: itemRevealed[1] ? 52 : 126)
                .rotationEffect(.degrees(itemRevealed[1] ? 1.8 : 0))
                .opacity(itemRevealed[1] ? 1 : 0)
            }

        case .mayaSavings:
            ZStack(alignment: .top) {
                WalletAccountCardView(
                    colors: [AppTheme.mayaCardBackTop, AppTheme.mayaCardBackBottom],
                    title: "VAULT",
                    iconName: "building.columns.fill",
                    showsChip: false
                )
                .frame(height: 154)
                .padding(.horizontal, 24)
                .offset(y: itemRevealed[0] ? 26 : 114)
                .rotationEffect(.degrees(itemRevealed[0] ? -4.5 : 0))
                .opacity(itemRevealed[0] ? 1 : 0)

                WalletAccountCardView(
                    colors: [AppTheme.mayaCardFrontTop, AppTheme.mayaCardFrontBottom],
                    title: "MAYA",
                    iconName: "building.columns.fill",
                    showsChip: true
                )
                .frame(height: 156)
                .padding(.horizontal, 14)
                .offset(y: itemRevealed[1] ? 52 : 126)
                .rotationEffect(.degrees(itemRevealed[1] ? 1.8 : 0))
                .opacity(itemRevealed[1] ? 1 : 0)
            }

        case .custom(let colorHex):
            let base = AppTheme.color(forHex: colorHex)
            ZStack(alignment: .top) {
                WalletAccountCardView(
                    colors: [base.opacity(0.82), base],
                    title: "ACCOUNT",
                    iconName: item.iconName,
                    showsChip: false
                )
                .frame(height: 154)
                .padding(.horizontal, 24)
                .offset(y: itemRevealed[0] ? 26 : 114)
                .rotationEffect(.degrees(itemRevealed[0] ? -4.5 : 0))
                .opacity(itemRevealed[0] ? 1 : 0)

                WalletAccountCardView(
                    colors: [base, base.opacity(0.75)],
                    title: item.name.uppercased(),
                    iconName: item.iconName,
                    showsChip: true
                )
                .frame(height: 156)
                .padding(.horizontal, 14)
                .offset(y: itemRevealed[1] ? 52 : 126)
                .rotationEffect(.degrees(itemRevealed[1] ? 1.8 : 0))
                .opacity(itemRevealed[1] ? 1 : 0)
            }
        }
    }

    // MARK: - Frosted Translucent Glass Pocket

    private var frostedGlassPocket: some View {
        let pocketShape = RoundedRectangle(cornerRadius: 24, style: .continuous)

        return ZStack {
            // Frosted glass blur lets the colorful cards glow softly behind it
            pocketShape
                .fill(.ultraThinMaterial)

            // Smoky dark glass tint for strong white-text legibility
            pocketShape
                .fill(AppTheme.walletPocketSmokyTint.opacity(0.50))

            // Soft top specular glass sheen + subtle bottom depth vignette
            pocketShape
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.22),
                            Color.white.opacity(0.04),
                            Color.black.opacity(0.24)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            // Crisp frosted glass rim highlight
            pocketShape
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.48),
                            Color.white.opacity(0.16),
                            Color.white.opacity(0.08)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.1
                )

            // Centered Total Balance display (matching reference)
            VStack(spacing: 5) {
                Text(item.totalLabel)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.78))

                if isBalanceHidden {
                    Text(CurrencyFormatter.masked())
                        .font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .contentTransition(.numericText())
                } else {
                    let parts = formattedAmountParts
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text(parts.whole)
                            .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white)

                        if !parts.fraction.isEmpty {
                            Text(parts.fraction)
                                .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(Color.white.opacity(0.60))
                        }
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.58)
                    .contentTransition(.numericText())
                }
            }
            .padding(.horizontal, 28)

            // Eye toggle tucked cleanly in the top-right corner of the frosted pocket
            VStack {
                HStack {
                    Spacer()
                    Button {
                        Haptics.impactLight()
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isBalanceHidden.toggle()
                        }
                    } label: {
                        Image(systemName: isBalanceHidden ? "eye.slash.fill" : "eye.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.88))
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(Color.white.opacity(0.16)))
                    }
                    .buttonStyle(ScalePressButtonStyle(pressedScale: 0.9))
                    .accessibilityLabel(isBalanceHidden ? "Show balance" : "Hide balance")
                }
                Spacer()
            }
            .padding(12)
        }
        .shadow(color: Color.black.opacity(0.28), radius: 14, x: 0, y: -4)
    }

    // MARK: - Open & Swipe Pop-Up Animation Sequence

    @MainActor
    private func runAnimationSequence() async {
        if skipAnimations {
            cardVisible = true
            itemRevealed = [true, true, true]
            displayedBalance = item.balance
            hasCompletedOpenAnimation = true
            return
        }

        if !hasCompletedOpenAnimation && isInitialLaunch && isActive {
            // Full app-open sequence: wallet rises, Cash -> Maya -> GCash cards pop up one by one, balance counts up
            cardVisible = false
            itemRevealed = [false, false, false]
            displayedBalance = .zero

            withAnimation(.spring(response: 0.46, dampingFraction: 0.80)) {
                cardVisible = true
            }

            try? await Task.sleep(nanoseconds: 140_000_000)
            guard !Task.isCancelled else { return }

            for index in 0..<3 {
                withAnimation(.spring(response: 0.50, dampingFraction: 0.68)) {
                    itemRevealed[index] = true
                }
                if index < 2 {
                    try? await Task.sleep(nanoseconds: 90_000_000)
                    guard !Task.isCancelled else { return }
                }
            }

            await countUpBalance(to: item.balance)
            hasCompletedOpenAnimation = true
        } else if isActive {
            // Crisp swipe pop-up replay for this wallet's cards
            cardVisible = true
            displayedBalance = item.balance
            itemRevealed = [false, false, false]
            hasCompletedOpenAnimation = true

            try? await Task.sleep(nanoseconds: 35_000_000)
            guard !Task.isCancelled else { return }

            for index in 0..<3 {
                withAnimation(.spring(response: 0.38, dampingFraction: 0.72)) {
                    itemRevealed[index] = true
                }
                if index < 2 {
                    try? await Task.sleep(nanoseconds: 65_000_000)
                    guard !Task.isCancelled else { return }
                }
            }
        } else {
            cardVisible = true
            itemRevealed = [true, true, true]
            displayedBalance = item.balance
            hasCompletedOpenAnimation = true
        }
    }

    @MainActor
    private func countUpBalance(to target: Decimal) async {
        guard target != .zero else {
            displayedBalance = .zero
            return
        }

        let fractions: [Decimal] = [
            CurrencyFormatter.decimal(from: "0.15"),
            CurrencyFormatter.decimal(from: "0.34"),
            CurrencyFormatter.decimal(from: "0.55"),
            CurrencyFormatter.decimal(from: "0.74"),
            CurrencyFormatter.decimal(from: "0.88"),
            CurrencyFormatter.decimal(from: "0.96"),
            Decimal(1)
        ]

        for stepFraction in fractions {
            guard !Task.isCancelled else { return }
            let nextValue = CurrencyFormatter.rounded(target * stepFraction)
            withAnimation(.easeOut(duration: 0.08)) {
                displayedBalance = nextValue
            }
            try? await Task.sleep(nanoseconds: 55_000_000)
        }
        displayedBalance = target
    }
}

// MARK: - Drawn Blue Peso-Style Cash Card (No Portraits, No Brand Logos)

private struct PesoBillCardView: View {
    let tintStrength: Double
    let showsNumber: Bool
    let badgeText: String?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

        ZStack {
            shape
                .fill(
                    LinearGradient(
                        colors: [
                            AppTheme.billBlueLight.opacity(tintStrength),
                            AppTheme.billBlueMid.opacity(tintStrength),
                            AppTheme.billBlueDark.opacity(tintStrength)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height

                ZStack {
                    ForEach(0..<3, id: \.self) { ring in
                        let diameter = CGFloat(44 + ring * 22)
                        Circle()
                            .stroke(Color.white.opacity(0.26 - Double(ring) * 0.05), lineWidth: 1)
                            .frame(width: diameter, height: diameter)
                            .position(x: w * 0.72, y: h * 0.36)
                    }

                    Image(systemName: "sun.max.fill")
                        .font(.system(size: 24, weight: .light))
                        .foregroundStyle(AppTheme.billSun.opacity(0.58))
                        .position(x: w * 0.72, y: h * 0.34)
                }
            }
            .clipShape(shape)

            if showsNumber {
                HStack(alignment: .center) {
                    HStack(spacing: 6) {
                        Image(systemName: "banknote.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(AppTheme.billInk.opacity(0.82))
                        Text("1000")
                            .font(.system(size: 20, weight: .heavy, design: .rounded).monospacedDigit())
                            .foregroundStyle(AppTheme.billInk.opacity(0.88))
                    }

                    Spacer()

                    if let badgeText {
                        Text(badgeText)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .tracking(1.0)
                            .foregroundStyle(AppTheme.billInk.opacity(0.85))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.white.opacity(0.55)))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }

            shape
                .strokeBorder(Color.white.opacity(0.75), lineWidth: 1.2)
        }
        .shadow(color: Color.black.opacity(0.22), radius: 8, x: 0, y: 3)
    }
}

// MARK: - Drawn Generic Account Card (No Brand Logos)

private struct WalletAccountCardView: View {
    let colors: [Color]
    let title: String
    let iconName: String
    let showsChip: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

        ZStack {
            shape
                .fill(
                    LinearGradient(
                        colors: colors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Soft luminous highlight orb on the card
            GeometryReader { geo in
                Circle()
                    .fill(Color.white.opacity(0.22))
                    .frame(width: geo.size.width * 0.72, height: geo.size.width * 0.72)
                    .blur(radius: 16)
                    .position(x: geo.size.width * 0.82, y: geo.size.height * 0.14)
            }
            .clipShape(shape)

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: iconName)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                        Text(title)
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                            .tracking(0.8)
                            .foregroundStyle(.white)
                    }

                    Spacer()

                    if showsChip {
                        GenericEMVChipView()
                    }
                }

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)

            shape
                .strokeBorder(Color.white.opacity(0.65), lineWidth: 1.2)
        }
        .shadow(color: Color.black.opacity(0.22), radius: 8, x: 0, y: 3)
    }
}

private struct GenericEMVChipView: View {
    var body: some View {
        let chipShape = RoundedRectangle(cornerRadius: 5, style: .continuous)

        ZStack {
            chipShape
                .fill(
                    LinearGradient(
                        colors: [AppTheme.chipGoldLight, AppTheme.chipGoldDark.opacity(0.85)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Path { path in
                path.move(to: CGPoint(x: 10, y: 0))
                path.addLine(to: CGPoint(x: 10, y: 20))
                path.move(to: CGPoint(x: 20, y: 0))
                path.addLine(to: CGPoint(x: 20, y: 20))
                path.move(to: CGPoint(x: 0, y: 10))
                path.addLine(to: CGPoint(x: 30, y: 10))
            }
            .stroke(Color.black.opacity(0.25), lineWidth: 0.8)

            chipShape
                .strokeBorder(Color.white.opacity(0.55), lineWidth: 0.7)
        }
        .frame(width: 30, height: 20)
    }
}

#Preview("Frosted Glass Total Wallet") {
    ZStack {
        GlassBackground()
        WalletCardView(
            item: WalletCardItem(
                id: "total",
                name: "Total",
                totalLabel: "Total Balance",
                iconName: "wallet.pass.fill",
                balance: CurrencyFormatter.decimal(from: "4850.28"),
                contentsStyle: .total
            ),
            isActive: true,
            isInitialLaunch: true,
            replayToken: 0,
            isBalanceHidden: .constant(false)
        )
        .padding(.horizontal, 20)
    }
}
