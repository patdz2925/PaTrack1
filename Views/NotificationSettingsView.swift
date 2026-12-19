import SwiftData
import SwiftUI
import UIKit
import UserNotifications

struct NotificationSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage(NotificationPreferences.enabledKey)
    private var notificationsEnabled: Bool = false

    @AppStorage(NotificationPreferences.oneDayBeforeKey)
    private var oneDayBefore: Bool = true

    @AppStorage(NotificationPreferences.onDueDayKey)
    private var onDueDay: Bool = true

    @AppStorage(NotificationPreferences.dueReminderMinutesKey)
    private var dueReminderMinutes: Int = NotificationPreferences.defaultDueReminderMinutes

    @AppStorage(NotificationPreferences.dailyLogEnabledKey)
    private var dailyLogEnabled: Bool = false

    @AppStorage(NotificationPreferences.dailyLogMinutesKey)
    private var dailyLogMinutes: Int = NotificationPreferences.defaultDailyLogMinutes

    @AppStorage(NotificationPreferences.hideAmountsKey)
    private var hideAmounts: Bool = true

    @State private var authorizationStatus: UNAuthorizationStatus = .notDetermined
    @State private var scheduledCount: Int = 0
    @State private var isUpdating: Bool = false
    @State private var isSendingTest: Bool = false
    @State private var feedbackTitle: String = ""
    @State private var feedbackMessage: String? = nil

    private var dueTimeBinding: Binding<Date> {
        Binding(
            get: { NotificationPreferences.date(forMinutes: dueReminderMinutes) },
            set: { newDate in
                dueReminderMinutes = NotificationPreferences.minutes(from: newDate)
                triggerRebuild()
            }
        )
    }

    private var dailyTimeBinding: Binding<Date> {
        Binding(
            get: { NotificationPreferences.date(forMinutes: dailyLogMinutes) },
            set: { newDate in
                dailyLogMinutes = NotificationPreferences.minutes(from: newDate)
                triggerRebuild()
            }
        )
    }

    private var masterToggleBinding: Binding<Bool> {
        Binding(
            get: { notificationsEnabled },
            set: { newValue in
                handleMasterToggleChange(newValue)
            }
        )
    }

    var body: some View {
        ZStack {
            GlassBackground()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    headerBar

                    if authorizationStatus == .denied {
                        permissionDeniedBanner
                    }

                    masterToggleCard

                    dueRemindersCard
                        .opacity(notificationsEnabled ? 1.0 : 0.55)
                        .disabled(!notificationsEnabled)

                    dailyReminderCard
                        .opacity(notificationsEnabled ? 1.0 : 0.55)
                        .disabled(!notificationsEnabled)

                    privacyCard
                        .opacity(notificationsEnabled ? 1.0 : 0.55)
                        .disabled(!notificationsEnabled)

                    testNotificationCard

                    scheduleInfoCard
                }
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
        }
        .task {
            await refreshStatus()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task {
                    await refreshStatus()
                    if notificationsEnabled && isAuthorized(authorizationStatus) {
                        await NotificationScheduler.shared.rebuild()
                        scheduledCount = await NotificationScheduler.shared.pendingPaTrackNotificationCount()
                    }
                }
            }
        }
        .onChange(of: oneDayBefore) { _, _ in
            triggerRebuild()
        }
        .onChange(of: onDueDay) { _, _ in
            triggerRebuild()
        }
        .onChange(of: dailyLogEnabled) { _, _ in
            triggerRebuild()
        }
        .onChange(of: hideAmounts) { _, _ in
            triggerRebuild()
        }
        .alert(
            feedbackTitle,
            isPresented: Binding(
                get: { feedbackMessage != nil },
                set: { if !$0 { feedbackMessage = nil } }
            )
        ) {
            if authorizationStatus == .denied {
                Button("Open Settings") {
                    openAppSettings()
                    feedbackMessage = nil
                }
            }
            Button("OK", role: .cancel) {
                feedbackMessage = nil
            }
        } message: {
            Text(feedbackMessage ?? "")
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack {
            RoundIconButton(systemName: "xmark", accessibilityLabel: "Close notifications") {
                dismiss()
            }

            Spacer()

            Text("Notifications")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer()

            Color.clear.frame(width: 44, height: 44)
        }
    }

    // MARK: - Permission Denied Banner

    private var permissionDeniedBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "bell.slash.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(AppTheme.danger)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Notifications Are Disabled in iOS Settings")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(AppTheme.danger)

                    Text("PaTrack does not have permission to send local reminders. Open iOS Settings and turn on Allow Notifications.")
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            Button {
                Haptics.impactLight()
                openAppSettings()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Open iOS Settings")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Capsule().fill(AppTheme.danger))
            }
            .buttonStyle(ScalePressButtonStyle(pressedScale: 0.97))
            .accessibilityLabel("Open iOS Settings for PaTrack")
        }
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    // MARK: - Master Toggle

    private var masterToggleCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: masterToggleBinding) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(AppTheme.accent.opacity(0.14))
                            .frame(width: 40, height: 40)

                        Image(systemName: "bell.badge.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(AppTheme.accent)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Local Due-Date Reminders")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)

                        Text("On-device alerts for installments, PayLater, and Utang.")
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
            }
            .tint(AppTheme.accent)
            .disabled(isUpdating)

            if notificationsEnabled && isAuthorized(authorizationStatus) {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.success)

                    Text(scheduledCount == 1
                        ? "1 reminder scheduled for the next 45 days"
                        : "\(scheduledCount) reminders scheduled for the next 45 days")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .padding(.top, 2)
            }
        }
        .glassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    // MARK: - Due-Date Reminders

    private var dueRemindersCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Due-Date Schedule")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(AppTheme.textSecondary)

            Toggle(isOn: $oneDayBefore) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("1 day before")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Heads-up alert the day before a due date.")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            .tint(AppTheme.accent)

            Divider()

            Toggle(isOn: $onDueDay) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("On the due day")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Reminder on the actual due date.")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            .tint(AppTheme.accent)

            Divider()

            DatePicker(
                selection: dueTimeBinding,
                displayedComponents: .hourAndMinute
            ) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Due reminder time")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Default 9:00 AM")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            .tint(AppTheme.accent)
        }
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    // MARK: - Daily Check-In Reminder

    private var dailyReminderCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Daily Reminder")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(AppTheme.textSecondary)

            Toggle(isOn: $dailyLogEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Log your expenses")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Gentle daily nudge to record the day's spending.")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            .tint(AppTheme.accent)

            if dailyLogEnabled {
                Divider()

                DatePicker(
                    selection: dailyTimeBinding,
                    displayedComponents: .hourAndMinute
                ) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Daily reminder time")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("Default 8:00 PM")
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .tint(AppTheme.accent)
            }
        }
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    // MARK: - Privacy

    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Privacy")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(AppTheme.textSecondary)

            Toggle(isOn: $hideAmounts) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hide amounts in notifications")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Keeps peso figures off your lock screen and banners.")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            .tint(AppTheme.accent)
        }
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    // MARK: - Test Notification

    private var testNotificationCard: some View {
        Button {
            sendTest()
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AppTheme.darkSurface)
                        .frame(width: 40, height: 40)

                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(isSendingTest ? "Scheduling test…" : "Send test notification")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)

                    Text("Fires in 5 seconds (works even while PaTrack is open).")
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer(minLength: 6)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(AppTheme.textTertiary)
            }
        }
        .buttonStyle(ScalePressButtonStyle(pressedScale: 0.97))
        .disabled(isSendingTest)
        .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 14)
        .accessibilityLabel("Send test notification")
    }

    // MARK: - Schedule Info

    private var scheduleInfoCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppTheme.accent)
                .padding(.top, 2)

            Text("Local reminders are scheduled on-device for the next 45 days (up to 60 notifications). Open PaTrack at least once every 2–3 weeks to refresh upcoming schedules.")
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 18, padding: 14)
    }

    // MARK: - Actions

    private func handleMasterToggleChange(_ turnOn: Bool) {
        guard !isUpdating else { return }
        Haptics.selection()

        if !turnOn {
            notificationsEnabled = false
            isUpdating = true
            Task {
                await NotificationScheduler.shared.rebuild()
                scheduledCount = await NotificationScheduler.shared.pendingPaTrackNotificationCount()
                isUpdating = false
            }
            return
        }

        isUpdating = true
        Task {
            let status = await NotificationScheduler.shared.requestAuthorization()
            authorizationStatus = status

            if isAuthorized(status) {
                notificationsEnabled = true
                await NotificationScheduler.shared.rebuild()
                scheduledCount = await NotificationScheduler.shared.pendingPaTrackNotificationCount()
            } else {
                notificationsEnabled = false
                feedbackTitle = "Notifications Disabled"
                feedbackMessage = "Enable notifications for PaTrack in iOS Settings to receive due-date reminders."
            }
            isUpdating = false
        }
    }

    private func triggerRebuild() {
        guard notificationsEnabled else { return }
        Task {
            await NotificationScheduler.shared.rebuild()
            scheduledCount = await NotificationScheduler.shared.pendingPaTrackNotificationCount()
        }
    }

    private func sendTest() {
        guard !isSendingTest else { return }
        Haptics.impactLight()
        isSendingTest = true

        Task {
            let result = await NotificationScheduler.shared.sendTestNotification()
            authorizationStatus = await NotificationScheduler.shared.authorizationStatus()
            isSendingTest = false

            switch result {
            case .success:
                feedbackTitle = "Test Scheduled"
                feedbackMessage = "A test notification will appear in 5 seconds."
            case .failure(let error):
                feedbackTitle = "Could Not Send Test"
                feedbackMessage = error.localizedDescription
            }
        }
    }

    private func refreshStatus() async {
        authorizationStatus = await NotificationScheduler.shared.authorizationStatus()
        scheduledCount = await NotificationScheduler.shared.pendingPaTrackNotificationCount()
    }

    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        openURL(url)
    }

    private func isAuthorized(_ status: UNAuthorizationStatus) -> Bool {
        switch status {
        case .authorized, .provisional, .ephemeral:
            return true
        default:
            return false
        }
    }
}

#Preview {
    NotificationSettingsView()
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}
