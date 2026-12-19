import Foundation
import SwiftData
import UserNotifications

// MARK: - Notification Preferences (AppStorage / UserDefaults Keys)

enum NotificationPreferences {
    static let enabledKey = "PaTrack.notifications.enabled"
    static let oneDayBeforeKey = "PaTrack.notifications.oneDayBefore"
    static let onDueDayKey = "PaTrack.notifications.onDueDay"
    static let dueReminderMinutesKey = "PaTrack.notifications.dueReminderMinutes"
    static let dailyLogEnabledKey = "PaTrack.notifications.dailyLogEnabled"
    static let dailyLogMinutesKey = "PaTrack.notifications.dailyLogMinutes"
    static let hideAmountsKey = "PaTrack.notifications.hideAmounts"

    /// Default 9:00 AM (540 minutes since midnight).
    static let defaultDueReminderMinutes = 9 * 60
    /// Default 8:00 PM (1200 minutes since midnight).
    static let defaultDailyLogMinutes = 20 * 60

    struct Snapshot: Sendable {
        let isEnabled: Bool
        let oneDayBefore: Bool
        let onDueDay: Bool
        let dueReminderMinutes: Int
        let dailyLogEnabled: Bool
        let dailyLogMinutes: Int
        let hideAmounts: Bool

        var dueHour: Int { min(max(dueReminderMinutes / 60, 0), 23) }
        var dueMinute: Int { min(max(dueReminderMinutes % 60, 0), 59) }
        var dailyHour: Int { min(max(dailyLogMinutes / 60, 0), 23) }
        var dailyMinute: Int { min(max(dailyLogMinutes % 60, 0), 59) }
    }

    static func load(from defaults: UserDefaults = .standard) -> Snapshot {
        let isEnabled = defaults.object(forKey: enabledKey) != nil
            ? defaults.bool(forKey: enabledKey)
            : false
        let oneDayBefore = defaults.object(forKey: oneDayBeforeKey) != nil
            ? defaults.bool(forKey: oneDayBeforeKey)
            : true
        let onDueDay = defaults.object(forKey: onDueDayKey) != nil
            ? defaults.bool(forKey: onDueDayKey)
            : true
        let dueReminderMinutes = defaults.object(forKey: dueReminderMinutesKey) != nil
            ? defaults.integer(forKey: dueReminderMinutesKey)
            : defaultDueReminderMinutes
        let dailyLogEnabled = defaults.object(forKey: dailyLogEnabledKey) != nil
            ? defaults.bool(forKey: dailyLogEnabledKey)
            : false
        let dailyLogMinutes = defaults.object(forKey: dailyLogMinutesKey) != nil
            ? defaults.integer(forKey: dailyLogMinutesKey)
            : defaultDailyLogMinutes
        let hideAmounts = defaults.object(forKey: hideAmountsKey) != nil
            ? defaults.bool(forKey: hideAmountsKey)
            : true

        return Snapshot(
            isEnabled: isEnabled,
            oneDayBefore: oneDayBefore,
            onDueDay: onDueDay,
            dueReminderMinutes: clampedMinutes(dueReminderMinutes),
            dailyLogEnabled: dailyLogEnabled,
            dailyLogMinutes: clampedMinutes(dailyLogMinutes),
            hideAmounts: hideAmounts
        )
    }

    static func clampedMinutes(_ raw: Int) -> Int {
        min(max(raw, 0), (23 * 60) + 59)
    }

    static func date(forMinutes minutes: Int, calendar: Calendar = .current) -> Date {
        let safe = clampedMinutes(minutes)
        var components = calendar.dateComponents([.year, .month, .day], from: Date())
        components.hour = safe / 60
        components.minute = safe % 60
        components.second = 0
        return calendar.date(from: components) ?? Date()
    }

    static func minutes(from date: Date, calendar: Calendar = .current) -> Int {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        let hour = components.hour ?? 9
        let minute = components.minute ?? 0
        return clampedMinutes((hour * 60) + minute)
    }

    static func formattedTime(forMinutes minutes: Int, calendar: Calendar = .current) -> String {
        date(forMinutes: minutes, calendar: calendar).formatted(date: .omitted, time: .shortened)
    }
}

// MARK: - Notification Scheduler

enum NotificationSchedulerError: LocalizedError {
    case permissionDenied

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Notifications are turned off for PaTrack. Enable them in iOS Settings to receive reminders."
        }
    }
}

