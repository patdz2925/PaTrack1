import SwiftData
import SwiftUI

@main
struct PaTrackApp: App {
    private let modelContainer: ModelContainer
    private let launchConfiguration: LaunchConfiguration

    init() {
        let configuration = LaunchConfiguration.current
        let container = PersistenceController.shared

        if configuration.loadSampleData {
            SeedData.seedSampleDataIfEmpty(in: container.mainContext)
        } else {
            SeedData.seedDefaultAccountsIfNeeded(in: container.mainContext)
            SeedData.ensureMayaAndPayLaterIfNeeded(in: container.mainContext)
        }

        self.launchConfiguration = configuration
        self.modelContainer = container
    }

    var body: some Scene {
        WindowGroup {
            ContentView(initialScreen: launchConfiguration.initialScreen)
                .preferredColorScheme(.light)
                .environment(\.paTrackAnimationsDisabled, launchConfiguration.disableAnimations)
        }
        .modelContainer(modelContainer)
    }
}
