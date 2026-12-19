import SwiftUI

// MARK: - Slide Theme Palettes

struct RecapSlidePalette {
    let baseDark: Color
    let primaryAccent: Color
    let secondaryAccent: Color
    let tertiaryAccent: Color
    let wipeColor: Color

    static func palette(for slide: RecapSlideKind) -> RecapSlidePalette {
        switch slide {
        case .intro:
            return RecapSlidePalette(
                baseDark: Color(hex: "#0E0E0E"),
                primaryAccent: Color(hex: "#4C9BFF"),
                secondaryAccent: Color(hex: "#1D4ED8"),
                tertiaryAccent: Color(hex: "#06B6D4"),
                wipeColor: Color(hex: "#4C9BFF")
            )
        case .totalSpent:
            return RecapSlidePalette(
                baseDark: Color(hex: "#0E0E0E"),
                primaryAccent: Color(hex: "#FF5C8A"),
                secondaryAccent: Color(hex: "#FF8A3D"),
                tertiaryAccent: Color(hex: "#4C9BFF"),
                wipeColor: Color(hex: "#FF5C8A")
            )
        case .topCategory:
            return RecapSlidePalette(
                baseDark: Color(hex: "#0E0E0E"),
                primaryAccent: Color(hex: "#8B5CF6"),
                secondaryAccent: Color(hex: "#4C9BFF"),
                tertiaryAccent: Color(hex: "#EC4899"),
                wipeColor: Color(hex: "#8B5CF6")
            )
        case .biggestPurchase:
            return RecapSlidePalette(
                baseDark: Color(hex: "#0E0E0E"),
                primaryAccent: Color(hex: "#F59E0B"),
                secondaryAccent: Color(hex: "#EF4444"),
                tertiaryAccent: Color(hex: "#7C3AED"),
                wipeColor: Color(hex: "#F59E0B")
            )
        case .busiestDay:
            return RecapSlidePalette(
                baseDark: Color(hex: "#0E0E0E"),
                primaryAccent: Color(hex: "#10B981"),
                secondaryAccent: Color(hex: "#0EA5E9"),
                tertiaryAccent: Color(hex: "#4C9BFF"),
                wipeColor: Color(hex: "#10B981")
            )
        case .moneyFlow:
            return RecapSlidePalette(
                baseDark: Color(hex: "#0E0E0E"),
                primaryAccent: Color(hex: "#22C55E"),
                secondaryAccent: Color(hex: "#4C9BFF"),
                tertiaryAccent: Color(hex: "#06B6D4"),
                wipeColor: Color(hex: "#22C55E")
            )
        case .loggingStreak:
            return RecapSlidePalette(
                baseDark: Color(hex: "#0E0E0E"),
                primaryAccent: Color(hex: "#F97316"),
                secondaryAccent: Color(hex: "#FACC15"),
                tertiaryAccent: Color(hex: "#EC4899"),
                wipeColor: Color(hex: "#F97316")
            )
        case .share:
            return RecapSlidePalette(
                baseDark: Color(hex: "#0E0E0E"),
                primaryAccent: Color(hex: "#4C9BFF"),
                secondaryAccent: Color(hex: "#6366F1"),
                tertiaryAccent: Color(hex: "#14B8A6"),
                wipeColor: Color(hex: "#4C9BFF")
            )
        }
    }
}

// MARK: - Animated MeshGradient Background (iOS 18)

struct RecapAnimatedBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.paTrackAnimationsDisabled) private var animationsDisabled

    let palette: RecapSlidePalette
    let isActive: Bool
    let isPaused: Bool

    private var shouldAnimate: Bool {
        isActive && !isPaused && !reduceMotion && !animationsDisabled
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !shouldAnimate)) { timeline in
            let t = shouldAnimate ? timeline.date.timeIntervalSinceReferenceDate : 0.0
            meshLayer(time: t)
        }
        .ignoresSafeArea()
    }

    private func meshLayer(time: Double) -> some View {
        let dx1 = Float(sin(time * 0.65) * 0.14)
        let dy1 = Float(cos(time * 0.55) * 0.12)
        let dx2 = Float(cos(time * 0.50) * 0.16)
        let dy2 = Float(sin(time * 0.70) * 0.14)

        let points: [SIMD2<Float>] = [
            SIMD2<Float>(0.0, 0.0),
            SIMD2<Float>(0.5 + dx1 * 0.5, 0.0),
            SIMD2<Float>(1.0, 0.0),

            SIMD2<Float>(0.0, 0.5 + dy1 * 0.5),
            SIMD2<Float>(0.5 + dx1, 0.48 + dy2),
            SIMD2<Float>(1.0, 0.52 - dy1 * 0.5),

            SIMD2<Float>(0.0, 1.0),
            SIMD2<Float>(0.5 + dx2 * 0.5, 1.0),
            SIMD2<Float>(1.0, 1.0)
        ]

        let colors: [Color] = [
            palette.baseDark,
            palette.primaryAccent.opacity(0.65),
            palette.baseDark,

            palette.secondaryAccent.opacity(0.42),
            palette.primaryAccent.opacity(0.50),
            palette.tertiaryAccent.opacity(0.45),

            palette.baseDark,
            palette.secondaryAccent.opacity(0.35),
            palette.baseDark
        ]

        return MeshGradient(
            width: 3,
            height: 3,
            points: points,
            colors: colors
        )
        .drawingGroup()
    }
}

