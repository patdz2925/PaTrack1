import SwiftUI
import UIKit

// MARK: - 1080x1920 Static Share Card (ImageRenderer-safe: solid fills & simple gradients only)

struct RecapShareCard: View {
    let data: RecapMonthData
    let hideExactAmounts: Bool

    var body: some View {
        ZStack {
            // Solid dark base + simple linear gradient (no blur, no material, no MeshGradient)
            LinearGradient(
                colors: [
                    Color(hex: "#0E0E0E"),
                    Color(hex: "#111A2E"),
                    Color(hex: "#0E0E0E")
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Static geometric accent circles (solid / radial gradient, no blur filter)
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#4C9BFF").opacity(0.32), Color(hex: "#4C9BFF").opacity(0.0)],
                        center: .center,
                        startRadius: 20,
                        endRadius: 420
                    )
                )
                .frame(width: 840, height: 840)
                .position(x: 920, y: 260)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#8B5CF6").opacity(0.28), Color(hex: "#8B5CF6").opacity(0.0)],
                        center: .center,
                        startRadius: 20,
                        endRadius: 400
                    )
                )
                .frame(width: 800, height: 800)
                .position(x: 160, y: 1520)

            VStack(alignment: .leading, spacing: 52) {
                // Header: App Icon + Title
                HStack(spacing: 28) {
                    RecapAppLogoBadge(size: 112)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("MONTHLY RECAP")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .tracking(4)
                            .foregroundStyle(Color(hex: "#4C9BFF"))

                        Text(data.isCurrentMonth ? "My \(data.monthName) so far with PaTrack" : "My \(data.monthName) with PaTrack")
                            .font(.system(size: 46, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                    }

                    Spacer(minLength: 0)
                }

                // Hero Stat Card (Total Spent, Total Income, or Hidden-Amount Highlight)
                let isIncomeOnly = data.totalSpent == .zero && data.totalIncome > .zero
                VStack(alignment: .leading, spacing: 18) {
                    Text(
                        hideExactAmounts
                            ? (isIncomeOnly ? "INCOME SNAPSHOT" : "SPENDING SNAPSHOT")
                            : (isIncomeOnly ? "TOTAL INCOME" : "TOTAL SPENT")
                    )
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .tracking(3)
                    .foregroundStyle(Color.white.opacity(0.68))

                    if hideExactAmounts {
                        Text(
                            isIncomeOnly
                                ? "Pure income month in \(data.monthName)"
                                : RecapCopy.hiddenAmountSharePhrase(for: data)
                        )
                        .font(.system(size: 56, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)

                        if !isIncomeOnly, let change = data.spentChangePercent {
                            let label = change < 0
                                ? "Down \(abs(change))% vs last month"
                                : (change > 0 ? "Up \(change)% vs last month" : "Same pace as last month")
                            Text(label)
                                .font(.system(size: 30, weight: .bold, design: .rounded))
                                .foregroundStyle(change <= 0 ? Color(hex: "#34D399") : Color(hex: "#60A5FA"))
                        }
                    } else if isIncomeOnly {
                        Text(CurrencyFormatter.format(data.totalIncome))
                            .font(.system(size: 86, weight: .black, design: .rounded).monospacedDigit())
                            .foregroundStyle(Color(hex: "#34D399"))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)

                        Text("No expenses logged — pure income month")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.78))
                    } else {
                        Text(CurrencyFormatter.format(data.totalSpent))
                            .font(.system(size: 86, weight: .black, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)

                        if let change = data.spentChangePercent {
                            let label = change < 0
                                ? "Down \(abs(change))% from last month"
                                : (change > 0 ? "Up \(change)% from last month" : "Right on par with last month")
                            Text(label)
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .foregroundStyle(change <= 0 ? Color(hex: "#34D399") : Color(hex: "#60A5FA"))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(52)
                .background(
                    RoundedRectangle(cornerRadius: 48, style: .continuous)
                        .fill(Color(hex: "#181C26"))
                        .overlay(
                            RoundedRectangle(cornerRadius: 48, style: .continuous)
                                .stroke(Color(hex: "#4C9BFF").opacity(0.45), lineWidth: 3)
                        )
                )

                // Top Category & Personality Card
                VStack(alignment: .leading, spacing: 26) {
                    Text("MY MONEY PERSONALITY")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .tracking(3)
                        .foregroundStyle(Color(hex: "#A78BFA"))

                    Text(data.personalityTitle)
                        .font(.system(size: 66, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(2)

                    if let top = data.topCategories.first {
                        HStack(spacing: 20) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .fill(Color(hex: "#4C9BFF").opacity(0.22))
                                    .frame(width: 78, height: 78)

                                Image(systemName: top.category.iconName)
                                    .font(.system(size: 36, weight: .bold))
                                    .foregroundStyle(Color(hex: "#4C9BFF"))
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text("Top Category: \(top.category.displayName)")
                                    .font(.system(size: 32, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)

                                Text(
                                    hideExactAmounts
                                        ? "\(top.percentage)% of my \(data.monthName) spending"
                                        : "\(CurrencyFormatter.format(top.amount)) · \(top.percentage)% of total"
                                )
                                .font(.system(size: 26, weight: .semibold, design: .rounded).monospacedDigit())
                                .foregroundStyle(Color.white.opacity(0.75))
                            }
                        }
                    }

                    // Top 3 simple bars (solid fills)
                    if !data.topCategories.isEmpty {
                        VStack(spacing: 18) {
                            ForEach(data.topCategories) { item in
                                HStack(spacing: 16) {
                                    Text(item.category.displayName)
                                        .font(.system(size: 26, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white)
                                        .frame(width: 240, alignment: .leading)
                                        .lineLimit(1)

                                    ZStack(alignment: .leading) {
                                        Capsule()
                                            .fill(Color.white.opacity(0.12))
                                            .frame(height: 22)

                                        Capsule()
                                            .fill(
                                                LinearGradient(
                                                    colors: [Color(hex: "#4C9BFF"), Color(hex: "#8B5CF6")],
                                                    startPoint: .leading,
                                                    endPoint: .trailing
                                                )
                                            )
                                            .frame(width: max(24, CGFloat(item.shareFraction) * 440), height: 22)
                                    }
                                    .frame(width: 440)

                                    Text("\(item.percentage)%")
                                        .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                                        .foregroundStyle(Color.white.opacity(0.85))
                                        .frame(width: 90, alignment: .trailing)
                                }
                            }
                        }
                        .padding(.top, 8)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(52)
                .background(
                    RoundedRectangle(cornerRadius: 48, style: .continuous)
                        .fill(Color(hex: "#181C26"))
                        .overlay(
                            RoundedRectangle(cornerRadius: 48, style: .continuous)
                                .stroke(Color.white.opacity(0.16), lineWidth: 2)
                        )
                )

                // Streak & Activity Row
                HStack(spacing: 28) {
                    shareMiniTile(
                        icon: "flame.fill",
                        tint: Color(hex: "#F97316"),
                        label: "LOGGING STREAK",
                        value: data.loggingStreakDays == 1 ? "1 Day" : "\(data.loggingStreakDays) Days"
                    )

                    shareMiniTile(
                        icon: "list.bullet.rectangle.fill",
                        tint: Color(hex: "#34D399"),
                        label: "ENTRIES LOGGED",
                        value: "\(data.transactionCount)"
                    )
                }

                Spacer(minLength: 0)

                // Footer
                HStack {
                    RecapAppLogoBadge(size: 52)
                    Text("Made with PaTrack")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.75))
                    Spacer()
                    Text(data.displayPeriodTitle)
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.55))
                }
            }
            .padding(.horizontal, 74)
            .padding(.vertical, 96)
        }
        .frame(width: 1080, height: 1920)
    }

    private func shareMiniTile(icon: String, tint: Color, label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(tint)
                Text(label)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(Color.white.opacity(0.68))
            }

            Text(value)
                .font(.system(size: 52, weight: .black, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(40)
        .background(
            RoundedRectangle(cornerRadius: 40, style: .continuous)
                .fill(Color(hex: "#181C26"))
                .overlay(
                    RoundedRectangle(cornerRadius: 40, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 2)
                )
        )
    }
}

// MARK: - Share Card Preview & Export Sheet

struct RecapSharePreviewSheet: View {
    @Environment(\.dismiss) private var dismiss

    let data: RecapMonthData

    @State private var hideExactAmounts: Bool = true
    @State private var sharePayload: ShareSheetPayload? = nil
    @State private var exportErrorMessage: String? = nil

    var body: some View {
        ZStack {
            GlassBackground()

            VStack(spacing: 16) {
                HStack {
                    RoundIconButton(systemName: "xmark", accessibilityLabel: "Close share preview") {
                        dismiss()
                    }
                    Spacer()
                    Text("Share Recap Card")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.top, 14)

                // Live 9:16 scaled preview of the exact 1080x1920 card
                GeometryReader { proxy in
                    let availableHeight = max(200, proxy.size.height)
                    let previewWidth = min(proxy.size.width - 48, availableHeight * (9.0 / 16.0))
                    let previewHeight = previewWidth * (16.0 / 9.0)
                    let scale = previewWidth / 1080.0

                    RecapShareCard(data: data, hideExactAmounts: hideExactAmounts)
                        .scaleEffect(scale)
                        .frame(width: previewWidth, height: previewHeight)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .shadow(color: Color.black.opacity(0.25), radius: 18, x: 0, y: 10)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                // Privacy toggle ("Hide exact amounts" default ON)
                Toggle(isOn: $hideExactAmounts) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Hide exact amounts")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("Replaces peso totals with percentages and fun phrases.")
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .tint(AppTheme.accent)
                .opaqueGlassCard(cornerRadius: 20, padding: 14)
                .padding(.horizontal, AppTheme.screenHorizontalPadding)

                // Share / Save Image button
                Button {
                    Haptics.impactLight()
                    renderAndShare()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 15, weight: .bold))
                        Text("Share or Save Image")
                            .font(.system(size: 16, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Capsule().fill(AppTheme.darkSurface))
                }
                .buttonStyle(ScalePressButtonStyle())
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.bottom, 16)
            }
        }
        .sheet(item: $sharePayload) { payload in
            ActivityShareSheet(activityItems: payload.items) { completed in
                if completed {
                    Haptics.notifySuccess()
                }
            }
        }
        .alert(
            "Could Not Export Card",
            isPresented: Binding(
                get: { exportErrorMessage != nil },
                set: { if !$0 { exportErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { exportErrorMessage = nil }
        } message: {
            Text(exportErrorMessage ?? "An unexpected error occurred while rendering the image.")
        }
    }

    @MainActor
    private func renderAndShare() {
        let cardView = RecapShareCard(data: data, hideExactAmounts: hideExactAmounts)
        let renderer = ImageRenderer(content: cardView)
        renderer.scale = 1.0

        guard let uiImage = renderer.uiImage,
              let pngData = uiImage.pngData() else {
            exportErrorMessage = "Unable to render recap card image."
            return
        }

        let fileName = "PaTrack-recap-\(data.monthKey).png"
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)

        do {
            try pngData.write(to: fileURL, options: .atomic)
            sharePayload = ShareSheetPayload(items: [fileURL])
        } catch {
            exportErrorMessage = error.localizedDescription
        }
    }
}
