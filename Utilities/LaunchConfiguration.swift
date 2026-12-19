import Foundation
import SwiftUI

enum LaunchScreen: String, CaseIterable, Hashable, Sendable {
    case home = "home"
    case accounts = "accounts"
    case progress = "progress"
    case addTransaction = "add-transaction"
    case transactions = "transactions"
    case analytics = "analytics"
    case utang = "utang"
    case installments = "installments"
    case more = "more"
    case recap = "recap"
}

struct LaunchConfiguration: Equatable, Sendable {
    let initialScreen: LaunchScreen?
    let loadSampleData: Bool
    let loadMinimalData: Bool
    let disableAnimations: Bool
    let recapSlideIndex: Int

    static let current = LaunchConfiguration(arguments: ProcessInfo.processInfo.arguments)

    init(
        initialScreen: LaunchScreen? = nil,
        loadSampleData: Bool = false,
        loadMinimalData: Bool = false,
        disableAnimations: Bool = false,
        recapSlideIndex: Int = 0
    ) {
        self.initialScreen = initialScreen
        self.loadSampleData = loadSampleData
        self.loadMinimalData = loadMinimalData
        self.disableAnimations = disableAnimations
        self.recapSlideIndex = max(0, recapSlideIndex)
    }

    init(arguments: [String]) {
        var parsedScreen: LaunchScreen?
        var shouldLoadSampleData = false
        var shouldLoadMinimalData = false
        var shouldDisableAnimations = false
        var parsedRecapSlide = 0

        var index = 1
        while index < arguments.count {
            let argument = arguments[index]

            if argument == "-screen", index + 1 < arguments.count {
                let rawValue = arguments[index + 1]
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .lowercased()
                parsedScreen = LaunchScreen(rawValue: rawValue)
                index += 2
                continue
            }

            if argument.hasPrefix("-screen=") {
                let rawValue = String(argument.dropFirst("-screen=".count))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .lowercased()
                parsedScreen = LaunchScreen(rawValue: rawValue)
                index += 1
                continue
            }

            if argument == "-loadSampleData" {
                shouldLoadSampleData = true
            }

            if argument == "-loadMinimalData" {
                shouldLoadMinimalData = true
            }

            if argument == "-noAnimation" {
                shouldDisableAnimations = true
            }

            if argument == "-recapSlide", index + 1 < arguments.count {
                if let parsed = Int(arguments[index + 1].trimmingCharacters(in: .whitespacesAndNewlines)) {
                    parsedRecapSlide = max(0, parsed)
                }
                index += 2
                continue
            }

            if argument.hasPrefix("-recapSlide=") {
                let rawValue = String(argument.dropFirst("-recapSlide=".count))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if let parsed = Int(rawValue) {
                    parsedRecapSlide = max(0, parsed)
                }
                index += 1
                continue
            }

            index += 1
        }

        self.initialScreen = parsedScreen
        self.loadSampleData = shouldLoadSampleData
        self.loadMinimalData = shouldLoadMinimalData
        self.disableAnimations = shouldDisableAnimations
        self.recapSlideIndex = parsedRecapSlide
    }
}

private struct PaTrackAnimationsDisabledKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

extension EnvironmentValues {
    var paTrackAnimationsDisabled: Bool {
        get { self[PaTrackAnimationsDisabledKey.self] }
        set { self[PaTrackAnimationsDisabledKey.self] = newValue }
    }
}