// MARK: - Rising Trail App Logo (Pure SwiftUI, ImageRenderer-safe)

struct RecapAppLogoBadge: View {
    var size: CGFloat = 68

    var body: some View {
        let cornerRadius = size * 0.225
        let dotSize = size * 0.22
        let strokeWidth = size * 0.125

        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color(hex: "#0E0E0E"))

            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: max(1, size * 0.02))

            // Rising Trail ascending curve
            Path { path in
                let w = size
                let h = size
                path.move(to: CGPoint(x: w * 0.24, y: h * 0.76))
                path.addCurve(
                    to: CGPoint(x: w * 0.73, y: h * 0.28),
                    control1: CGPoint(x: w * 0.46, y: h * 0.72),
                    control2: CGPoint(x: w * 0.52, y: h * 0.44)
                )
            }
            .stroke(
                Color.white,
                style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round)
            )

            Circle()
                .fill(Color(hex: "#4C9BFF"))
                .frame(width: dotSize, height: dotSize)
                .position(x: size * 0.73, y: size * 0.28)
        }
        .frame(width: size, height: size)
        .shadow(color: Color.black.opacity(0.35), radius: size * 0.14, x: 0, y: size * 0.08)
    }
}

// MARK: - Odometer Decimal Count-Up

struct RecapOdometerAmount: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.paTrackAnimationsDisabled) private var animationsDisabled

    let amount: Decimal
    let triggerID: String
    var fontSize: CGFloat = 52
    var textColor: Color = .white
    var delay: Double = 0.22

    @State private var displayedAmount: Decimal = .zero
    @State private var scale: CGFloat = 1.0

    private var skipAnimation: Bool {
        reduceMotion || animationsDisabled
    }

    var body: some View {
        Text(CurrencyFormatter.format(displayedAmount))
            .font(.system(size: fontSize, weight: .black, design: .rounded).monospacedDigit())
            .foregroundStyle(textColor)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .contentTransition(.numericText())
            .scaleEffect(scale)
            .task(id: triggerID) {
                if skipAnimation || amount <= .zero {
                    displayedAmount = amount
                    scale = 1.0
                    return
                }

                displayedAmount = .zero
                scale = 0.84

                let delayNs = UInt64(max(0, delay) * 1_000_000_000)
                if delayNs > 0 {
                    try? await Task.sleep(nanoseconds: delayNs)
                }
                guard !Task.isCancelled else { return }

                withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) {
                    scale = 1.0
                }

                let steps = 22
                let stepDelayNs: UInt64 = 42_000_000 // ~0.92s total count-up
                for step in 1...steps {
                    guard !Task.isCancelled else { return }
                    let linear = Double(step) / Double(steps)
                    let eased = 1.0 - pow(1.0 - linear, 3.0)
                    let fractionDecimal = Decimal(string: String(format: "%.4f", eased), locale: Locale(identifier: "en_US_POSIX")) ?? Decimal(1)
                    let nextValue = (step == steps)
                        ? amount
                        : CurrencyFormatter.rounded(amount * fractionDecimal)

                    withAnimation(.linear(duration: 0.04)) {
                        displayedAmount = nextValue
                    }

                    if step < steps {
                        try? await Task.sleep(nanoseconds: stepDelayNs)
                    }
                }

                guard !Task.isCancelled else { return }
                // Overshoot bounce on settle
                withAnimation(.spring(response: 0.24, dampingFraction: 0.48)) {
                    scale = 1.07
                }
                try? await Task.sleep(nanoseconds: 140_000_000)
                guard !Task.isCancelled else { return }
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    scale = 1.0
                }
            }
    }
}

// MARK: - Huge Heavy "Slam" Word

