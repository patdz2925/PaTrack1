import SwiftUI

struct RecapStoryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.paTrackAnimationsDisabled) private var animationsDisabled

    let data: RecapMonthData?
    var initialSlideIndex: Int = 0
    var onClose: (() -> Void)? = nil

    @State private var currentIndex: Int = 0
    @State private var slideProgress: Double = 0.0
    @State private var isPressPaused: Bool = false
    @State private var pressStartDate: Date? = nil
    @State private var isShowingShareSheet: Bool = false
    @State private var wipeColor: Color = Color(hex: "#4C9BFF")
    @State private var wipeProgress: CGFloat = 0.0
    @State private var isTransitioning: Bool = false
    @State private var slideVisualProgress: Double = 0.0

    private let slideDurationSeconds: Double = 5.5

    private var slides: [RecapSlideKind] {
        data?.activeSlides ?? []
    }

    private var currentSlide: RecapSlideKind {
        guard !slides.isEmpty else { return .intro }
        let safe = min(max(currentIndex, 0), slides.count - 1)
        return slides[safe]
    }

    private var currentPalette: RecapSlidePalette {
        RecapSlidePalette.palette(for: currentSlide)
    }

    private var skipAnimations: Bool {
        reduceMotion || animationsDisabled
    }

    private var isPaused: Bool {
        isPressPaused || isShowingShareSheet
    }

    private var slideTriggerID: String {
        "\(data?.monthKey ?? "empty")-\(currentSlide.rawValue)-\(currentIndex)"
    }

    var body: some View {
        ZStack {
            if let data, !slides.isEmpty {
                storyContent(data: data)
            } else {
                emptyStateView
            }
        }
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
        .onAppear {
            if !slides.isEmpty {
                let clamped = min(max(initialSlideIndex, 0), slides.count - 1)
                currentIndex = clamped
                slideProgress = skipAnimations ? 1.0 : 0.0
                slideVisualProgress = skipAnimations ? 1.0 : 0.0
            }
        }
        .sheet(isPresented: $isShowingShareSheet) {
            if let data {
                RecapSharePreviewSheet(data: data)
                    .preferredColorScheme(.light)
            }
        }
    }

    // MARK: - Story Content

    private func storyContent(data: RecapMonthData) -> some View {
        ZStack {
            RecapAnimatedBackground(
                palette: currentPalette,
                isActive: !isShowingShareSheet,
                isPaused: isPaused
            )

            // Particle burst on Total Spent, Top Category, and Final Share slides
            if currentSlide == .totalSpent || currentSlide == .topCategory || currentSlide == .share {
                RecapParticleBurst(
                    triggerID: slideTriggerID,
                    accentColors: [
                        currentPalette.primaryAccent,
                        currentPalette.secondaryAccent,
                        currentPalette.tertiaryAccent,
                        .white
                    ]
                )
            }

            // Tap left / right & press-and-hold gesture layer behind interactive buttons
            gestureLayer

            VStack(spacing: 0) {
                topChrome(data: data)
                    .padding(.horizontal, 18)
                    .padding(.top, 14)

                Spacer(minLength: 16)

                slideBody(for: currentSlide, data: data)
                    .id(slideTriggerID)
                    .padding(.horizontal, 24)

                Spacer(minLength: 24)

                footerHint
                    .padding(.bottom, 22)
            }

            // Big shape wipe transition overlay
            if !skipAnimations && wipeProgress > 0.001 {
                RecapShapeWipeOverlay(color: wipeColor, progress: wipeProgress)
            }
        }
        .task(id: slideTriggerID) {
            await runSlideTimeline()
        }
    }

    // MARK: - Top Progress Bars & Close Button

    private func topChrome(data: RecapMonthData) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 5) {
                ForEach(0..<slides.count, id: \.self) { index in
                    GeometryReader { geo in
                        let fillRatio: Double = {
                            if index < currentIndex { return 1.0 }
                            if index > currentIndex { return 0.0 }
                            return min(max(slideProgress, 0.0), 1.0)
                        }()

                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.24))

                            Capsule()
                                .fill(Color.white)
                                .frame(width: max(0, geo.size.width * CGFloat(fillRatio)))
                        }
                    }
                    .frame(height: 3.5)
                }
            }

            HStack(spacing: 10) {
                RecapAppLogoBadge(size: 32)

                VStack(alignment: .leading, spacing: 1) {
                    Text("PaTrack Recap")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(data.displayPeriodTitle)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.72))
                }

                Spacer()

                if isPressPaused {
                    Text("Paused")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.white.opacity(0.18)))
                }

                Button {
                    Haptics.impactLight()
                    closeStory()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Color.white.opacity(0.16)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close recap")
            }
        }
    }

    // MARK: - Gesture Layer (Tap Left/Right + Press-and-Hold Pause)

    private var gestureLayer: some View {
        GeometryReader { proxy in
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in
                            if pressStartDate == nil {
                                pressStartDate = Date()
                                isPressPaused = true
                            }
                        }
                        .onEnded { value in
                            let held = pressStartDate.map { Date().timeIntervalSince($0) } ?? 0
                            pressStartDate = nil
                            isPressPaused = false

                            // Quick tap (< 0.25s) navigates; longer press simply resumes
                            guard held < 0.25 else { return }
                            let isLeftTap = value.location.x < proxy.size.width * 0.34
                            if isLeftTap {
                                goToPreviousSlide()
                            } else {
                                goToNextSlide()
                            }
                        }
                )
        }
        .ignoresSafeArea()
    }

    private var footerHint: some View {
        HStack(spacing: 8) {
            Text(currentSlide == .share ? "Tap Share below or tap left to rewind" : "Hold to pause · Tap to continue")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.55))
        }
        .allowsHitTesting(false)
    }

    // MARK: - Slides

    @ViewBuilder
    private func slideBody(for slide: RecapSlideKind, data: RecapMonthData) -> some View {
        switch slide {
        case .intro:
            introSlide(data: data)
        case .totalSpent:
            totalSpentSlide(data: data)
        case .topCategory:
            topCategorySlide(data: data)
        case .biggestPurchase:
            biggestPurchaseSlide(data: data)
        case .busiestDay:
            busiestDaySlide(data: data)
        case .moneyFlow:
            moneyFlowSlide(data: data)
        case .loggingStreak:
            loggingStreakSlide(data: data)
        case .share:
            shareSlide(data: data)
        }
    }

    // Slide 0: Intro
    private func introSlide(data: RecapMonthData) -> some View {
        VStack(spacing: 24) {
            RecapHeroMotion(style: .bounce, isActive: !isPaused) {
                RecapAppLogoBadge(size: 108)
            }

            VStack(spacing: 6) {
                Text(data.isCurrentMonth ? "YOUR \(data.monthName.uppercased()) SO FAR" : "YOUR \(data.monthName.uppercased())")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .tracking(4)
                    .foregroundStyle(Color(hex: "#4C9BFF"))

                RecapSlamWord(
                    text: "IN PESOS",
                    triggerID: slideTriggerID,
                    fontSize: 56,
                    color: .white,
                    delay: 0.12
                )
            }

            RecapStaggeredText(
                text: RecapCopy.introCaption(for: data),
                triggerID: slideTriggerID,
                fontSize: 21,
                baseDelay: 0.34
            )
            .padding(.horizontal, 12)
        }
        .allowsHitTesting(false)
    }

    // Slide 1: Total Spent + Change vs Previous Month
    private func totalSpentSlide(data: RecapMonthData) -> some View {
        VStack(spacing: 22) {
            RecapHeroMotion(style: .coinFlip, isActive: !isPaused) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [currentPalette.primaryAccent, currentPalette.secondaryAccent],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 78, height: 78)

                    Text(CurrencyFormatter.symbol)
                        .font(.system(size: 38, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                }
                .shadow(color: currentPalette.primaryAccent.opacity(0.45), radius: 18, x: 0, y: 8)
            }

            RecapSlamWord(
                text: "TOTAL SPENT",
                triggerID: slideTriggerID,
                fontSize: 34,
                color: Color.white.opacity(0.88),
                delay: 0.06
            )

            RecapOdometerAmount(
                amount: data.totalSpent,
                triggerID: slideTriggerID,
                fontSize: 54,
                textColor: .white,
                delay: 0.22
            )

            if let change = data.spentChangePercent {
                let isDown = change <= 0
                let icon = isDown ? "arrow.down.right" : "arrow.up.right"
                let badgeText = change == 0
                    ? "Same as last month"
                    : "\(abs(change))% \(isDown ? "less" : "more") than last month"

                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .bold))
                    Text(badgeText)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                .foregroundStyle(isDown ? Color(hex: "#34D399") : Color(hex: "#FDE047"))
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.12))
                        .overlay(
                            Capsule().stroke(Color.white.opacity(0.22), lineWidth: 1)
                        )
                )
                .opacity(slideVisualProgress > 0.25 ? 1 : 0)
                .scaleEffect(slideVisualProgress > 0.25 ? 1 : 0.85)
                .animation(.spring(response: 0.4, dampingFraction: 0.72), value: slideVisualProgress > 0.25)
            }

            RecapStaggeredText(
                text: RecapCopy.totalSpentCaption(for: data),
                triggerID: slideTriggerID,
                fontSize: 19,
                baseDelay: 0.42
            )
            .padding(.top, 4)
        }
        .allowsHitTesting(false)
    }

    // Slide 2: Top Category, Sweeping Donut & Personality Title
    private func topCategorySlide(data: RecapMonthData) -> some View {
        let donutColors: [Color] = [
            Color(hex: "#4C9BFF"),
            Color(hex: "#EC4899"),
            Color(hex: "#34D399")
        ]

        return VStack(spacing: 18) {
            Text("YOUR \(data.monthName.uppercased()) VIBE")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .tracking(3)
                .foregroundStyle(Color.white.opacity(0.72))

            RecapSlamWord(
                text: data.personalityTitle,
                triggerID: slideTriggerID,
                fontSize: 44,
                color: .white,
                delay: 0.08
            )

            // Sweeping Donut Chart
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.12), lineWidth: 20)

                ForEach(Array(data.topCategories.enumerated()), id: \.element.id) { idx, item in
                    let start = data.topCategories.prefix(idx).reduce(0.0) { $0 + $1.shareFraction }
                    let end = min(1.0, start + item.shareFraction)
                    let animatedEnd = start + (end - start) * min(1.0, slideVisualProgress * 1.4)

                    Circle()
                        .trim(from: CGFloat(start), to: CGFloat(max(start, animatedEnd)))
                        .stroke(
                            donutColors[idx % donutColors.count],
                            style: StrokeStyle(lineWidth: 20, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 0.9), value: slideVisualProgress)
                }

                if let top = data.topCategories.first {
                    RecapHeroMotion(style: .bounce, isActive: !isPaused) {
                        VStack(spacing: 3) {
                            Image(systemName: top.category.iconName)
                                .font(.system(size: 26, weight: .bold))
                                .foregroundStyle(.white)
                            Text("\(top.percentage)%")
                                .font(.system(size: 20, weight: .black, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                        }
                    }
                }
            }
            .frame(width: 146, height: 146)
            .padding(.vertical, 4)

            // Top 3 Staggered Category Bars
            VStack(spacing: 10) {
                ForEach(Array(data.topCategories.enumerated()), id: \.element.id) { idx, item in
                    let barColor = donutColors[idx % donutColors.count]
                    let revealed = skipAnimations || slideVisualProgress >= Double(idx) * 0.14 + 0.12

                    VStack(spacing: 5) {
                        HStack {
                            HStack(spacing: 7) {
                                Image(systemName: item.category.iconName)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(barColor)
                                Text(item.category.displayName)
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                            }
                            Spacer()
                            Text("\(CurrencyFormatter.format(item.amount)) · \(item.percentage)%")
                                .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                                .foregroundStyle(Color.white.opacity(0.85))
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.14))
                                Capsule()
                                    .fill(barColor)
                                    .frame(width: revealed ? max(10, geo.size.width * CGFloat(item.shareFraction)) : 0)
                                    .animation(.spring(response: 0.65, dampingFraction: 0.78), value: revealed)
                            }
                        }
                        .frame(height: 8)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.white.opacity(0.10))
                    )
                    .opacity(revealed ? 1 : 0)
                    .offset(x: revealed ? 0 : 28)
                    .animation(.spring(response: 0.45, dampingFraction: 0.8), value: revealed)
                }
            }

            RecapStaggeredText(
                text: RecapCopy.personalityCaption(for: data),
                triggerID: slideTriggerID,
                fontSize: 18,
                baseDelay: 0.45
            )
        }
        .allowsHitTesting(false)
    }

    // Slide 3: Biggest Single Purchase
    private func biggestPurchaseSlide(data: RecapMonthData) -> some View {
        VStack(spacing: 20) {
            if let biggest = data.biggestExpense {
                RecapHeroMotion(style: .wobble, isActive: !isPaused) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [currentPalette.primaryAccent, currentPalette.secondaryAccent],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 82, height: 82)

                        Image(systemName: biggest.category.iconName)
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .shadow(color: currentPalette.primaryAccent.opacity(0.42), radius: 18, x: 0, y: 8)
                }

                RecapSlamWord(
                    text: "BIGGEST BUY",
                    triggerID: slideTriggerID,
                    fontSize: 38,
                    color: .white,
                    delay: 0.08
                )

                VStack(spacing: 10) {
                    Text(biggest.displayTitle)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)

                    RecapOdometerAmount(
                        amount: biggest.amount,
                        triggerID: slideTriggerID,
                        fontSize: 48,
                        textColor: Color(hex: "#FDE047"),
                        delay: 0.24
                    )

                    HStack(spacing: 8) {
                        Text(biggest.category.displayName)
                        Text("·")
                        Text(biggest.date.formatted(.dateTime.month(.abbreviated).day()))
                        Text("·")
                        Text("\(biggest.shareOfMonthPercent)% of month")
                    }
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.78))
                }
                .frame(maxWidth: .infinity)
                .padding(22)
                .background(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(Color.white.opacity(0.11))
                        .overlay(
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .stroke(Color.white.opacity(0.20), lineWidth: 1)
                        )
                )

                RecapStaggeredText(
                    text: RecapCopy.biggestPurchaseCaption(for: data),
                    triggerID: slideTriggerID,
                    fontSize: 19,
                    baseDelay: 0.44
                )
            }
        }
        .allowsHitTesting(false)
    }

    // Slide 4: Busiest Day + Calendar Heat Grid + Weekday vs Weekend
    private func busiestDaySlide(data: RecapMonthData) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
        let dayLetters = ["S", "M", "T", "W", "T", "F", "S"]

        return VStack(spacing: 16) {
            Text("BUSIEST SPENDING DAY")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .tracking(3)
                .foregroundStyle(Color.white.opacity(0.72))

            if let busiest = data.busiestDay {
                RecapSlamWord(
                    text: busiest.formatted(.dateTime.month(.abbreviated).day()).uppercased(),
                    triggerID: slideTriggerID,
                    fontSize: 46,
                    color: .white,
                    delay: 0.08
                )

                RecapOdometerAmount(
                    amount: data.busiestDayAmount,
                    triggerID: slideTriggerID,
                    fontSize: 34,
                    textColor: Color(hex: "#34D399"),
                    delay: 0.20
                )
            }

            // Animated Calendar Heat Grid
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    ForEach(Array(dayLetters.enumerated()), id: \.offset) { _, letter in
                        Text(letter)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.55))
                            .frame(maxWidth: .infinity)
                    }
                }

                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(0..<data.firstWeekdayOffset, id: \.self) { _ in
                        Color.clear.frame(height: 24)
                    }

                    ForEach(data.calendarHeatCells) { cell in
                        let threshold = Double(cell.day) / Double(max(1, data.calendarHeatCells.count)) * 0.55
                        let popped = skipAnimations || slideVisualProgress >= threshold
                        let cellFill: Color = {
                            if cell.isBusiest { return Color(hex: "#34D399") }
                            if cell.intensity > 0 { return Color(hex: "#4C9BFF").opacity(0.25 + cell.intensity * 0.65) }
                            return Color.white.opacity(0.08)
                        }()

                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(cellFill)
                            .frame(height: 24)
                            .overlay(
                                Text("\(cell.day)")
                                    .font(.system(size: 10, weight: cell.isBusiest ? .black : .semibold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(cell.isBusiest ? Color(hex: "#0E0E0E") : Color.white.opacity(cell.intensity > 0 ? 0.95 : 0.4))
                            )
                            .scaleEffect(popped ? 1.0 : 0.3)
                            .opacity(popped ? 1.0 : 0.0)
                            .animation(.spring(response: 0.34, dampingFraction: 0.68), value: popped)
                    }
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white.opacity(0.09))
            )

            // Weekday vs Weekend Split Bar
            VStack(spacing: 6) {
                HStack {
                    Text("Weekdays \(data.weekdaySharePercent)%")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "#4C9BFF"))
                    Spacer()
                    Text("Weekends \(data.weekendSharePercent)%")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "#34D399"))
                }

                GeometryReader { geo in
                    let wkWidth = geo.size.width * CGFloat(Double(data.weekdaySharePercent) / 100.0)
                    HStack(spacing: 3) {
                        Capsule()
                            .fill(Color(hex: "#4C9BFF"))
                            .frame(width: max(0, wkWidth - 1.5))
                        Capsule()
                            .fill(Color(hex: "#34D399"))
                    }
                }
                .frame(height: 10)
            }
            .padding(.horizontal, 4)

            RecapStaggeredText(
                text: RecapCopy.busiestDayCaption(for: data),
                triggerID: slideTriggerID,
                fontSize: 18,
                baseDelay: 0.42
            )
        }
        .allowsHitTesting(false)
    }

    // Slide 5: Money In vs Money Out (or Income-only when no expenses logged)
    @ViewBuilder
    private func moneyFlowSlide(data: RecapMonthData) -> some View {
        if data.totalSpent == .zero && data.totalIncome > .zero {
            VStack(spacing: 22) {
                RecapHeroMotion(style: .coinFlip, isActive: !isPaused) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "#34D399"), Color(hex: "#059669")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 82, height: 82)

                        Image(systemName: "arrow.down.left")
                            .font(.system(size: 34, weight: .black))
                            .foregroundStyle(.white)
                    }
                    .shadow(color: Color(hex: "#34D399").opacity(0.45), radius: 18, x: 0, y: 8)
                }

                RecapSlamWord(
                    text: "MONEY IN",
                    triggerID: slideTriggerID,
                    fontSize: 42,
                    color: .white,
                    delay: 0.06
                )

                RecapOdometerAmount(
                    amount: data.totalIncome,
                    triggerID: slideTriggerID,
                    fontSize: 54,
                    textColor: Color(hex: "#34D399"),
                    delay: 0.20
                )

                Text("No expenses logged — pure income month!")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: "#34D399"))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(Color.white.opacity(0.12)))

                RecapStaggeredText(
                    text: RecapCopy.moneyFlowCaption(for: data),
                    triggerID: slideTriggerID,
                    fontSize: 19,
                    baseDelay: 0.38
                )
            }
            .allowsHitTesting(false)
        } else {
            let maxFlow = max(data.totalIncome, data.totalSpent)
            let incomeRatio: Double = {
                guard maxFlow > .zero else { return 0.1 }
                let raw = NSDecimalNumber(decimal: data.totalIncome).dividing(by: NSDecimalNumber(decimal: maxFlow)).doubleValue
                return raw.isFinite ? min(max(raw, 0.08), 1.0) : 0.1
            }()
            let spentRatio: Double = {
                guard maxFlow > .zero else { return 0.1 }
                let raw = NSDecimalNumber(decimal: data.totalSpent).dividing(by: NSDecimalNumber(decimal: maxFlow)).doubleValue
                return raw.isFinite ? min(max(raw, 0.08), 1.0) : 0.1
            }()
            let barsGrown = skipAnimations || slideVisualProgress >= 0.18

            VStack(spacing: 22) {
                RecapSlamWord(
                    text: "IN VS OUT",
                    triggerID: slideTriggerID,
                    fontSize: 44,
                    color: .white,
                    delay: 0.06
                )

                // Growing Vertical Bars
                HStack(alignment: .bottom, spacing: 28) {
                    VStack(spacing: 10) {
                        Text(CurrencyFormatter.formatCompact(data.totalIncome))
                            .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(Color(hex: "#34D399"))

                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "#34D399"), Color(hex: "#059669")],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 94, height: barsGrown ? max(28, CGFloat(incomeRatio) * 185) : 12)
                            .animation(.spring(response: 0.72, dampingFraction: 0.72), value: barsGrown)

                        Text("Money In")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }

                    VStack(spacing: 10) {
                        Text(CurrencyFormatter.formatCompact(data.totalSpent))
                            .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(Color(hex: "#FB7185"))

                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "#FB7185"), Color(hex: "#E11D48")],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 94, height: barsGrown ? max(28, CGFloat(spentRatio) * 185) : 12)
                            .animation(.spring(response: 0.72, dampingFraction: 0.72).delay(0.12), value: barsGrown)

                        Text("Money Out")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                }
                .frame(height: 245, alignment: .bottom)

                // Net Pill
                let isPositive = data.netAmount >= .zero
                Text(
                    isPositive
                        ? "Net +\(CurrencyFormatter.format(data.netAmount))"
                        : "Net -\(CurrencyFormatter.format(CurrencyFormatter.nonNegative(data.netAmount)))"
                )
                .font(.system(size: 16, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(isPositive ? Color(hex: "#34D399") : Color(hex: "#FDA4AF"))
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(Capsule().fill(Color.white.opacity(0.12)))

                RecapStaggeredText(
                    text: RecapCopy.moneyFlowCaption(for: data),
                    triggerID: slideTriggerID,
                    fontSize: 19,
                    baseDelay: 0.40
                )
            }
            .allowsHitTesting(false)
        }
    }

    // Slide 6: Logging Streak
    private func loggingStreakSlide(data: RecapMonthData) -> some View {
        VStack(spacing: 22) {
            RecapHeroMotion(style: .bounce, isActive: !isPaused) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#F97316"), Color(hex: "#FACC15")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 94, height: 94)

                    Image(systemName: "flame.fill")
                        .font(.system(size: 44, weight: .bold))
                        .foregroundStyle(.white)
                }
                .shadow(color: Color(hex: "#F97316").opacity(0.5), radius: 22, x: 0, y: 10)
            }

            Text("LONGEST LOGGING STREAK")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .tracking(3)
                .foregroundStyle(Color.white.opacity(0.76))

            RecapSlamWord(
                text: data.loggingStreakDays == 1 ? "1 DAY" : "\(data.loggingStreakDays) DAYS",
                triggerID: slideTriggerID,
                fontSize: 60,
                color: .white,
                delay: 0.12
            )

            Text("\(data.transactionCount) \(data.transactionCount == 1 ? "entry" : "entries") logged in \(data.monthName)")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(Color(hex: "#FDE047"))
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
                .background(Capsule().fill(Color.white.opacity(0.12)))

            RecapStaggeredText(
                text: RecapCopy.streakCaption(for: data),
                triggerID: slideTriggerID,
                fontSize: 19,
                baseDelay: 0.36
            )
        }
        .allowsHitTesting(false)
    }

    // Slide 7: Final Share Slide
    private func shareSlide(data: RecapMonthData) -> some View {
        VStack(spacing: 20) {
            RecapHeroMotion(style: .bounce, isActive: !isPaused) {
                RecapAppLogoBadge(size: 86)
            }

            RecapSlamWord(
                text: data.isCurrentMonth ? "\(data.monthName.uppercased()) SO FAR" : "THAT'S \(data.monthName.uppercased())!",
                triggerID: slideTriggerID,
                fontSize: 40,
                color: .white,
                delay: 0.08
            )

            VStack(spacing: 12) {
                summaryRow(label: "Money Vibe", value: data.personalityTitle)
                Divider().background(Color.white.opacity(0.16))
                if data.totalSpent == .zero && data.totalIncome > .zero {
                    summaryRow(label: "Total Income", value: CurrencyFormatter.format(data.totalIncome))
                } else {
                    summaryRow(label: "Total Spent", value: CurrencyFormatter.format(data.totalSpent))
                }
                Divider().background(Color.white.opacity(0.16))
                summaryRow(
                    label: "Best Streak",
                    value: data.loggingStreakDays == 1 ? "1 day" : "\(data.loggingStreakDays) days"
                )
            }
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.white.opacity(0.11))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(Color.white.opacity(0.22), lineWidth: 1)
                    )
            )
            .allowsHitTesting(false)

            RecapStaggeredText(
                text: RecapCopy.shareSlideCaption(for: data),
                triggerID: slideTriggerID,
                fontSize: 18,
                baseDelay: 0.30
            )
            .allowsHitTesting(false)

            Button {
                Haptics.impactLight()
                isShowingShareSheet = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 16, weight: .bold))
                    Text("Share Your Recap")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                }
                .foregroundStyle(Color(hex: "#0E0E0E"))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Capsule().fill(Color.white))
                .shadow(color: Color.white.opacity(0.25), radius: 14, x: 0, y: 6)
            }
            .buttonStyle(ScalePressButtonStyle(pressedScale: 0.96))
            .padding(.top, 4)
            .accessibilityLabel("Share your monthly recap")
        }
    }

    private func summaryRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.72))
            Spacer()
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
        }
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        ZStack {
            Color(hex: "#0E0E0E").ignoresSafeArea()

            VStack(spacing: 16) {
                RecapAppLogoBadge(size: 76)

                Text("No Recap Data Yet")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text("Add an expense or income and your recap will appear here.")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.white.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)

                Button {
                    closeStory()
                } label: {
                    Text("Close")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color(hex: "#0E0E0E"))
                        .padding(.horizontal, 28)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(Color.white))
                }
                .padding(.top, 6)
            }
        }
    }

    // MARK: - Auto-Advance & Shape-Wipe Navigation

    private func runSlideTimeline() async {
        if skipAnimations {
            slideProgress = 1.0
            slideVisualProgress = 1.0
            return
        }

        slideProgress = 0.0
        slideVisualProgress = 0.0

        // Trigger synced reveal haptic (~0.35s in), success haptic on final slide
        let revealSlide = currentSlide
        Task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            if revealSlide == .share {
                Haptics.notifySuccess()
            } else {
                Haptics.impactLight()
            }
        }

        let tickSeconds = 0.05
        let tickNs: UInt64 = 50_000_000
        var elapsed = 0.0

        while elapsed < slideDurationSeconds {
            guard !Task.isCancelled else { return }
            try? await Task.sleep(nanoseconds: tickNs)
            guard !Task.isCancelled else { return }

            if !isPaused && !isTransitioning {
                elapsed += tickSeconds
                slideProgress = min(1.0, elapsed / slideDurationSeconds)
                // Visual animations finish at ~70% of the slide duration so numbers stay readable
                slideVisualProgress = min(1.0, elapsed / (slideDurationSeconds * 0.70))
            }
        }

        guard !Task.isCancelled else { return }
        if currentIndex < slides.count - 1 {
            advanceWithWipe(to: currentIndex + 1)
        }
    }

    private func goToNextSlide() {
        guard !isTransitioning else { return }
        if currentIndex < slides.count - 1 {
            Haptics.impactLight()
            advanceWithWipe(to: currentIndex + 1)
        } else {
            closeStory()
        }
    }

    private func goToPreviousSlide() {
        guard !isTransitioning else { return }
        Haptics.impactLight()
        if currentIndex > 0 {
            advanceWithWipe(to: currentIndex - 1)
        } else {
            slideProgress = 0.0
        }
    }

    private func advanceWithWipe(to targetIndex: Int) {
        guard targetIndex >= 0 && targetIndex < slides.count else { return }

        if skipAnimations {
            currentIndex = targetIndex
            slideProgress = 1.0
            slideVisualProgress = 1.0
            return
        }

        isTransitioning = true
        wipeColor = RecapSlidePalette.palette(for: slides[targetIndex]).wipeColor
        wipeProgress = 0.01

        withAnimation(.easeIn(duration: 0.22)) {
            wipeProgress = 1.0
        }

        Task {
            try? await Task.sleep(nanoseconds: 220_000_000)
            guard !Task.isCancelled else { return }
            currentIndex = targetIndex
            slideProgress = 0.0
            slideVisualProgress = 0.0

            withAnimation(.easeOut(duration: 0.24)) {
                wipeProgress = 0.0
            }

            try? await Task.sleep(nanoseconds: 240_000_000)
            guard !Task.isCancelled else { return }
            isTransitioning = false
        }
    }

    private func closeStory() {
        if let onClose {
            onClose()
        } else {
            dismiss()
        }
    }
}
