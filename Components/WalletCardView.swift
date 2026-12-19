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

    private var formattedAmount: String {
        isBalanceHidden
            ? CurrencyFormatter.masked()
            : CurrencyFormatter.format(displayedBalance)
    }

    private var pocketTopOffset: CGFloat { 54 }
    private var totalHeight: CGFloat { 224 }

    var body: some View {
        ZStack(alignment: .bottom) {
            // 1. Dark leather rear body
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [AppTheme.leatherBackTop, AppTheme.leatherBackBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                )
                .frame(height: totalHeight - 28)

            // 2. Peeking bills & cards layer (clipped cleanly above wallet bottom)
            contentsLayer
                .frame(height: totalHeight - 10)
                .clipShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 0,
                        bottomLeadingRadius: 26,
                        bottomTrailingRadius: 26,
                        topTrailingRadius: 0,
                        style: .continuous
                    )
                )
                .allowsHitTesting(false)

            // 3. Stitched black leather front pocket
            frontLeatherPocket
                .frame(height: totalHeight - pocketTopOffset)
        }
        .frame(height: totalHeight)
        .shadow(color: Color.black.opacity(0.24), radius: 18, x: 0, y: 10)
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

    // MARK: - Contents Layer

    @ViewBuilder
    private var contentsLayer: some View {
        switch item.contentsStyle {
        case .cash:
            ZStack(alignment: .top) {
                PesoBillShapeView(tintStrength: 0.72, showsNumber: false)
                    .frame(height: 112)
                    .padding(.horizontal, 26)
                    .offset(y: itemRevealed[0] ? 6 : 64)
                    .rotationEffect(.degrees(itemRevealed[0] ? -5.0 : 0))
                    .opacity(itemRevealed[0] ? 1 : 0)

                PesoBillShapeView(tintStrength: 0.86, showsNumber: false)
                    .frame(height: 112)
                    .padding(.horizontal, 22)
                    .offset(y: itemRevealed[1] ? 14 : 68)
                    .rotationEffect(.degrees(itemRevealed[1] ? 2.8 : 0))
                    .opacity(itemRevealed[1] ? 1 : 0)

                PesoBillShapeView(tintStrength: 1.0, showsNumber: true)
                    .frame(height: 114)
                    .padding(.horizontal, 18)
                    .offset(y: itemRevealed[2] ? 22 : 72)
                    .rotationEffect(.degrees(itemRevealed[2] ? -1.5 : 0))
                    .opacity(itemRevealed[2] ? 1 : 0)
            }

        case .gcash:
            ZStack(alignment: .top) {
                GenericPaymentCardView(
                    colors: [AppTheme.peekCardDarkGrayTop, AppTheme.peekCardDarkGrayBottom],
                    tagLabel: "WALLET",
                    showsChip: false,
                    isLightCard: false
                )
                .frame(height: 112)
                .padding(.horizontal, 26)
                .offset(y: itemRevealed[0] ? 10 : 66)
                .rotationEffect(.degrees(itemRevealed[0] ? -4.2 : 0))
                .opacity(itemRevealed[0] ? 1 : 0)

                GenericPaymentCardView(
                    colors: [AppTheme.peekCardWhiteTop, AppTheme.peekCardWhiteBottom],
                    tagLabel: "E-WALLET",
                    showsChip: true,
                    isLightCard: true
                )
                .frame(height: 114)
                .padding(.horizontal, 18)
                .offset(y: itemRevealed[1] ? 22 : 72)
                .rotationEffect(.degrees(itemRevealed[1] ? 2.4 : 0))
                .opacity(itemRevealed[1] ? 1 : 0)
            }

        case .mayaSavings:
            ZStack(alignment: .top) {
                GenericPaymentCardView(
                    colors: [AppTheme.peekCardGrayTop, AppTheme.peekCardGrayBottom],
                    tagLabel: "VAULT",
                    showsChip: false,
                    isLightCard: true
                )
                .frame(height: 112)
                .padding(.horizontal, 26)
                .offset(y: itemRevealed[0] ? 10 : 66)
                .rotationEffect(.degrees(itemRevealed[0] ? -4.0 : 0))
                .opacity(itemRevealed[0] ? 1 : 0)

                GenericPaymentCardView(
                    colors: [AppTheme.peekCardWhiteTop, AppTheme.peekCardWhiteBottom],
                    tagLabel: "SAVINGS",
                    showsChip: true,
                    isLightCard: true
                )
                .frame(height: 114)
                .padding(.horizontal, 18)
                .offset(y: itemRevealed[1] ? 22 : 72)
                .rotationEffect(.degrees(itemRevealed[1] ? 2.4 : 0))
                .opacity(itemRevealed[1] ? 1 : 0)
            }

        case .total:
            ZStack(alignment: .top) {
                PesoBillShapeView(tintStrength: 0.96, showsNumber: true)
                    .frame(height: 112)
                    .padding(.horizontal, 24)
                    .offset(y: itemRevealed[0] ? 8 : 66)
                    .rotationEffect(.degrees(itemRevealed[0] ? -5.0 : 0))
                    .opacity(itemRevealed[0] ? 1 : 0)

                GenericPaymentCardView(
                    colors: [AppTheme.peekCardGrayTop, AppTheme.peekCardGrayBottom],
                    tagLabel: "SAVINGS",
                    showsChip: false,
                    isLightCard: true
                )
                .frame(height: 112)
                .padding(.horizontal, 22)
                .offset(y: itemRevealed[1] ? 16 : 70)
                .rotationEffect(.degrees(itemRevealed[1] ? 0.5 : 0))
                .opacity(itemRevealed[1] ? 1 : 0)

                GenericPaymentCardView(
                    colors: [AppTheme.peekCardWhiteTop, AppTheme.peekCardWhiteBottom],
                    tagLabel: "WALLET",
                    showsChip: true,
                    isLightCard: true
                )
                .frame(height: 114)
                .padding(.horizontal, 18)
                .offset(y: itemRevealed[2] ? 24 : 74)
                .rotationEffect(.degrees(itemRevealed[2] ? 3.8 : 0))
                .opacity(itemRevealed[2] ? 1 : 0)
            }

        case .custom:
            ZStack(alignment: .top) {
                GenericPaymentCardView(
                    colors: [AppTheme.peekCardDarkGrayTop, AppTheme.peekCardDarkGrayBottom],
                    tagLabel: "ACCOUNT",
                    showsChip: false,
                    isLightCard: false
                )
                .frame(height: 112)
                .padding(.horizontal, 26)
                .offset(y: itemRevealed[0] ? 10 : 66)
                .rotationEffect(.degrees(itemRevealed[0] ? -4.0 : 0))
                .opacity(itemRevealed[0] ? 1 : 0)

                GenericPaymentCardView(
                    colors: [AppTheme.peekCardWhiteTop, AppTheme.peekCardWhiteBottom],
                    tagLabel: "WALLET",
                    showsChip: true,
                    isLightCard: true
                )
                .frame(height: 114)
                .padding(.horizontal, 18)
                .offset(y: itemRevealed[1] ? 22 : 72)
                .rotationEffect(.degrees(itemRevealed[1] ? 2.4 : 0))
                .opacity(itemRevealed[1] ? 1 : 0)
            }
        }
    }

    // MARK: - Stitched Black Leather Pocket

    private var frontLeatherPocket: some View {
        let pocketShape = StitchedLeatherPocketShape(cornerRadius: 26, dipDepth: 28)
        let stitchedShape = pocketShape.inset(by: 9)

        return ZStack {
            // Base matte leather gradient
            pocketShape
                .fill(
                    LinearGradient(
                        colors: [
                            AppTheme.leatherFrontTop,
                            AppTheme.leatherFrontMid,
                            AppTheme.leatherFrontBottom
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Subtle tactile leather highlight & sheen
            pocketShape
                .fill(
                    RadialGradient(
                        colors: [
                            Color.white.opacity(0.08),
                            Color.clear
                        ],
                        center: .topLeading,
                        startRadius: 10,
                        endRadius: 220
                    )
                )

            // Lightweight deterministic leather micro-grain overlay
            LeatherGrainOverlay()
                .clipShape(pocketShape)
                .allowsHitTesting(false)

            // Outer beveled edge rim highlight
            pocketShape
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.16),
                            Color.white.opacity(0.04)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )

            // Recessed stitch groove
            stitchedShape
                .stroke(
                    Color.black.opacity(0.62),
                    style: StrokeStyle(lineWidth: 2.0, lineCap: .round, dash: [5.5, 5.5])
                )
                .offset(y: 1)

            // Dashed leather stitching thread (gray)
            stitchedShape
                .stroke(
                    AppTheme.leatherStitch.opacity(0.65),
                    style: StrokeStyle(lineWidth: 1.35, lineCap: .round, dash: [5.5, 5.5])
                )

            // Pocket text & eye toggle
            VStack(alignment: .leading, spacing: 0) {
                // Top row: icon + account name (left), amount (right)
                HStack(alignment: .center, spacing: 8) {
                    HStack(spacing: 7) {
                        Image(systemName: item.iconName)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.92))

                        Text(item.name)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }

                    Spacer(minLength: 10)

                    Text(formattedAmount)
                        .font(.system(size: 14, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .contentTransition(.numericText())
                }
                .padding(.top, 20)

                Spacer(minLength: 10)

                // Bottom-left: small "Total X" label + large balance + eye toggle
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.totalLabel)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.58))

                    HStack(alignment: .center, spacing: 10) {
                        Text(formattedAmount)
                            .font(.system(size: 27, weight: .bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.62)
                            .contentTransition(.numericText())

                        Button {
                            Haptics.impactLight()
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isBalanceHidden.toggle()
                            }
                        } label: {
                            Image(systemName: isBalanceHidden ? "eye.slash.fill" : "eye.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.9))
                                .frame(width: 30, height: 30)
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
                .padding(.bottom, 20)
            }
            .padding(.horizontal, 22)
        }
    }

    // MARK: - Open & Swipe Animation Sequence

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
            // Full launch open sequence: wallet rises, contents stagger out, balance counts up
            cardVisible = false
            itemRevealed = [false, false, false]
            displayedBalance = .zero

            withAnimation(.spring(response: 0.48, dampingFraction: 0.80)) {
                cardVisible = true
            }

            try? await Task.sleep(nanoseconds: 150_000_000)
            guard !Task.isCancelled else { return }

            for index in 0..<3 {
                withAnimation(.spring(response: 0.46, dampingFraction: 0.74)) {
                    itemRevealed[index] = true
                }
                if index < 2 {
                    try? await Task.sleep(nanoseconds: 80_000_000)
                    guard !Task.isCancelled else { return }
                }
            }

            await countUpBalance(to: item.balance)
            hasCompletedOpenAnimation = true
        } else if isActive {
            // Shorter swipe replay for this wallet's contents
            cardVisible = true
            displayedBalance = item.balance
            itemRevealed = [false, false, false]
            hasCompletedOpenAnimation = true

            try? await Task.sleep(nanoseconds: 40_000_000)
            guard !Task.isCancelled else { return }

            for index in 0..<3 {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                    itemRevealed[index] = true
                }
                if index < 2 {
                    try? await Task.sleep(nanoseconds: 55_000_000)
                    guard !Task.isCancelled else { return }
                }
            }
        } else {
            // Non-active page stays settled so swiping into it never looks blank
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

        // Pure Decimal eased steps (no Double money arithmetic)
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

// MARK: - Stitched Leather Pocket Shape

struct StitchedLeatherPocketShape: InsettableShape {
    var cornerRadius: CGFloat = 26
    var dipDepth: CGFloat = 28
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> StitchedLeatherPocketShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let insetRect = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let w = insetRect.width
        let h = insetRect.height
        guard w > 10, h > 10 else { return Path() }

        let minX = insetRect.minX
        let maxX = insetRect.maxX
        let minY = insetRect.minY
        let maxY = insetRect.maxY

        let r = min(max(4, cornerRadius - insetAmount), min(w * 0.25, h * 0.45))
        let topCornerR = min(r, 22)
        let shoulderStart = minX + w * 0.28
        let shoulderEnd = minX + w * 0.72
        let centerX = insetRect.midX
        let dipY = minY + min(dipDepth, h * 0.35)

        var path = Path()
        path.move(to: CGPoint(x: minX + topCornerR, y: minY))
        path.addLine(to: CGPoint(x: shoulderStart, y: minY))

        // Smooth left-to-center curved dip
        path.addCurve(
            to: CGPoint(x: centerX, y: dipY),
            control1: CGPoint(x: shoulderStart + w * 0.09, y: minY),
            control2: CGPoint(x: centerX - w * 0.11, y: dipY)
        )

        // Smooth center-to-right rise
        path.addCurve(
            to: CGPoint(x: shoulderEnd, y: minY),
            control1: CGPoint(x: centerX + w * 0.11, y: dipY),
            control2: CGPoint(x: shoulderEnd - w * 0.09, y: minY)
        )

        // Top-right corner
        path.addLine(to: CGPoint(x: maxX - topCornerR, y: minY))
        path.addQuadCurve(
            to: CGPoint(x: maxX, y: minY + topCornerR),
            control: CGPoint(x: maxX, y: minY)
        )

        // Right edge & bottom-right corner
        path.addLine(to: CGPoint(x: maxX, y: maxY - r))
        path.addQuadCurve(
            to: CGPoint(x: maxX - r, y: maxY),
            control: CGPoint(x: maxX, y: maxY)
        )

        // Bottom edge & bottom-left corner
        path.addLine(to: CGPoint(x: minX + r, y: maxY))
        path.addQuadCurve(
            to: CGPoint(x: minX, y: maxY - r),
            control: CGPoint(x: minX, y: maxY)
        )

        // Left edge & top-left corner
        path.addLine(to: CGPoint(x: minX, y: minY + topCornerR))
        path.addQuadCurve(
            to: CGPoint(x: minX + topCornerR, y: minY),
            control: CGPoint(x: minX, y: minY)
        )

        path.closeSubpath()
        return path
    }
}