struct RecapSlamWord: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.paTrackAnimationsDisabled) private var animationsDisabled

    let text: String
    let triggerID: String
    var fontSize: CGFloat = 54
    var color: Color = .white
    var delay: Double = 0.08

    @State private var isRevealed: Bool = false

    private var skipAnimation: Bool {
        reduceMotion || animationsDisabled
    }

    var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: .black, design: .rounded))
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.55)
            .scaleEffect(skipAnimation || isRevealed ? 1.0 : 1.5)
            .opacity(skipAnimation || isRevealed ? 1.0 : 0.0)
            .blur(radius: skipAnimation || isRevealed ? 0 : 8)
            .task(id: triggerID) {
                if skipAnimation {
                    isRevealed = true
                    return
                }
                isRevealed = false
                let delayNs = UInt64(max(0, delay) * 1_000_000_000)
                if delayNs > 0 {
                    try? await Task.sleep(nanoseconds: delayNs)
                }
                guard !Task.isCancelled else { return }
                withAnimation(.spring(response: 0.40, dampingFraction: 0.62)) {
                    isRevealed = true
                }
            }
    }
}

// MARK: - Staggered Word-by-Word Kinetic Text

struct RecapStaggeredText: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.paTrackAnimationsDisabled) private var animationsDisabled

    let text: String
    let triggerID: String
    var fontSize: CGFloat = 20
    var weight: Font.Weight = .semibold
    var color: Color = Color.white.opacity(0.92)
    var baseDelay: Double = 0.30

    @State private var revealedCount: Int = 0

    private var words: [String] {
        text.split(separator: " ").map(String.init)
    }

    private var skipAnimation: Bool {
        reduceMotion || animationsDisabled
    }

    var body: some View {
        RecapCenteredWordFlow(spacing: 6, lineSpacing: 5) {
            ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                let shown = skipAnimation || index < revealedCount
                Text(word)
                    .font(.system(size: fontSize, weight: weight, design: .rounded))
                    .foregroundStyle(color)
                    .opacity(shown ? 1.0 : 0.0)
                    .offset(y: shown ? 0 : 14)
                    .blur(radius: shown ? 0 : 5)
                    .animation(.spring(response: 0.38, dampingFraction: 0.78), value: shown)
            }
        }
        .task(id: triggerID) {
            let total = words.count
            if skipAnimation {
                revealedCount = total
                return
            }
            revealedCount = 0
            let startNs = UInt64(max(0, baseDelay) * 1_000_000_000)
            if startNs > 0 {
                try? await Task.sleep(nanoseconds: startNs)
            }
            for step in 1...max(1, total) {
                guard !Task.isCancelled else { return }
                revealedCount = step
                try? await Task.sleep(nanoseconds: 55_000_000)
            }
        }
    }
}

private struct RecapCenteredWordFlow: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 320
        let lines = computeLines(maxWidth: maxWidth, subviews: subviews)
        let totalHeight = lines.reduce(CGFloat(0)) { $0 + $1.height }
            + CGFloat(max(0, lines.count - 1)) * lineSpacing
        let usedWidth = lines.map(\.width).max() ?? 0
        return CGSize(width: min(maxWidth, usedWidth), height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let lines = computeLines(maxWidth: bounds.width, subviews: subviews)
        var y = bounds.minY
        for line in lines {
            var x = bounds.minX + max(0, (bounds.width - line.width) / 2)
            for item in line.items {
                item.subview.place(
                    at: CGPoint(x: x, y: y + (line.height - item.size.height) / 2),
                    proposal: ProposedViewSize(item.size)
                )
                x += item.size.width + spacing
            }
            y += line.height + lineSpacing
        }
    }

    private struct LineItem {
        let subview: LayoutSubview
        let size: CGSize
    }

    private struct Line {
        var items: [LineItem] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func computeLines(maxWidth: CGFloat, subviews: Subviews) -> [Line] {
        var lines: [Line] = []
        var current = Line()

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let candidateWidth = current.items.isEmpty ? size.width : current.width + spacing + size.width
            if !current.items.isEmpty && candidateWidth > maxWidth {
                lines.append(current)
                current = Line(items: [LineItem(subview: subview, size: size)], width: size.width, height: size.height)
            } else {
                current.items.append(LineItem(subview: subview, size: size))
                current.width = candidateWidth
                current.height = max(current.height, size.height)
            }
        }
        if !current.items.isEmpty {
            lines.append(current)
        }
        return lines
    }
}

// MARK: - PhaseAnimator Hero Element Motion

enum RecapHeroMotionStyle {
    case bounce
    case wobble
    case coinFlip
}

