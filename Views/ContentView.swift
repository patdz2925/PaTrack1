import SwiftData
import SwiftUI

struct ContentView: View {
    let initialScreen: LaunchScreen?

    @State private var selectedTab: AppTab
    @State private var isShowingTransactionsList: Bool = false
    @State private var isShowingLaunchAddTransaction: Bool = false
    @State private var hasAppliedLaunchRoute: Bool = false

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

            if !isShowingTransactionsList {
                FloatingTabBar(selectedTab: $selectedTab)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .sheet(isPresented: $isShowingLaunchAddTransaction) {
            AddTransactionSheet(initialKind: .expense)
        }
        .onAppear {
            guard !hasAppliedLaunchRoute else { return }
            hasAppliedLaunchRoute = true
            switch initialScreen {
            case .addTransaction:
                isShowingLaunchAddTransaction = true
            case .transactions:
                isShowingTransactionsList = true
            default:
                break
            }
        }
    }

    @ViewBuilder
    private var activeTabView: some View {
        switch selectedTab {
        case .home:
            NavigationStack {
                HomeView {
                    isShowingTransactionsList = true
                }
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(isPresented: $isShowingTransactionsList) {
                    TransactionsListView(showsBackButton: true) {
                        isShowingTransactionsList = false
                    }
                }
            }
        case .accounts:
            AccountsView()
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

#Preview("Transactions") {
    ContentView(initialScreen: .transactions)
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}

#Preview("Accounts") {
    ContentView(initialScreen: .accounts)
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}
