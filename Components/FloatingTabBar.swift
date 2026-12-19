import SwiftUI

enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case home
    case accounts
    case progress
    case more

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .accounts: return "Accounts"
        case .progress: return "Progress"
        case .more: return "More"
        }
    }

    var iconName: String {
        switch self {
        case .home: return "house.fill"
        case .accounts: return "wallet.pass.fill"
        case .progress: return "chart.xyaxis.line"
        case .more: return "square.grid.2x2.fill"
        }
    }
}

struct FloatingTabBar: View {
    @Binding var selectedTab: AppTab
    @Namespace private var tabNamespace

    var body: some View {
        HStack(spacing: 8) {
            ForEach(AppTab.allCases) { tab in
                tabButton(for: tab)
            }
        }
        .padding(7)
        .background(
            Capsule()
                .fill(AppTheme.darkSurface)
                .shadow(
                    color: AppTheme.floatingShadowColor,
                    radius: AppTheme.floatingShadowRadius,
                    x: 0,
                    y: AppTheme.floatingShadowY
                )
        )
    }

    private func tabButton(for tab: AppTab) -> some View {
        let isSelected = selectedTab == tab

        return Button {
            guard selectedTab != tab else { return }
            Haptics.selection()
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                selectedTab = tab
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: tab.iconName)
                    .font(.system(size: isSelected ? 14 : 16, weight: .semibold))
                    .foregroundStyle(isSelected ? AppTheme.darkSurface : Color.white.opacity(0.68))
                    .frame(width: isSelected ? 32 : 44, height: isSelected ? 32 : 44)
                    .background(
                        Circle()
                            .fill(isSelected ? Color.white : Color.white.opacity(0.08))
                    )

                if isSelected {
                    Text(tab.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .fixedSize()
                        .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .leading)))
                }
            }
            .padding(.leading, isSelected ? 6 : 0)
            .padding(.trailing, isSelected ? 16 : 0)
            .padding(.vertical, isSelected ? 6 : 0)
            .background {
                if isSelected {
                    Capsule()
                        .fill(AppTheme.darkTabActivePill)
                        .matchedGeometryEffect(id: "activeTabPill", in: tabNamespace)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    ZStack {
        AppTheme.background.ignoresSafeArea()
        FloatingTabBar(selectedTab: .constant(.home))
    }
}
