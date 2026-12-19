import SwiftData
import SwiftUI

@main
struct PaTrackApp: App {
    @Environment(\.scenePhase) private var scenePhase

    private let modelContainer: ModelContainer
    private let launchConfiguration: LaunchConfiguration

    init() {
        NotificationScheduler.shared.configureDelegate()

        let configuration = LaunchConfiguration.current
        let container = PersistenceController.shared

        if configuration.loadMinimalData {
            SeedData.seedMinimalDataIfEmpty(in: container.mainContext)
        } else if configuration.loadSampleData {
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
            ContentView(
                initialScreen: launchConfiguration.initialScreen,
                initialRecapSlide: launchConfiguration.recapSlideIndex
            )
                .preferredColorScheme(.light)
                .environment(\.paTrackAnimationsDisabled, launchConfiguration.disableAnimations)
                .task {
                    await NotificationScheduler.shared.rebuild(using: modelContainer)
                }
        }
        .modelContainer(modelContainer)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                let container = modelContainer
                Task.detached(priority: .utility) {
                    await NotificationScheduler.shared.rebuild(using: container)
                }
            }
        }
    }
}
