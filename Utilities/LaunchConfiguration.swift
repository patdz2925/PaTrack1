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
}

struct LaunchConfiguration: Equatable, Sendable {
    let initialScreen: LaunchScreen?
    let loadSampleData: Bool
    let disableAnimations: Bool

    static let current = LaunchConfiguration(arguments: ProcessInfo.processInfo.arguments)

    init(
        initialScreen: LaunchScreen? = nil,
        loadSampleData: Bool = false,
        disableAnimations: Bool = false
    ) {
        self.initialScreen = initialScreen
        self.loadSampleData = loadSampleData
        self.disableAnimations = disableAnimations
    }

    init(arguments: [String]) {
        var parsedScreen: LaunchScreen?
        var shouldLoadSampleData = false
        var shouldDisableAnimations = false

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

            if argument == "-noAnimation" {
                shouldDisableAnimations = true
            }

            index += 1
        }

        self.initialScreen = parsedScreen
        self.loadSampleData = shouldLoadSampleData
        self.disableAnimations = shouldDisableAnimations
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
