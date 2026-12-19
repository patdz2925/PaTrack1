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
        .background {
            ZStack {
                Capsule().fill(.regularMaterial)
                Capsule().fill(AppTheme.darkSurface.opacity(0.78))
                Capsule().fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.14), Color.clear],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }
            .shadow(
                color: AppTheme.floatingShadowColor,
                radius: AppTheme.floatingShadowRadius,
                x: 0,
                y: AppTheme.floatingShadowY
            )
        }
        .overlay(
            Capsule()
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.32),
                            Color.white.opacity(0.10),
                            Color.white.opacity(0.04)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
                .allowsHitTesting(false)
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
                    .foregroundStyle(isSelected ? AppTheme.darkSurface : Color.white.opacity(0.74))
                    .frame(width: isSelected ? 32 : 44, height: isSelected ? 32 : 44)
                    .background(
                        Circle()
                            .fill(isSelected ? Color.white : Color.white.opacity(0.10))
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
                        .fill(Color.white.opacity(0.18))
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.6)
                        )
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
        GlassBackground()
        FloatingTabBar(selectedTab: .constant(.home))
    }
}
