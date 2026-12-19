import SwiftData
import SwiftUI

struct TransactionsListView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Account.sortOrder) private var accounts: [Account]

    var showsBackButton: Bool = true
    var onBack: (() -> Void)? = nil

    @State private var searchText: String = ""
    @State private var selectedKindFilter: KindFilter = .all
    @State private var selectedAccountUUID: UUID? = nil

    @State private var editingExpenseOrIncome: Transaction? = nil
    @State private var editingTransfer: Transaction? = nil
    @State private var isShowingAddSheet: Bool = false
    @State private var pendingDeleteTransaction: Transaction? = nil
    @State private var pendingDeleteLinkInfo: TransactionLinkInfo = .none
    @State private var saveErrorMessage: String? = nil

    private enum KindFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case expense = "Expense"
        case income = "Income"
        case transfer = "Transfer"

        var id: String { rawValue }

        func matches(_ kind: TransactionKind) -> Bool {
            switch self {
            case .all: return true
            case .expense: return kind == .expense
            case .income: return kind == .income
            case .transfer: return kind == .transfer
            }
        }
    }

    private struct DayGroup: Identifiable {
        let dayStart: Date
        let title: String
        let transactions: [Transaction]

        var id: Date { dayStart }
    }

    private var filteredTransactions: [Transaction] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return transactions.filter { transaction in
            guard selectedKindFilter.matches(transaction.kind) else {
                return false
            }

            if let selectedAccountUUID {
                let matchesSource = transaction.account?.uuid == selectedAccountUUID
                let matchesDestination = transaction.destinationAccountUUID == selectedAccountUUID
                guard matchesSource || matchesDestination else {
                    return false
                }
            }

            if !query.isEmpty {
                let matchesNote = transaction.note.lowercased().contains(query)
                let matchesTitle = transaction.title.lowercased().contains(query)
                let matchesCategory = transaction.categoryDisplayName.lowercased().contains(query)
                let matchesAccount = transaction.accountSubtitle(accounts: accounts).lowercased().contains(query)
                return matchesNote || matchesTitle || matchesCategory || matchesAccount
            }

            return true
        }
    }

    private var groupedDays: [DayGroup] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: filteredTransactions) { transaction in
            calendar.startOfDay(for: transaction.date)
        }

        return grouped
            .map { dayStart, items in
                let sortedItems = items.sorted { lhs, rhs in
                    if lhs.date != rhs.date {
                        return lhs.date > rhs.date
                    }
                    return lhs.createdAt > rhs.createdAt
                }
                return DayGroup(
                    dayStart: dayStart,
                    title: Self.dayHeaderTitle(for: dayStart, calendar: calendar),
                    transactions: sortedItems
                )
            }
            .sorted { $0.dayStart > $1.dayStart }
    }

    private var hasActiveFilters: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || selectedKindFilter != .all
            || selectedAccountUUID != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                topBar
                searchBar
                kindFilterRow
                if !accounts.isEmpty {
                    accountFilterRow
                }
            }
            .padding(.horizontal, AppTheme.screenHorizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, 10)

            if groupedDays.isEmpty {
                emptyStateView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(groupedDays) { group in
                        Section {
                            ForEach(group.transactions) { transaction in
                                TransactionRowView(
                                    transaction: transaction,
                                    accounts: accounts
                                )
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    Haptics.impactLight()
                                    openEditor(for: transaction)
                                }
                                .contextMenu {
                                    Button {
                                        openEditor(for: transaction)
                                    } label: {
                                        Label("Edit", systemImage: "pencil")
                                    }

                                    Button(role: .destructive) {
                                        requestDelete(for: transaction)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                                .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button {
                                        Haptics.impactLight()
                                        requestDelete(for: transaction)
                                    } label: {
                                        Label("Delete", systemImage: "trash.fill")
                                    }
                                    .tint(AppTheme.danger)
                                }
                            }
                        } header: {
                            HStack {
                                Text(group.title)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(AppTheme.textSecondary)
                                Spacer()
                                Text("\(group.transactions.count)")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(AppTheme.textTertiary)
                            }
                            .padding(.horizontal, 4)
                            .padding(.top, 6)
                            .padding(.bottom, 2)
                            .textCase(nil)
                        }
                        .listSectionSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(Color.clear)
            }
        }
        .background(GlassBackground())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $isShowingAddSheet) {
            AddTransactionSheet(initialKind: .expense)
        }
        .sheet(item: $editingExpenseOrIncome) { transaction in
            AddTransactionSheet(editingTransaction: transaction)
        }
        .sheet(item: $editingTransfer) { transaction in
            TransferSheet(editingTransaction: transaction)
        }
        .confirmationDialog(
            TransactionDeletionHelper.confirmationTitle(for: pendingDeleteLinkInfo),
            isPresented: Binding(
                get: { pendingDeleteTransaction != nil },
                set: { if !$0 { pendingDeleteTransaction = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(TransactionDeletionHelper.confirmButtonTitle(for: pendingDeleteLinkInfo), role: .destructive) {
                if let target = pendingDeleteTransaction {
                    deleteTransaction(target)
                }
                pendingDeleteTransaction = nil
            }
            Button("Cancel", role: .cancel) {
                pendingDeleteTransaction = nil
            }
        } message: {
            if let target = pendingDeleteTransaction {
                Text(TransactionDeletionHelper.confirmationMessage(for: target, linkInfo: pendingDeleteLinkInfo))
            }
        }
        .alert(
            "Could Not Delete",
            isPresented: Binding(
                get: { saveErrorMessage != nil },
                set: { if !$0 { saveErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { saveErrorMessage = nil }
        } message: {
            Text(saveErrorMessage ?? "An unexpected error occurred while deleting the transaction.")
        }
    }

    // MARK: - Header & Filters

    private var topBar: some View {
        HStack {
            if showsBackButton {
                RoundIconButton(
                    systemName: "arrow.left",
                    accessibilityLabel: "Back"
                ) {
                    if let onBack {
                        onBack()
                    } else {
                        dismiss()
                    }
                }
            } else {
                Color.clear
                    .frame(width: 44, height: 44)
            }

            Spacer()

            Text("Transactions")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer()

            RoundIconButton(
                systemName: "plus",
                accessibilityLabel: "Add transaction"
            ) {
                isShowingAddSheet = true
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)

            TextField("Search notes or categories", text: $searchText)
                .font(.system(size: 15))
                .foregroundStyle(AppTheme.textPrimary)
                .autocorrectionDisabled()
                .submitLabel(.search)

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .glassCardSurface(cornerRadius: 18)
    }

    private var kindFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(KindFilter.allCases) { filter in
                    let isSelected = selectedKindFilter == filter
                    Button {
                        Haptics.selection()
                        selectedKindFilter = filter
                    } label: {
                        Text(filter.rawValue)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(isSelected ? .white : AppTheme.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .glassPill(isSelected: isSelected)
                    }
                    .buttonStyle(ScalePressButtonStyle(pressedScale: 0.95))
                }
            }
            .padding(.vertical, 2)
        }
    }

    private var accountFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                accountFilterChip(title: "All Accounts", accountUUID: nil)

                ForEach(accounts) { account in
                    accountFilterChip(
                        title: account.isArchived ? "\(account.name) (Archived)" : account.name,
                        accountUUID: account.uuid
                    )
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func accountFilterChip(title: String, accountUUID: UUID?) -> some View {
        let isSelected = selectedAccountUUID == accountUUID

        return Button {
            Haptics.selection()
            selectedAccountUUID = accountUUID
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isSelected ? .white : AppTheme.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background {
                    if isSelected {
                        Capsule().fill(AppTheme.accent)
                    } else {
                        ZStack {
                            Capsule().fill(.ultraThinMaterial)
                            Capsule().fill(Color.white.opacity(0.35))
                        }
                    }
                }
                .overlay(
                    Capsule()
                        .strokeBorder(
                            Color.white.opacity(isSelected ? 0.25 : 0.55),
                            lineWidth: 0.7
                        )
                        .allowsHitTesting(false)
                )
        }
        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.95))
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(AppTheme.accent.opacity(0.12))
                    .frame(width: 56, height: 56)

                Image(systemName: hasActiveFilters ? "line.3.horizontal.decrease.circle.fill" : "tray.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
            }

            VStack(spacing: 4) {
                Text(hasActiveFilters ? "No matching transactions" : "No transactions yet")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)

                Text(
                    hasActiveFilters
                        ? "Try adjusting your search or filter selections."
                        : "Tap the + button above to add your first expense or income."
                )
                .font(.system(size: 13))
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
            }

            if hasActiveFilters {
                Button {
                    Haptics.selection()
                    searchText = ""
                    selectedKindFilter = .all
                    selectedAccountUUID = nil
                } label: {
                    Text("Reset Filters")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(AppTheme.darkSurface))
                }
                .buttonStyle(ScalePressButtonStyle())
            } else {
                Button {
                    Haptics.impactLight()
                    isShowingAddSheet = true
                } label: {
                    Text("Add Transaction")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(AppTheme.darkSurface))
                }
                .buttonStyle(ScalePressButtonStyle())
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 8)
        .padding(.horizontal, AppTheme.screenHorizontalPadding)
    }

    // MARK: - Actions

    private func openEditor(for transaction: Transaction) {
        if transaction.kind == .transfer {
            editingTransfer = transaction
        } else {
            editingExpenseOrIncome = transaction
        }
    }

    private func requestDelete(for transaction: Transaction) {
        pendingDeleteLinkInfo = TransactionDeletionHelper.linkInfo(for: transaction, in: modelContext)
        pendingDeleteTransaction = transaction
    }

    private func deleteTransaction(_ transaction: Transaction) {
        do {
            try TransactionDeletionHelper.delete(transaction: transaction, in: modelContext)
            Haptics.impactLight()
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }

    private static func dayHeaderTitle(for dayStart: Date, calendar: Calendar) -> String {
        if calendar.isDateInToday(dayStart) {
            return "Today"
        }
        if calendar.isDateInYesterday(dayStart) {
            return "Yesterday"
        }
        return dayStart.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year())
    }
}

#Preview {
    NavigationStack {
        TransactionsListView()
    }
    .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}
