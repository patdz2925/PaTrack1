import SwiftUI

struct WalletCarouselView: View {
    let accounts: [Account]
    let transactions: [Transaction]
    @Binding var isBalanceHidden: Bool

    @State private var selectedIndex: Int = 0
    @State private var swipeReplayToken: Int = 0
    @State private var hasTriggeredInitialOpen: Bool = false

    private var walletItems: [WalletCardItem] {
        let nonCreditAccounts = accounts
            .filter { !$0.isArchived && !$0.isCreditLine }
            .sorted { lhs, rhs in
                if lhs.sortOrder != rhs.sortOrder {
                    return lhs.sortOrder < rhs.sortOrder
                }
                return lhs.createdAt < rhs.createdAt
            }

        let totalBalance = BalanceCalculator.totalBalance(
            accounts: accounts,
            transactions: transactions
        )

        var items: [WalletCardItem] = [
            WalletCardItem(
                id: "total",
                name: "Total",
                totalLabel: "Total Balance",
                iconName: "wallet.pass.fill",
                balance: totalBalance,
                contentsStyle: .total
            )
        ]

        for account in nonCreditAccounts {
            let balance = BalanceCalculator.balance(for: account, transactions: transactions)
            items.append(
                WalletCardItem(
                    id: account.uuid.uuidString,
                    name: account.name,
                    totalLabel: "Total \(account.name)",
                    iconName: account.iconName,
                    balance: balance,
                    contentsStyle: Self.contentsStyle(for: account)
                )
            )
        }

        return items
    }

    var body: some View {
        let items = walletItems
        let safeIndex = min(max(0, selectedIndex), max(0, items.count - 1))

        VStack(spacing: 10) {
            TabView(selection: $selectedIndex) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    WalletCardView(
                        item: item,
                        isActive: index == safeIndex,
                        isInitialLaunch: !hasTriggeredInitialOpen && index == 0,
                        replayToken: index == safeIndex ? swipeReplayToken : 0,
                        isBalanceHidden: $isBalanceHidden
                    )
                    .padding(.horizontal, AppTheme.screenHorizontalPadding)
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 238)
            .onChange(of: selectedIndex) { _, newValue in
                hasTriggeredInitialOpen = true
                if newValue >= items.count {
                    selectedIndex = max(0, items.count - 1)
                } else {
                    Haptics.selection()
                    swipeReplayToken += 1
                }
            }
            .onChange(of: items.count) { _, newCount in
                if selectedIndex >= newCount {
                    selectedIndex = max(0, newCount - 1)
                }
            }

            if items.count > 1 {
                HStack(spacing: 7) {
                    ForEach(0..<items.count, id: \.self) { index in
                        let isCurrent = index == safeIndex
                        Capsule()
                            .fill(isCurrent ? AppTheme.darkSurface : AppTheme.textTertiary.opacity(0.38))
                            .frame(width: isCurrent ? 20 : 7, height: 7)
                            .animation(.easeInOut(duration: 0.2), value: safeIndex)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Wallet \(safeIndex + 1) of \(items.count)")
            }
        }
    }

    private static func contentsStyle(for account: Account) -> WalletContentsStyle {
        let lower = account.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if lower == "cash" {
            return .cash
        }
        if lower == "gcash" {
            return .gcash
        }
        if lower == "maya savings" {
            return .mayaSavings
        }
        return .custom(colorHex: account.colorHex)
    }
}

#Preview {
    ZStack {
        GlassBackground()
        WalletCarouselView(
            accounts: [],
            transactions: [],
            isBalanceHidden: .constant(false)
        )
    }
}
