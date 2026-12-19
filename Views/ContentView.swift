import SwiftData
import SwiftUI

struct ContentView: View {
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]

    let initialScreen: LaunchScreen?
    let initialRecapSlide: Int

    @State private var selectedTab: AppTab
    @State private var progressSegment: ProgressSegment
    @State private var isShowingTransactionsList: Bool = false
    @State private var selectedDebtForDetail: Debt? = nil
    @State private var isShowingLaunchAddTransaction: Bool = false
    @State private var isShowingLaunchRecap: Bool = false
    @State private var hasAppliedLaunchRoute: Bool = false

    init(initialScreen: LaunchScreen? = nil, initialRecapSlide: Int = 0) {
        self.initialScreen = initialScreen
        self.initialRecapSlide = max(0, initialRecapSlide)
        _selectedTab = State(initialValue: Self.defaultTab(for: initialScreen))
        _progressSegment = State(initialValue: initialScreen == .installments ? .installments : .utang)
        _isShowingLaunchRecap = State(initialValue: initialScreen == .recap)
    }

    private var launchRecapData: RecapMonthData? {
        if let currentData = RecapCalculator.calculate(for: Date(), transactions: transactions) {
            return currentData
        }
        if let latestSummary = RecapCalculator.availableMonths(from: transactions).first {
            return RecapCalculator.calculate(for: latestSummary.monthStart, transactions: transactions)
        }
        return nil
    }

    private var shouldShowFloatingTabBar: Bool {
        !isShowingTransactionsList && selectedDebtForDetail == nil
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            GlassBackground()

            activeTabView
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if shouldShowFloatingTabBar && !isShowingLaunchRecap {
                FloatingTabBar(selectedTab: $selectedTab)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if isShowingLaunchRecap {
                RecapStoryView(
                    data: launchRecapData,
                    initialSlideIndex: initialRecapSlide
                ) {
                    isShowingLaunchRecap = false
                }
                .zIndex(100)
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
            case .utang:
                selectedTab = .progress
                progressSegment = .utang
            case .installments:
                selectedTab = .progress
                progressSegment = .installments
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
            NavigationStack {
                UtangInstallmentsView(
                    selectedSegment: $progressSegment,
                    shouldScrollToObligations: initialScreen == .utang || initialScreen == .installments
                ) { debt in
                    selectedDebtForDetail = debt
                }
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(item: $selectedDebtForDetail) { debt in
                    DebtDetailView(debt: debt)
                }
            }
        case .more:
            MoreView()
        }
    }

    private static func defaultTab(for screen: LaunchScreen?) -> AppTab {
        guard let screen else { return .home }

        switch screen {
        case .home, .addTransaction, .transactions, .recap:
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

#Preview("Utang") {
    ContentView(initialScreen: .utang)
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}

#Preview("Installments") {
    ContentView(initialScreen: .installments)
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}
