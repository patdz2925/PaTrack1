import SwiftData
import SwiftUI

struct MoreView: View {
    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Debt.createdAt, order: .reverse) private var debts: [Debt]
    @Query(sort: \Installment.createdAt, order: .reverse) private var installments: [Installment]

    @AppStorage("PaTrack.lastExportISOString") private var lastExportISOString: String = ""

    @State private var sharePayload: ShareSheetPayload? = nil
    @State private var exportErrorMessage: String? = nil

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

                backupSection

                upcomingShortcutCard

                aboutCard
            }
            .padding(.horizontal, AppTheme.screenHorizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, AppTheme.floatingTabBarClearance)
        }
        .background(AppTheme.background.ignoresSafeArea())
        .sheet(item: $sharePayload) { payload in
            ActivityShareSheet(activityItems: payload.items) { completed in
                if completed {
                    recordExportDate()
                    Haptics.notifySuccess()
                }
            }
        }
        .alert(
            "Export Failed",
            isPresented: Binding(
                get: { exportErrorMessage != nil },
                set: { if !$0 { exportErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                exportErrorMessage = nil
            }
        } message: {
            Text(exportErrorMessage ?? "An unexpected error occurred while creating your backup.")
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
                        Text("Export Your Data")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)

                        Text("Save offline copies to Files or Google Drive.")
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }

                dataSummaryGrid

                if !hasAnyData {
                    emptyDataNotice(
                        title: "No data to export yet",
                        message: "Add accounts, transactions, Utang, or installments first, then return here to save a backup."
                    )
                } else if !hasActivityData {
                    emptyDataNotice(
                        title: "Only starter accounts saved",
                        message: "You have no transactions, Utang, or installments yet, but you can still export your accounts."
                    )
                }

                VStack(spacing: 10) {
                    exportActionButton(
                        title: "Export CSV",
                        subtitle: "Transactions & accounts spreadsheets (.csv)",
                        systemName: "tablecells.fill",
                        tint: AppTheme.accent,
                        isEnabled: hasAnyData
                    ) {
                        handleCSVExport()
                    }

                    exportActionButton(
                        title: "Export JSON",
                        subtitle: "Full backup with Utang & installments (.json)",
                        systemName: "doc.text.fill",
                        tint: AppTheme.darkSurface,
                        isEnabled: hasAnyData
                    ) {
                        handleJSONExport()
                    }
                }

                Divider()

                lastExportRow
            }
            .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)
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
                .fill(AppTheme.subtleFill)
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

    private func exportActionButton(
        title: String,
        subtitle: String,
        systemName: String,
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

                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isEnabled ? AppTheme.accent : AppTheme.textTertiary)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(AppTheme.background)
            )
        }
        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.97))
        .disabled(!isEnabled)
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

    private var upcomingShortcutCard: some View {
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
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)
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
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)
    }

    // MARK: - Export Actions

    private func handleCSVExport() {
        do {
            let urls = try BackupExporter.exportCSVFiles(
                accounts: accounts,
                transactions: transactions
            )
            sharePayload = ShareSheetPayload(items: urls)
        } catch {
            exportErrorMessage = error.localizedDescription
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
            exportErrorMessage = error.localizedDescription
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
