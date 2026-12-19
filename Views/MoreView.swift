import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct MoreView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Debt.createdAt, order: .reverse) private var debts: [Debt]
    @Query(sort: \Installment.createdAt, order: .reverse) private var installments: [Installment]

    @AppStorage("PaTrack.lastExportISOString") private var lastExportISOString: String = ""
    @AppStorage(NotificationPreferences.enabledKey) private var notificationsEnabled: Bool = false
    @AppStorage(NotificationPreferences.dueReminderMinutesKey) private var dueReminderMinutes: Int = NotificationPreferences.defaultDueReminderMinutes

    @State private var isShowingRecapPicker: Bool = false
    @State private var isShowingNotificationsSettings: Bool = false
    @State private var sharePayload: ShareSheetPayload? = nil
    @State private var isShowingFileImporter: Bool = false
    @State private var pendingBackupImport: BackupImporter.PendingBackup? = nil
    @State private var isImporting: Bool = false
    @State private var importSummaryMessage: String? = nil
    @State private var backupErrorTitle: String = "Export Failed"
    @State private var backupErrorMessage: String? = nil

    private var hasAnyData: Bool {
        !accounts.isEmpty || !transactions.isEmpty || !debts.isEmpty || !installments.isEmpty
    }

    private var hasActivityData: Bool {
        !transactions.isEmpty || !debts.isEmpty || !installments.isEmpty
    }

    private var lastExportDate: Date? {
        guard !lastExportISOString.isEmpty else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: lastExportISOString)
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: AppTheme.sectionSpacing) {
                Text("More")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.top, 8)

                recapsSection

                notificationsSection

                backupSection

                shortcutGuideCard

                aboutCard
            }
            .padding(.horizontal, AppTheme.screenHorizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, AppTheme.floatingTabBarClearance)
        }
        .background(GlassBackground())
        .sheet(isPresented: $isShowingRecapPicker) {
            RecapPickerView()
        }
        .sheet(isPresented: $isShowingNotificationsSettings) {
            NotificationSettingsView()
        }
        .sheet(item: $sharePayload) { payload in
            ActivityShareSheet(activityItems: payload.items) { completed in
                if completed {
                    recordExportDate()
                    Haptics.notifySuccess()
                }
            }
        }
        .fileImporter(
            isPresented: $isShowingFileImporter,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleSelectedImportFile(result)
        }
        .confirmationDialog(
            "Import JSON backup?",
            isPresented: Binding(
                get: { pendingBackupImport != nil },
                set: { if !$0 { pendingBackupImport = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Import & Merge") {
                if let pending = pendingBackupImport {
                    confirmImport(pending)
                }
                pendingBackupImport = nil
            }
            .disabled(isImporting)

            Button("Cancel", role: .cancel) {
                pendingBackupImport = nil
            }
        } message: {
            if let pending = pendingBackupImport {
                let p = pending.payload
                Text("Restore from \"\(pending.fileName)\"? Found \(p.accounts.count) accounts, \(p.transactions.count) transactions, \(p.debts.count) utang, and \(p.installments.count) installments. Existing records will be kept and duplicates skipped.")
            }
        }
        .alert(
            "Import Complete",
            isPresented: Binding(
                get: { importSummaryMessage != nil },
                set: { if !$0 { importSummaryMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                importSummaryMessage = nil
            }
        } message: {
            Text(importSummaryMessage ?? "")
        }
        .alert(
            backupErrorTitle,
            isPresented: Binding(
                get: { backupErrorMessage != nil },
                set: { if !$0 { backupErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                backupErrorMessage = nil
            }
        } message: {
            Text(backupErrorMessage ?? "An unexpected error occurred.")
        }
    }

    // MARK: - Recaps Section

    private var availableRecapCount: Int {
        RecapCalculator.availableMonths(from: transactions).count
    }

    private var recapsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Stories")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(AppTheme.textSecondary)

            Button {
                Haptics.impactLight()
                isShowingRecapPicker = true
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "#0E0E0E"), Color(hex: "#1E3A8A")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 44, height: 44)

                        Image(systemName: "sparkles")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(Color(hex: "#4C9BFF"))
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Recaps")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)

                        Text(
                            availableRecapCount == 0
                                ? "Monthly money stories appear once you log entries"
                                : (availableRecapCount == 1
                                    ? "1 monthly story ready to play"
                                    : "\(availableRecapCount) monthly stories ready to play")
                        )
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    }

                    Spacer(minLength: 6)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }
            .buttonStyle(ScalePressButtonStyle(pressedScale: 0.98))
            .glassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)
            .accessibilityLabel("Monthly Recaps")
        }
    }

    // MARK: - Notifications Section

    private var notificationsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Reminders")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(AppTheme.textSecondary)

            Button {
                Haptics.impactLight()
                isShowingNotificationsSettings = true
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(hex: "#8B5CF6").opacity(0.14))
                            .frame(width: 44, height: 44)

                        Image(systemName: notificationsEnabled ? "bell.badge.fill" : "bell.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Color(hex: "#8B5CF6"))
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Notifications")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)

                        Text(
                            notificationsEnabled
                                ? "On · Due reminders at \(NotificationPreferences.formattedTime(forMinutes: dueReminderMinutes))"
                                : "Off · Local alerts for bills, PayLater & Utang"
                        )
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    }

                    Spacer(minLength: 6)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }
            .buttonStyle(ScalePressButtonStyle(pressedScale: 0.98))
            .glassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)
            .accessibilityLabel("Notification settings")
        }
    }

    // MARK: - Backup Section

    private var backupSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Backup")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(AppTheme.textSecondary)

            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(AppTheme.accent.opacity(0.13))
                            .frame(width: 44, height: 44)

                        Image(systemName: "externaldrive.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(AppTheme.accent)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Backup & Restore")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)

                        Text("Save offline copies or merge a JSON backup.")
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }

                dataSummaryGrid

                if !hasAnyData {
                    emptyDataNotice(
                        title: "No data to export yet",
                        message: "Add accounts, transactions, Utang, or installments first — or restore from a JSON backup below."
                    )
                } else if !hasActivityData {
                    emptyDataNotice(
                        title: "Only starter accounts saved",
                        message: "You have no transactions, Utang, or installments yet, but you can still export your accounts or import a backup."
                    )
                }

                VStack(spacing: 10) {
                    backupActionButton(
                        title: "Export CSV",
                        subtitle: "Transactions & accounts spreadsheets (.csv)",
                        systemName: "tablecells.fill",
                        trailingIcon: "square.and.arrow.up",
                        tint: AppTheme.accent,
                        isEnabled: hasAnyData
                    ) {
                        handleCSVExport()
                    }

                    backupActionButton(
                        title: "Export JSON",
                        subtitle: "Full backup with Utang & installments (.json)",
                        systemName: "doc.text.fill",
                        trailingIcon: "square.and.arrow.up",
                        tint: AppTheme.darkSurface,
                        isEnabled: hasAnyData
                    ) {
                        handleJSONExport()
                    }

                    backupActionButton(
                        title: isImporting ? "Importing…" : "Import JSON backup",
                        subtitle: "Merge records from a PaTrack JSON file",
                        systemName: "square.and.arrow.down.fill",
                        trailingIcon: "folder",
                        tint: AppTheme.success,
                        isEnabled: !isImporting
                    ) {
                        isShowingFileImporter = true
                    }
                }

                Divider()

                lastExportRow
            }
            .glassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)
        }
    }

    private var dataSummaryGrid: some View {
        HStack(spacing: 8) {
            countChip(label: "Accounts", count: accounts.count)
            countChip(label: "Entries", count: transactions.count)
            countChip(label: "Utang", count: debts.count)
            countChip(label: "Plans", count: installments.count)
        }
    }

    private func countChip(label: String, count: Int) -> some View {
        VStack(spacing: 2) {
            Text("\(count)")
                .font(.system(size: 15, weight: .bold).monospacedDigit())
                .foregroundStyle(AppTheme.textPrimary)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.55))
        )
    }

    private func emptyDataNotice(title: String, message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "tray.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppTheme.accent)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)

                Text(message)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(AppTheme.accent.opacity(0.08))
        )
    }

    private func backupActionButton(
        title: String,
        subtitle: String,
        systemName: String,
        trailingIcon: String,
        tint: Color,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            Haptics.impactLight()
            action()
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(isEnabled ? tint : AppTheme.textTertiary.opacity(0.35))
                        .frame(width: 40, height: 40)

                    Image(systemName: systemName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(isEnabled ? AppTheme.textPrimary : AppTheme.textTertiary)

                    Text(subtitle)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                Spacer(minLength: 6)

                Image(systemName: trailingIcon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isEnabled ? AppTheme.accent : AppTheme.textTertiary)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white.opacity(0.65))
            )
        }
        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.97))
        .disabled(!isEnabled)
        .accessibilityLabel(title)
    }

    private var lastExportRow: some View {
        HStack(spacing: 8) {
            Image(systemName: lastExportDate == nil ? "clock" : "checkmark.circle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(lastExportDate == nil ? AppTheme.textTertiary : AppTheme.success)

            if let date = lastExportDate {
                Text("Last exported \(date.formatted(date: .abbreviated, time: .shortened))")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            } else {
                Text("Not exported yet")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer()
        }
    }

    // MARK: - Secondary Cards

    private var shortcutGuideCard: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(AppTheme.success.opacity(0.13))
                    .frame(width: 44, height: 44)

                Image(systemName: "bolt.circle.fill")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(AppTheme.success)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("Control Center Quick-Add")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)

                Text("Add the \"Add Expense\" shortcut via Control Center -> Add a Control -> Shortcuts to log expenses without opening PaTrack.")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer(minLength: 0)
        }
        .glassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)
    }

    private var aboutCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("PaTrack")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)

                Text("Offline on-device budget tracker · PHP (₱) · Version 1.0")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer()
        }
        .glassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)
    }

    // MARK: - Export & Import Actions

    private func handleCSVExport() {
        do {
            let urls = try BackupExporter.exportCSVFiles(
                accounts: accounts,
                transactions: transactions
            )
            sharePayload = ShareSheetPayload(items: urls)
        } catch {
            backupErrorTitle = "Export Failed"
            backupErrorMessage = error.localizedDescription
        }
    }

    private func handleJSONExport() {
        do {
            let url = try BackupExporter.exportJSONFile(
                accounts: accounts,
                transactions: transactions,
                debts: debts,
                installments: installments
            )
            sharePayload = ShareSheetPayload(items: [url])
        } catch {
            backupErrorTitle = "Export Failed"
            backupErrorMessage = error.localizedDescription
        }
    }

    private func handleSelectedImportFile(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            do {
                let pending = try BackupImporter.loadBackup(from: url)
                pendingBackupImport = pending
            } catch {
                backupErrorTitle = "Import Failed"
                backupErrorMessage = error.localizedDescription
            }
        case .failure(let error):
            backupErrorTitle = "Import Failed"
            backupErrorMessage = error.localizedDescription
        }
    }

    private func confirmImport(_ pending: BackupImporter.PendingBackup) {
        guard !isImporting else { return }
        isImporting = true

        do {
            let summary = try BackupImporter.merge(payload: pending.payload, into: modelContext)
            isImporting = false
            importSummaryMessage = summary.readableDescription
            Haptics.notifySuccess()
        } catch {
            isImporting = false
            backupErrorTitle = "Import Failed"
            backupErrorMessage = error.localizedDescription
        }
    }

    private func recordExportDate() {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        lastExportISOString = formatter.string(from: Date())
    }
}

#Preview("With Data") {
    MoreView()
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}

#Preview("Empty") {
    MoreView()
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: false))
}