// MARK: - Lightweight Leather Micro-Grain Overlay

private struct LeatherGrainOverlay: View {
    var body: some View {
        Canvas { context, size in
            let columns = 18
            let rows = 8
            guard size.width > 0, size.height > 0 else { return }
            let cellW = size.width / CGFloat(columns)
            let cellH = size.height / CGFloat(rows)

            for row in 0..<rows {
                for col in 0..<columns {
                    let seed = (row * 31 + col * 17) % 13
                    let dx = CGFloat(seed % 5) * 1.4
                    let dy = CGFloat((seed / 3) % 4) * 1.3
                    let x = CGFloat(col) * cellW + dx
                    let y = CGFloat(row) * cellH + dy
                    let dotSize: CGFloat = seed % 2 == 0 ? 1.8 : 1.2
                    let opacity: Double = seed % 3 == 0 ? 0.045 : 0.025

                    let rect = CGRect(x: x, y: y, width: dotSize, height: dotSize)
                    context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(opacity)))
                }
            }
        }
    }
}

// MARK: - Drawn Blue Peso-Style Bill (No Portraits, No Brand Logos)

private struct PesoBillShapeView: View {
    let tintStrength: Double
    let showsNumber: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        ZStack {
            shape
                .fill(
                    LinearGradient(
                        colors: [
                            AppTheme.billBlueGrayLight.opacity(tintStrength),
                            AppTheme.billBlueGrayMid.opacity(tintStrength),
                            AppTheme.billBlueGrayDark.opacity(tintStrength)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Subtle geometric security guilloché arcs & stylized sun motif (no portraits)
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height

                ZStack {
                    // Concentric ornamental rings in center-right
                    ForEach(0..<4, id: \.self) { ring in
                        let diameter = CGFloat(42 + ring * 20)
                        Circle()
                            .stroke(Color.white.opacity(0.24 - Double(ring) * 0.04), lineWidth: 1)
                            .frame(width: diameter, height: diameter)
                            .position(x: w * 0.64, y: h * 0.48)
                    }

                    // Stylized geometric 8-point sun-ray emblem
                    Image(systemName: "sun.max.fill")
                        .font(.system(size: 26, weight: .light))
                        .foregroundStyle(Color.white.opacity(0.45))
                        .position(x: w * 0.64, y: h * 0.44)

                    // Subtle diagonal security band
                    Rectangle()
                        .fill(Color.white.opacity(0.14))
                        .frame(width: 24, height: h * 1.8)
                        .rotationEffect(.degrees(18))
                        .position(x: w * 0.46, y: h * 0.5)
                }
            }
            .clipShape(shape)

            // Large "1000" denomination text & subtle border
            if showsNumber {
                HStack(alignment: .top) {
                    Text("1000")
                        .font(.system(size: 28, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(AppTheme.billInk.opacity(0.88))
                        .padding(.leading, 16)
                        .padding(.top, 10)

                    Spacer()

                    Text("₱")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppTheme.billInk.opacity(0.55))
                        .padding(.trailing, 16)
                        .padding(.top, 12)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }

            shape
                .strokeBorder(Color.white.opacity(0.68), lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.18), radius: 5, x: 0, y: 2)
    }
}

// MARK: - Drawn Generic E-Wallet / Savings Card (No Brand Logos)

private struct GenericPaymentCardView: View {
    let colors: [Color]
    let tagLabel: String
    let showsChip: Bool
    var isLightCard: Bool = true

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)

        ZStack {
            shape
                .fill(
                    LinearGradient(
                        colors: colors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Subtle geometric curved sheen
            GeometryReader { geo in
                Circle()
                    .fill(Color.white.opacity(isLightCard ? 0.35 : 0.12))
                    .frame(width: geo.size.width * 0.65, height: geo.size.width * 0.65)
                    .position(x: geo.size.width * 0.85, y: geo.size.height * 0.12)
            }
            .clipShape(shape)

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center) {
                    if showsChip {
                        GenericEMVChipView()
                    }

                    Spacer()

                    Text(tagLabel)
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(isLightCard ? AppTheme.textSecondary : Color.white.opacity(0.85))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(isLightCard ? Color.black.opacity(0.06) : Color.white.opacity(0.16))
                        )
                }

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)

            shape
                .strokeBorder(isLightCard ? AppTheme.hairline : Color.white.opacity(0.28), lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.18), radius: 5, x: 0, y: 2)
    }
}