final class NotificationScheduler: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationScheduler()

    static let identifierPrefix = "patrack."
    static let dailyReminderIdentifier = "patrack.daily.log"
    static let testNotificationIdentifier = "patrack.test"

    private static let schedulingWindowDays = 45
    private static let maxPendingNotifications = 60
    private static let debounceNanoseconds: UInt64 = 2_000_000_000

    private let debounceQueue = DispatchQueue(label: "com.patrack.notifications.debounce")
    private var debouncedTask: Task<Void, Never>?

    private override init() {
        super.init()
    }

    // MARK: - Delegate Setup (Foreground Banners & Tap Handling)

    func configureDelegate() {
        UNUserNotificationCenter.current().delegate = self
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        // Tapping a notification opens the app directly; no extra actions needed.
        completionHandler()
    }

    // MARK: - Authorization

    func authorizationStatus() async -> UNAuthorizationStatus {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus
    }

    /// Requests local notification permission. Called ONLY when the user explicitly
    /// turns notifications on (or requests a test notification), never at app launch.
    func requestAuthorization() async -> UNAuthorizationStatus {
        let center = UNUserNotificationCenter.current()
        let current = await center.notificationSettings().authorizationStatus
        if current != .notDetermined {
            return current
        }

        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return await center.notificationSettings().authorizationStatus
        }

        return await center.notificationSettings().authorizationStatus
    }

    // MARK: - Debounced & Immediate Rebuild

    /// Debounces rebuild requests by ~2 seconds so rapid saves coalesce into one background rebuild.
    func scheduleDebouncedRebuild(using container: ModelContainer = PersistenceController.shared) {
        debounceQueue.sync {
            debouncedTask?.cancel()
            debouncedTask = Task.detached(priority: .utility) { [weak self] in
                do {
                    try await Task.sleep(nanoseconds: Self.debounceNanoseconds)
                } catch {
                    return
                }
                guard !Task.isCancelled, let self else { return }
                await self.rebuild(using: container)
            }
        }
    }

    /// Removes all pending PaTrack notifications (preserving any in-flight test notification)
    /// and reschedules upcoming reminders for the next 45 days from live SwiftData records,
    /// sorted by fire date and capped at 60 pending notifications.
    func rebuild(
        using container: ModelContainer = PersistenceController.shared,
        defaults: UserDefaults = .standard,
        referenceDate: Date = Date()
    ) async {
        let prefs = NotificationPreferences.load(from: defaults)
        let center = UNUserNotificationCenter.current()

        // Always clear old scheduled PaTrack reminders first (never touching unrelated notifications)
        let existingPending = await center.pendingNotificationRequests()
        let staleIdentifiers = existingPending
            .map(\.identifier)
            .filter { $0.hasPrefix(Self.identifierPrefix) && $0 != Self.testNotificationIdentifier }

        if !staleIdentifiers.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: staleIdentifiers)
        }

        guard prefs.isEnabled else {
            return
        }

        let status = await center.notificationSettings().authorizationStatus
        guard Self.isAuthorized(status) else {
            return
        }

        // Snapshot live SwiftData models quickly on @MainActor, then perform
        // all 45-day date calculations and UserNotifications IPC off the main thread.
        let snapshot = await fetchDataSnapshot(from: container)

        let requests = buildNotificationRequests(
            from: snapshot,
            prefs: prefs,
            referenceDate: referenceDate,
            calendar: .current
        )

        for request in requests {
            do {
                try await center.add(request)
            } catch {
                // Keep scheduling remaining notifications if one fails.
            }
        }
    }

    func pendingPaTrackNotificationCount() async -> Int {
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return requests.filter {
            $0.identifier.hasPrefix(Self.identifierPrefix) && $0.identifier != Self.testNotificationIdentifier
        }.count
    }

    /// Fires a local test notification in 5 seconds.
    func sendTestNotification(defaults: UserDefaults = .standard) async -> Result<Void, Error> {
        let status = await requestAuthorization()
        guard Self.isAuthorized(status) else {
            return .failure(NotificationSchedulerError.permissionDenied)
        }

        let prefs = NotificationPreferences.load(from: defaults)
        let content = UNMutableNotificationContent()
        content.title = "PaTrack Test Reminder"
        if prefs.hideAmounts {
            content.body = "Your local reminders are working. Amounts are hidden on the lock screen."
        } else {
            content.body = "Your local reminders are working (sample due: \(CurrencyFormatter.format(CurrencyFormatter.decimal(from: "129.41"))))."
        }
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        let request = UNNotificationRequest(
            identifier: Self.testNotificationIdentifier,
            content: content,
            trigger: trigger
        )

        do {
            try await UNUserNotificationCenter.current().add(request)
            return .success(())
        } catch {
            return .failure(error)
        }
    }

    // MARK: - Data Snapshotting (MainActor Read -> Sendable Value Types)

    private struct DataSnapshot: Sendable {
        let installments: [InstallmentSnapshot]
        let debts: [DebtSnapshot]
        let creditLines: [CreditLineSnapshot]
    }

    private struct ScheduledPaymentEntry: Sendable {
        let paymentNumber: Int
        let dueDate: Date
        let fullAmount: Decimal
    }

    private struct InstallmentSnapshot: Sendable {
        let uuid: UUID
        let itemName: String
        let totalAmount: Decimal
        let totalPayments: Int
        let paidPayments: Int
        let dueDayOfMonth: Int
        let startDate: Date
        let paidWithPayLater: Bool
        let payLaterAccountUUID: UUID?
        let monthlyFee: Decimal
        let monthlyPaymentTotal: Decimal
        let paymentDueDatesAndAmounts: [ScheduledPaymentEntry]
    }

    private struct DebtSnapshot: Sendable {
        let uuid: UUID
        let personName: String
        let direction: DebtDirection
        let remainingBalance: Decimal
        let dueDate: Date
    }

    private struct CreditLineSnapshot: Sendable {
        let uuid: UUID
        let name: String
        let dueDay: Int
        let owedBalance: Decimal
    }

    @MainActor
    private func fetchDataSnapshot(from container: ModelContainer) -> DataSnapshot {
        let context = container.mainContext
        let calendar = Calendar.current

        let accounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []
        let transactions = (try? context.fetch(FetchDescriptor<Transaction>())) ?? []
        let installments = (try? context.fetch(FetchDescriptor<Installment>())) ?? []
        let debts = (try? context.fetch(FetchDescriptor<Debt>())) ?? []

        let installmentSnapshots: [InstallmentSnapshot] = installments
            .filter { !$0.isCompleted }
            .map { plan in
                let totalCount = plan.safeTotalPayments
                let paidCount = plan.safePaidPayments
                var entries: [ScheduledPaymentEntry] = []

                for index in paidCount..<totalCount {
                    let dueDate = plan.dueDate(forPaymentIndex: index, calendar: calendar)
                    let fullAmount: Decimal
                    if plan.hasComputedMonthlyTotal {
                        fullAmount = plan.safeMonthlyPaymentTotal
                    } else {
                        let principal: Decimal
                        if index == totalCount - 1 {
                            let priorPaid = CurrencyFormatter.rounded(plan.perPaymentAmount * Decimal(totalCount - 1))
                            let rem = CurrencyFormatter.rounded(plan.totalAmount - priorPaid)
                            principal = rem > .zero ? rem : plan.perPaymentAmount
                        } else {
                            principal = plan.perPaymentAmount
                        }
                        let fee = plan.paidWithPayLater ? plan.safeMonthlyFee : .zero
                        fullAmount = CurrencyFormatter.rounded(principal + fee)
                    }

                    entries.append(
                        ScheduledPaymentEntry(
                            paymentNumber: index + 1,
                            dueDate: dueDate,
                            fullAmount: fullAmount
                        )
                    )
                }

                return InstallmentSnapshot(
                    uuid: plan.uuid,
                    itemName: plan.itemName,
                    totalAmount: plan.totalAmount,
                    totalPayments: totalCount,
                    paidPayments: paidCount,
                    dueDayOfMonth: plan.safeDueDayOfMonth,
                    startDate: plan.startDate,
                    paidWithPayLater: plan.paidWithPayLater,
                    payLaterAccountUUID: plan.payLaterAccountUUID,
                    monthlyFee: plan.safeMonthlyFee,
                    monthlyPaymentTotal: plan.safeMonthlyPaymentTotal,
                    paymentDueDatesAndAmounts: entries
                )
            }

        let debtSnapshots: [DebtSnapshot] = debts.compactMap { debt in
            guard !debt.isPaidOff, let dueDate = debt.dueDate else { return nil }
            return DebtSnapshot(
                uuid: debt.uuid,
                personName: debt.personName,
                direction: debt.direction,
                remainingBalance: debt.remainingBalance,
                dueDate: dueDate
            )
        }

        let creditLineSnapshots: [CreditLineSnapshot] = accounts
            .filter { $0.isCreditLine && !$0.isArchived && $0.safeDueDay > 0 }
            .map { account in
                let owed = BalanceCalculator.creditLineOwed(for: account, transactions: transactions)
                return CreditLineSnapshot(
                    uuid: account.uuid,
                    name: account.name,
                    dueDay: account.safeDueDay,
                    owedBalance: owed
                )
            }

        return DataSnapshot(
            installments: installmentSnapshots,
            debts: debtSnapshots,
            creditLines: creditLineSnapshots
        )
    }

    // MARK: - Pure Schedule Builder (Runs Off Main Thread)

    private struct ScheduledCandidate {
        let identifier: String
        let fireDate: Date
        let title: String
        let body: String
    }

    private func buildNotificationRequests(
        from snapshot: DataSnapshot,
        prefs: NotificationPreferences.Snapshot,
        referenceDate: Date,
        calendar: Calendar
    ) -> [UNNotificationRequest] {
        let todayStart = calendar.startOfDay(for: referenceDate)
        let horizonEnd = calendar.date(byAdding: .day, value: Self.schedulingWindowDays, to: todayStart) ?? referenceDate
        let horizonInclusiveEnd = calendar.date(byAdding: .day, value: 1, to: horizonEnd) ?? horizonEnd

        var offsets: [(daysBefore: Int, tag: String)] = []
        if prefs.oneDayBefore {
            offsets.append((daysBefore: 1, tag: "before"))
        }
        if prefs.onDueDay {
            offsets.append((daysBefore: 0, tag: "day"))
        }

        var candidates: [ScheduledCandidate] = []

        if !offsets.isEmpty {
            // 1. Installments (including TikTok PayLater plans) — full monthly amount
            for plan in snapshot.installments {
                for payment in plan.paymentDueDatesAndAmounts {
                    let dueDayStart = calendar.startOfDay(for: payment.dueDate)
                    if dueDayStart > horizonInclusiveEnd {
                        break
                    }

                    for offset in offsets {
                        guard let fireDate = Self.makeFireDate(
                            dueDayStart: dueDayStart,
                            daysBefore: offset.daysBefore,
                            hour: prefs.dueHour,
                            minute: prefs.dueMinute,
                            calendar: calendar
                        ),
                        fireDate > referenceDate,
                        fireDate <= horizonInclusiveEnd else {
                            continue
                        }

                        let timingWord = offset.daysBefore == 1 ? "tomorrow" : "today"
                        let title = plan.paidWithPayLater
                            ? (offset.daysBefore == 1 ? "PayLater Plan Due Tomorrow" : "PayLater Plan Due Today")
                            : (offset.daysBefore == 1 ? "Installment Due Tomorrow" : "Installment Due Today")

                        let body: String
                        if prefs.hideAmounts {
                            body = "\(plan.itemName) (\(payment.paymentNumber) of \(plan.totalPayments)) is due \(timingWord)."
                        } else {
                            body = "\(plan.itemName) (\(payment.paymentNumber) of \(plan.totalPayments)) — \(CurrencyFormatter.format(payment.fullAmount)) is due \(timingWord)."
                        }

                        let identifier = "\(Self.identifierPrefix)inst.\(plan.uuid.uuidString).\(payment.paymentNumber).\(offset.tag)"
                        candidates.append(
                            ScheduledCandidate(
                                identifier: identifier,
                                fireDate: fireDate,
                                title: title,
                                body: body
                            )
                        )
                    }
                }
            }

            // 2. TikTok PayLater total due this month (one summary notification per PayLater due day)
            for creditLine in snapshot.creditLines {
                let dueDates = Self.creditLineDueDatesInWindow(
                    dueDay: creditLine.dueDay,
                    from: todayStart,
                    through: horizonInclusiveEnd,
                    calendar: calendar
                )

                for dueDate in dueDates {
                    let isCurrentMonth = calendar.isDate(dueDate, equalTo: todayStart, toGranularity: .month)
                    let linkedPlans = snapshot.installments.filter { plan in
                        plan.paidWithPayLater
                            && (plan.payLaterAccountUUID == nil || plan.payLaterAccountUUID == creditLine.uuid)
                    }

                    let plansDueThatMonth = linkedPlans.reduce(Decimal.zero) { partial, plan in
                        let matchingSum = plan.paymentDueDatesAndAmounts.reduce(Decimal.zero) { inner, entry in
                            let entryDay = calendar.startOfDay(for: entry.dueDate)
                            let inTargetMonth = calendar.isDate(entryDay, equalTo: dueDate, toGranularity: .month)
                            let isOverdueForCurrentMonth = isCurrentMonth && entryDay < todayStart
                            if inTargetMonth || isOverdueForCurrentMonth {
                                return inner + entry.fullAmount
                            }
                            return inner
                        }
                        return partial + matchingSum
                    }

                    let totalDueForMonth: Decimal
                    if plansDueThatMonth > .zero {
                        totalDueForMonth = CurrencyFormatter.rounded(plansDueThatMonth)
                    } else if isCurrentMonth && creditLine.owedBalance > .zero {
                        totalDueForMonth = creditLine.owedBalance
                    } else {
                        totalDueForMonth = .zero
                    }

                    guard totalDueForMonth > .zero else { continue }

                    let ym = calendar.dateComponents([.year, .month], from: dueDate)
                    let monthStamp = "\(ym.year ?? 2026)-\(ym.month ?? 1)"

                    for offset in offsets {
                        guard let fireDate = Self.makeFireDate(
                            dueDayStart: dueDate,
                            daysBefore: offset.daysBefore,
                            hour: prefs.dueHour,
                            minute: prefs.dueMinute,
                            calendar: calendar
                        ),
                        fireDate > referenceDate,
                        fireDate <= horizonInclusiveEnd else {
                            continue
                        }

                        let timingWord = offset.daysBefore == 1 ? "tomorrow" : "today"
                        let title = offset.daysBefore == 1
                            ? "\(creditLine.name) Due Tomorrow"
                            : "\(creditLine.name) Due Today"

                        let body: String
                        if prefs.hideAmounts {
                            body = "Your \(creditLine.name) monthly bill is due \(timingWord)."
                        } else {
                            body = "Your \(creditLine.name) total due is \(CurrencyFormatter.format(totalDueForMonth)) \(timingWord)."
                        }

                        let identifier = "\(Self.identifierPrefix)paylater.\(creditLine.uuid.uuidString).\(monthStamp).\(offset.tag)"
                        candidates.append(
                            ScheduledCandidate(
                                identifier: identifier,
                                fireDate: fireDate,
                                title: title,
                                body: body
                            )
                        )
                    }
                }
            }

            // 3. Utang with due dates (separate wording for "I owe" vs "Owed to me")
            for debt in snapshot.debts {
                let dueDayStart = calendar.startOfDay(for: debt.dueDate)
                guard dueDayStart <= horizonInclusiveEnd else { continue }

                for offset in offsets {
                    guard let fireDate = Self.makeFireDate(
                        dueDayStart: dueDayStart,
                        daysBefore: offset.daysBefore,
                        hour: prefs.dueHour,
                        minute: prefs.dueMinute,
                        calendar: calendar
                    ),
                    fireDate > referenceDate,
                    fireDate <= horizonInclusiveEnd else {
                        continue
                    }

                    let timingWord = offset.daysBefore == 1 ? "tomorrow" : "today"
                    let title: String
                    let body: String

                    switch debt.direction {
                    case .iOwe:
                        title = offset.daysBefore == 1 ? "Utang Due Tomorrow" : "Utang Due Today"
                        if prefs.hideAmounts {
                            body = "Pay \(debt.personName) \(timingWord)."
                        } else {
                            body = "Pay \(debt.personName) \(CurrencyFormatter.format(debt.remainingBalance)) \(timingWord)."
                        }
                    case .owedToMe:
                        title = offset.daysBefore == 1 ? "Utang Reminder" : "Utang Due Today"
                        if prefs.hideAmounts {
                            body = "\(debt.personName) should pay you back \(timingWord)."
                        } else {
                            body = "\(debt.personName) should pay you back \(CurrencyFormatter.format(debt.remainingBalance)) \(timingWord)."
                        }
                    }

                    let identifier = "\(Self.identifierPrefix)debt.\(debt.uuid.uuidString).\(offset.tag)"
                    candidates.append(
                        ScheduledCandidate(
                            identifier: identifier,
                            fireDate: fireDate,
                            title: title,
                            body: body
                        )
                    )
                }
            }

            // 4. Recurring items due: add here when a Recurring model is introduced.
        }

        // Sort soonest first and cap total pending PaTrack notifications at 60
        // (reserving 1 slot if the repeating daily reminder is enabled).
        let maxDueCount = prefs.dailyLogEnabled
            ? (Self.maxPendingNotifications - 1)
            : Self.maxPendingNotifications

        let sortedCandidates = candidates
            .sorted { lhs, rhs in
                if lhs.fireDate != rhs.fireDate {
                    return lhs.fireDate < rhs.fireDate
                }
                return lhs.identifier < rhs.identifier
            }
            .prefix(max(0, maxDueCount))

        var requests: [UNNotificationRequest] = []
        requests.reserveCapacity(sortedCandidates.count + (prefs.dailyLogEnabled ? 1 : 0))

        for item in sortedCandidates {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default

            let components = calendar.dateComponents(
                [.year, .month, .day, .hour, .minute],
                from: item.fireDate
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            requests.append(
                UNNotificationRequest(
                    identifier: item.identifier,
                    content: content,
                    trigger: trigger
                )
            )
        }

        // Daily "Log your expenses" repeating reminder
        if prefs.dailyLogEnabled {
            let content = UNMutableNotificationContent()
            content.title = "Log your expenses"
            content.body = "Take a quick moment to record today's spending in PaTrack."
            content.sound = .default

            var dailyComponents = DateComponents()
            dailyComponents.hour = prefs.dailyHour
            dailyComponents.minute = prefs.dailyMinute

            let trigger = UNCalendarNotificationTrigger(dateMatching: dailyComponents, repeats: true)
            requests.append(
                UNNotificationRequest(
                    identifier: Self.dailyReminderIdentifier,
                    content: content,
                    trigger: trigger
                )
            )
        }

        return requests
    }

    // MARK: - Date Helpers

    private static func isAuthorized(_ status: UNAuthorizationStatus) -> Bool {
        switch status {
        case .authorized, .provisional, .ephemeral:
            return true
        default:
            return false
        }
    }

    private static func makeFireDate(
        dueDayStart: Date,
        daysBefore: Int,
        hour: Int,
        minute: Int,
        calendar: Calendar
    ) -> Date? {
        guard let targetDay = calendar.date(byAdding: .day, value: -daysBefore, to: dueDayStart) else {
            return nil
        }
        var components = calendar.dateComponents([.year, .month, .day], from: targetDay)
        components.hour = hour
        components.minute = minute
        components.second = 0
        return calendar.date(from: components)
    }

    private static func creditLineDueDatesInWindow(
        dueDay: Int,
        from startDay: Date,
        through endDay: Date,
        calendar: Calendar
    ) -> [Date] {
        guard (1...31).contains(dueDay) else { return [] }
        let baseComps = calendar.dateComponents([.year, .month], from: startDay)
        let baseYear = baseComps.year ?? 2026
        let baseMonth = baseComps.month ?? 1

        var results: [Date] = []
        // Checking month offsets 0, 1, 2 comfortably covers any 45-day window (plus 1-day-before trigger).
        for offset in 0...2 {
            let totalMonths = (baseYear * 12) + (baseMonth - 1) + offset
            let year = totalMonths / 12
            let month = (totalMonths % 12) + 1

            var firstComps = DateComponents()
            firstComps.year = year
            firstComps.month = month
            firstComps.day = 1
            guard let firstOfMonth = calendar.date(from: firstComps) else { continue }
            let maxDays = calendar.range(of: .day, in: .month, for: firstOfMonth)?.count ?? 28
            let clamped = min(max(1, dueDay), maxDays)

            var dueComps = DateComponents()
            dueComps.year = year
            dueComps.month = month
            dueComps.day = clamped
            guard let dueDate = calendar.date(from: dueComps) else { continue }
            let dueStart = calendar.startOfDay(for: dueDate)
            if dueStart >= startDay && dueStart <= endDay {
                results.append(dueStart)
            }
        }
        return results
    }
}
