import Foundation
import SwiftUI

struct AmountInputState: Equatable {
    private static let maxIntegerDigits = 7
    private static let maxFractionDigits = 2
    private static let maxAllowedAmount = CurrencyFormatter.decimal(from: "9999999.99")
    private static let posixLocale = Locale(identifier: "en_US_POSIX")

    private(set) var rawText: String

    init(initialAmount: Decimal = .zero) {
        let clean = min(CurrencyFormatter.nonNegative(initialAmount), Self.maxAllowedAmount)
        if clean == .zero {
            self.rawText = ""
        } else {
            self.rawText = Self.serializeDecimal(clean)
        }
    }

    var decimalValue: Decimal {
        guard !rawText.isEmpty else { return .zero }
        let normalized = rawText.hasSuffix(".") ? String(rawText.dropLast()) : rawText
        guard !normalized.isEmpty,
              let parsed = Decimal(string: normalized, locale: Self.posixLocale),
              !parsed.isNaN else {
            return .zero
        }
        return min(CurrencyFormatter.nonNegative(parsed), Self.maxAllowedAmount)
    }

    var isPositive: Bool {
        decimalValue > .zero
    }

    var formattedDisplay: String {
        guard !rawText.isEmpty else {
            return "\(CurrencyFormatter.symbol)0.00"
        }

        let parts = rawText.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        let integerString = parts.first.map(String.init) ?? "0"
        let groupedInteger = Self.formatIntegerPart(integerString.isEmpty ? "0" : integerString)

        if rawText.contains(".") {
            let fractionString = parts.count > 1 ? String(parts[1]) : ""
            return "\(CurrencyFormatter.symbol)\(groupedInteger).\(fractionString)"
        }

        return "\(CurrencyFormatter.symbol)\(groupedInteger)"
    }

    mutating func appendDigit(_ digit: Int) {
        guard (0...9).contains(digit) else { return }
        let digitChar = String(digit)

        if rawText.contains(".") {
            let parts = rawText.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
            let fractionCount = parts.count > 1 ? parts[1].count : 0
            guard fractionCount < Self.maxFractionDigits else { return }
            rawText.append(digitChar)
            return
        }

        if rawText == "0" {
            rawText = digitChar
            return
        }

        if rawText.isEmpty && digit == 0 {
            rawText = "0"
            return
        }

        guard rawText.count < Self.maxIntegerDigits else { return }
        rawText.append(digitChar)
    }

    mutating func appendDecimalPoint() {
        guard !rawText.contains(".") else { return }
        if rawText.isEmpty {
            rawText = "0."
        } else {
            rawText.append(".")
        }
    }

    mutating func backspace() {
        guard !rawText.isEmpty else { return }
        rawText.removeLast()
        if rawText == "0" {
            rawText = ""
        }
    }

    mutating func clear() {
        rawText = ""
    }

    private static func formatIntegerPart(_ digits: String) -> String {
        guard digits.count > 3 else { return digits }
        var result = ""
        let reversed = Array(digits.reversed())
        for (index, character) in reversed.enumerated() {
            if index > 0 && index % 3 == 0 {
                result.append(",")
            }
            result.append(character)
        }
        return String(result.reversed())
    }

    private static func serializeDecimal(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = posixLocale
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSDecimalNumber(decimal: value)) ?? ""
    }
}

struct AmountKeypadView: View {
    @Binding var input: AmountInputState

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(1...9, id: \.self) { digit in
                digitButton(digit)
            }

            decimalPointButton
            digitButton(0)
            backspaceButton
        }
    }

    private func digitButton(_ digit: Int) -> some View {
        Button {
            Haptics.impactLight()
            input.appendDigit(digit)
        } label: {
            Text("\(digit)")
                .font(.system(size: 21, weight: .semibold).monospacedDigit())
                .foregroundStyle(AppTheme.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(.ultraThinMaterial)
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white.opacity(0.56))
                    }
                    .shadow(color: AppTheme.cardShadowColor, radius: 8, x: 0, y: 3)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.68), Color.white.opacity(0.16)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.8
                        )
                        .allowsHitTesting(false)
                )
        }
        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.94))
        .accessibilityLabel("\(digit)")
    }

    private var decimalPointButton: some View {
        Button {
            Haptics.impactLight()
            input.appendDecimalPoint()
        } label: {
            Text(".")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(.ultraThinMaterial)
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white.opacity(0.56))
                    }
                    .shadow(color: AppTheme.cardShadowColor, radius: 8, x: 0, y: 3)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.68), Color.white.opacity(0.16)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.8
                        )
                        .allowsHitTesting(false)
                )
        }
        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.94))
        .accessibilityLabel("Decimal point")
    }

    private var backspaceButton: some View {
        Button {
            Haptics.impactLight()
            input.backspace()
        } label: {
            Image(systemName: "delete.left.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(.ultraThinMaterial)
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white.opacity(0.32))
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.45), lineWidth: 0.8)
                        .allowsHitTesting(false)
                )
        }
        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.94))
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.5).onEnded { _ in
                Haptics.impactMedium()
                input.clear()
            }
        )
        .accessibilityLabel("Backspace")
    }
}

#Preview {
    ZStack {
        AppTheme.background.ignoresSafeArea()
        VStack(spacing: 16) {
            Text(AmountInputState(initialAmount: CurrencyFormatter.decimal(from: "1250.50")).formattedDisplay)
                .font(.system(size: 36, weight: .bold))
            AmountKeypadView(input: .constant(AmountInputState()))
        }
        .padding(20)
    }
}