struct RecapHeroMotion<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.paTrackAnimationsDisabled) private var animationsDisabled

    let style: RecapHeroMotionStyle
    let isActive: Bool
    @ViewBuilder let content: () -> Content

    private enum Phase: CaseIterable {
        case rest
        case peak
        case settle
    }

    private var shouldAnimate: Bool {
        isActive && !reduceMotion && !animationsDisabled
    }

    var body: some View {
        if shouldAnimate {
            PhaseAnimator(Phase.allCases) { phase in
                applyTransform(to: content(), for: phase)
            } animation: { phase in
                switch phase {
                case .rest:
                    return .easeInOut(duration: 0.75)
                case .peak:
                    return .spring(response: 0.55, dampingFraction: 0.55)
                case .settle:
                    return .easeInOut(duration: 0.65)
                }
            }
        } else {
            content()
        }
    }

    @ViewBuilder
    private func applyTransform(to view: Content, for phase: Phase) -> some View {
        switch style {
        case .bounce:
            view
                .scaleEffect(phase == .peak ? 1.08 : (phase == .settle ? 0.97 : 1.0))
                .offset(y: phase == .peak ? -8 : 0)
        case .wobble:
            view
                .rotationEffect(.degrees(phase == .peak ? 6 : (phase == .settle ? -5 : 0)))
                .scaleEffect(phase == .peak ? 1.04 : 1.0)
        case .coinFlip:
            view
                .rotation3DEffect(
                    .degrees(phase == .peak ? 180 : (phase == .settle ? 360 : 0)),
                    axis: (x: 0, y: 1, z: 0)
                )
        }
    }
}

// MARK: - Canvas + TimelineView Particle Burst (Max 64 particles, stops after 2.0s)

struct RecapParticleBurst: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.paTrackAnimationsDisabled) private var animationsDisabled

    let triggerID: String
    let accentColors: [Color]

    @State private var startDate: Date = Date()
    @State private var isRunning: Bool = false

    private let duration: TimeInterval = 2.0
    private let particleCount: Int = 64

    private var skipAnimation: Bool {
        reduceMotion || animationsDisabled
    }

    var body: some View {
        Group {
            if !skipAnimation && isRunning {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                    let elapsed = timeline.date.timeIntervalSince(startDate)
                    Canvas { context, size in
                        guard elapsed >= 0 && elapsed <= duration else { return }
                        let progress = elapsed / duration
                        let fade = progress > 0.7 ? max(0, 1.0 - (progress - 0.7) / 0.3) : 1.0

                        for index in 0..<particleCount {
                            let seed = Double(index + 1) * 1.6180339
                            let angle = (seed.truncatingRemainder(dividingBy: 1.0)) * .pi * 2.0
                            let speed = 130.0 + (Double((index * 37) % 100) / 100.0) * 290.0
                            let originX = size.width * (0.25 + 0.5 * Double((index * 17) % 10) / 10.0)
                            let originY = size.height * 0.34

                            let vx = cos(angle) * speed
                            let vy = sin(angle) * speed - 180.0
                            let gravity = 520.0

                            let x = originX + vx * elapsed
                            let y = originY + vy * elapsed + 0.5 * gravity * elapsed * elapsed

                            let color = accentColors[index % max(1, accentColors.count)]
                            let isCoin = (index % 3 == 0)
                            let particleSize = isCoin ? CGFloat(8 + (index % 5)) : CGFloat(6 + (index % 6))

                            var subContext = context
                            subContext.opacity = fade * 0.9
                            subContext.translateBy(x: x, y: y)
                            subContext.rotate(by: .radians(elapsed * Double(2 + (index % 5)) * (index % 2 == 0 ? 1 : -1)))

                            if isCoin {
                                let rect = CGRect(x: -particleSize / 2, y: -particleSize / 2, width: particleSize, height: particleSize)
                                subContext.fill(Path(ellipseIn: rect), with: .color(color))
                            } else {
                                let rect = CGRect(x: -particleSize / 2, y: -particleSize * 0.3, width: particleSize, height: particleSize * 0.6)
                                subContext.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(color))
                            }
                        }
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .task(id: triggerID) {
            guard !skipAnimation else {
                isRunning = false
                return
            }
            startDate = Date()
            isRunning = true
            try? await Task.sleep(nanoseconds: 2_050_000_000)
            guard !Task.isCancelled else { return }
            isRunning = false
        }
    }
}

// MARK: - Big Circle Wipe Overlay Between Slides

struct RecapShapeWipeOverlay: View {
    let color: Color
    let progress: CGFloat

    var body: some View {
        GeometryReader { geometry in
            let maxDimension = hypot(geometry.size.width, geometry.size.height) * 1.25
            Circle()
                .fill(color)
                .frame(width: maxDimension, height: maxDimension)
                .scaleEffect(max(0.001, progress))
                .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
                .opacity(progress > 0.01 ? 1.0 : 0.0)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
