import SwiftData
import SwiftUI

struct ContentView: View {
    let initialScreen: LaunchScreen?
    @State private var selectedTab: AppTab

    init(initialScreen: LaunchScreen? = nil) {
        self.initialScreen = initialScreen
        _selectedTab = State(initialValue: Self.defaultTab(for: initialScreen))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            AppTheme.background
                .ignoresSafeArea()

            activeTabView
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            FloatingTabBar(selectedTab: $selectedTab)
                .padding(.horizontal, 20)
                .padding(.bottom, 10)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    @ViewBuilder
    private var activeTabView: some View {
        switch selectedTab {
        case .home:
            HomeView()
        case .accounts:
            AccountsPlaceholderView()
        case .progress:
            ProgressPlaceholderView()
        case .more:
            MorePlaceholderView()
        }
    }

    private static func defaultTab(for screen: LaunchScreen?) -> AppTab {
        guard let screen else { return .home }

        switch screen {
        case .home, .addTransaction, .transactions:
            return .home
        case .accounts:
            return .accounts
        case .progress, .analytics, .utang, .installments:
            return .progress
        case .more:
            return .more
        }
    }
}

#Preview("Home") {
    ContentView(initialScreen: .home)
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}

#Preview("Progress") {
    ContentView(initialScreen: .progress)
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}