private struct GenericEMVChipView: View {
    var body: some View {
        let chipShape = RoundedRectangle(cornerRadius: 5, style: .continuous)

        ZStack {
            chipShape
                .fill(
                    LinearGradient(
                        colors: [AppTheme.peekCardChipLight, AppTheme.peekCardChipDark],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Path { path in
                path.move(to: CGPoint(x: 11, y: 0))
                path.addLine(to: CGPoint(x: 11, y: 22))
                path.move(to: CGPoint(x: 21, y: 0))
                path.addLine(to: CGPoint(x: 21, y: 22))
                path.move(to: CGPoint(x: 0, y: 11))
                path.addLine(to: CGPoint(x: 32, y: 11))
            }
            .stroke(Color.black.opacity(0.25), lineWidth: 0.8)

            chipShape
                .strokeBorder(Color.white.opacity(0.55), lineWidth: 0.7)
        }
        .frame(width: 32, height: 22)
    }
}

#Preview("Cash Leather Wallet") {
    ZStack {
        GlassBackground()
        WalletCardView(
            item: WalletCardItem(
                id: "cash",
                name: "Cash",
                totalLabel: "Total Cash",
                iconName: "banknote.fill",
                balance: CurrencyFormatter.decimal(from: "4254.50"),
                contentsStyle: .cash
            ),
            isActive: true,
            isInitialLaunch: true,
            replayToken: 0,
            isBalanceHidden: .constant(false)
        )
        .padding(.horizontal, 20)
    }
}
