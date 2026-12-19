import SwiftUI

// MARK: - Reminder Calculator

struct ReminderItem: Identifiable, Equatable {
    enum Kind: Equatable {
        case installment
        case utang
        case creditLine
    }

    let id: String
    let kind: Kind
    let title: String
    let subtitle: String
    let amount: Decimal
    let dueDate: Date
    let isOverdue: Bool
    let iconName: String
}

enum ReminderCalculator {
    static func reminders(
        installments: [Installment],
        debts: [Debt],
        accounts: [Account],
        transactions: [Transaction],
        asOf referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> [ReminderItem] {
        let today = calendar.startOfDay(for: referenceDate)
        let sevenDaysAhead = calendar.date(byAdding: .day, value: 7, to: today) ?? today

        var items: [ReminderItem] = []

        // 1. Overdue and upcoming (within 7 days) installments (including PayLater plans)
        for installment in installments where !installment.isCompleted {
            guard let nextDue = installment.nextDueDate(calendar: calendar) else { continue }
            let dueStart = calendar.startOfDay(for: nextDue)
            let planPrefix = installment.paidWithPayLater ? "PayLater · " : ""

            if installment.isOverdue(asOf: referenceDate, calendar: calendar) {
                let count = installment.overduePaymentCount(asOf: referenceDate, calendar: calendar)
                let feePortion = installment.paidWithPayLater
                    ? CurrencyFormatter.rounded(installment.safeMonthlyFee * Decimal(count))
                    : .zero
                let overdueTotal = CurrencyFormatter.rounded(
                    installment.overdueAmount(asOf: referenceDate, calendar: calendar) + feePortion
                )
                let subtitle = count > 1
                    ? "\(planPrefix)\(count) overdue payments · Since \(nextDue.formatted(.dateTime.month(.abbreviated).day()))"
                    : "\(planPrefix)Overdue · Due \(nextDue.formatted(.dateTime.month(.abbreviated).day()))"

                items.append(
                    ReminderItem(
                        id: "installment-\(installment.uuid.uuidString)",
                        kind: installment.paidWithPayLater ? .creditLine : .installment,
                        title: installment.itemName,
                        subtitle: subtitle,
                        amount: overdueTotal,
                        dueDate: dueStart,
                        isOverdue: true,
                        iconName: installment.paidWithPayLater ? "creditcard.fill" : installment.iconName
                    )
                )
            } else if dueStart >= today && dueStart <= sevenDaysAhead {
                let dayDiff = calendar.dateComponents([.day], from: today, to: dueStart).day ?? 0
                let dueLabel = dayDiff == 0 ? "Due today" : (dayDiff == 1 ? "Due tomorrow" : "Due in \(dayDiff) days")
                items.append(
                    ReminderItem(
                        id: "installment-\(installment.uuid.uuidString)",
                        kind: installment.paidWithPayLater ? .creditLine : .installment,
                        title: installment.itemName,
                        subtitle: "\(planPrefix)\(installment.installmentStatusLabel) · \(dueLabel)",
                        amount: installment.nextPaymentTotalWithFee,
                        dueDate: dueStart,
                        isOverdue: false,
                        iconName: installment.paidWithPayLater ? "creditcard.fill" : installment.iconName
                    )
                )
            }
        }

        // 2. Overdue Utang
        for debt in debts where !debt.isPaidOff {
            guard debt.isOverdue(asOf: referenceDate, calendar: calendar),
                  let dueDate = debt.dueDate else {
                continue
            }
            let dueStart = calendar.startOfDay(for: dueDate)
            items.append(
                ReminderItem(
                    id: "debt-\(debt.uuid.uuidString)",
                    kind: .utang,
                    title: debt.personName,
                    subtitle: "\(debt.direction.displayName) · Overdue since \(dueDate.formatted(.dateTime.month(.abbreviated).day()))",
                    amount: debt.remainingBalance,
                    dueDate: dueStart,
                    isOverdue: true,
                    iconName: debt.direction.iconName
                )
            )
        }

        // 3. Credit-line (PayLater) overdue or due within 7 days (uncovered balance only to avoid double-counting plans)
        for account in accounts where account.isCreditLine && !account.isArchived {
            let safeDue = account.safeDueDay
            guard safeDue > 0 else { continue }
            let owed = BalanceCalculator.creditLineOwed(for: account, transactions: transactions)
            let coveredByPlans = installments.reduce(Decimal.zero) { partial, plan in
                guard plan.paidWithPayLater,
                      !plan.isCompleted,
                      (plan.payLaterAccountUUID == nil || plan.payLaterAccountUUID == account.uuid) else {
                    return partial
                }
                return partial + plan.remainingAmount
            }
            let uncoveredOwed = CurrencyFormatter.rounded(owed - coveredByPlans)
            guard uncoveredOwed > .zero else { continue }

            let thisMonthDue = clampedDueDateInMonth(
                of: today,
                dueDay: safeDue,
                calendar: calendar
            )

            if BalanceCalculator.isCreditLineOverdue(account, transactions: transactions, asOf: referenceDate, calendar: calendar) {
                items.append(
                    ReminderItem(
                        id: "credit-\(account.uuid.uuidString)",
                        kind: .creditLine,
                        title: account.name,
                        subtitle: "Overdue · \(account.dueDayOrdinalText ?? "Bill overdue")",
                        amount: uncoveredOwed,
                        dueDate: thisMonthDue,
                        isOverdue: true,
                        iconName: account.iconName
                    )
                )
            } else {
                let nextDue: Date
                if thisMonthDue >= today {
                    nextDue = thisMonthDue
                } else {
                    let nextMonthRef = calendar.date(byAdding: .month, value: 1, to: today) ?? today
                    nextDue = clampedDueDateInMonth(of: nextMonthRef, dueDay: safeDue, calendar: calendar)
                }

                if nextDue >= today && nextDue <= sevenDaysAhead {
                    let dayDiff = calendar.dateComponents([.day], from: today, to: nextDue).day ?? 0
                    let dueLabel = dayDiff == 0 ? "Due today" : (dayDiff == 1 ? "Due tomorrow" : "Due in \(dayDiff) days")
                    items.append(
                        ReminderItem(
                            id: "credit-\(account.uuid.uuidString)",
                            kind: .creditLine,
                            title: account.name,
                            subtitle: "\(account.dueDayOrdinalText ?? "Bill due") · \(dueLabel)",
                            amount: uncoveredOwed,
                            dueDate: nextDue,
                            isOverdue: false,
                            iconName: account.iconName
                        )
                    )
                }
            }
        }

        return items.sorted { lhs, rhs in
            if lhs.isOverdue != rhs.isOverdue {
                return lhs.isOverdue && !rhs.isOverdue
            }
            if lhs.dueDate != rhs.dueDate {
                return lhs.dueDate < rhs.dueDate
            }
            return lhs.title < rhs.title
        }
    }

    private static func clampedDueDateInMonth(
        of referenceDate: Date,
        dueDay: Int,
        calendar: Calendar
    ) -> Date {
        let comps = calendar.dateComponents([.year, .month], from: referenceDate)
        var firstComps = DateComponents()
        firstComps.year = comps.year
        firstComps.month = comps.month
        firstComps.day = 1
        let firstOfMonth = calendar.date(from: firstComps) ?? referenceDate
        let daysInMonth = calendar.range(of: .day, in: .month, for: firstOfMonth)?.count ?? 28
        let clamped = min(max(1, dueDay), daysInMonth)

        var targetComps = DateComponents()
        targetComps.year = comps.year
        targetComps.month = comps.month
        targetComps.day = clamped
        return calendar.startOfDay(for: calendar.date(from: targetComps) ?? firstOfMonth)
    }
}

// MARK: - Profile & Settings Sheet

struct ProfileSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage("PaTrack.displayName") private var displayName: String = ""
    @AppStorage("PaTrack.isBalanceHidden") private var isBalanceHidden: Bool = false

    @State private var draftName: String = ""

    private var initials: String {
        let trimmed = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let parts = trimmed.split(separator: " ").prefix(2)
        return parts.compactMap { $0.first.map(String.init) }.joined().uppercased()
    }

    var body: some View {
        ZStack {
            GlassBackground()

            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    RoundIconButton(systemName: "xmark", accessibilityLabel: "Close profile") {
                        dismiss()
                    }
                    Spacer()
                    Text("Profile & Settings")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }

                VStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [AppTheme.accent, Color(hex: "#5AA0F2")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 68, height: 68)

                        if initials.isEmpty {
                            Image(systemName: "person.fill")
                                .font(.system(size: 28, weight: .semibold))
                                .foregroundStyle(.white)
                        } else {
                            Text(initials)
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }

                    Text(draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "PaTrack User" : draftName.trimmingCharacters(in: .whitespacesAndNewlines))
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                }
                .frame(maxWidth: .infinity)
                .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 20)

                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Display Name")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(AppTheme.textSecondary)

                        TextField("Enter your name (optional)", text: $draftName)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(AppTheme.textPrimary)
                            .submitLabel(.done)
                    }

                    Divider()

                    Toggle(isOn: $isBalanceHidden) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Hide Home Balance")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("Mask total balance as ₱•••••• on Home.")
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }
                    .tint(AppTheme.accent)

                    Divider()

                    HStack {
                        Text("Currency")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Text("Philippine Peso (₱)")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)

                Button {
                    displayName = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
                    Haptics.impactLight()
                    dismiss()
                } label: {
                    Text("Save Profile")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Capsule().fill(AppTheme.darkSurface))
                }
                .buttonStyle(ScalePressButtonStyle())

                Spacer(minLength: 0)
            }
            .padding(.horizontal, AppTheme.screenHorizontalPadding)
            .padding(.top, 14)
        }
        .onAppear {
            draftName = displayName
        }
    }
}

// MARK: - Reminders Sheet

struct RemindersSheet: View {
    @Environment(\.dismiss) private var dismiss

    let reminders: [ReminderItem]

    private var overdueItems: [ReminderItem] {
        reminders.filter { $0.isOverdue }
    }

    private var upcomingItems: [ReminderItem] {
        reminders.filter { !$0.isOverdue }
    }

    var body: some View {
        ZStack {
            GlassBackground()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        RoundIconButton(systemName: "xmark", accessibilityLabel: "Close reminders") {
                            dismiss()
                        }
                        Spacer()
                        Text("Reminders")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Color.clear.frame(width: 44, height: 44)
                    }

                    if reminders.isEmpty {
                        VStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(AppTheme.success.opacity(0.14))
                                    .frame(width: 56, height: 56)

                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 24, weight: .semibold))
                                    .foregroundStyle(AppTheme.success)
                            }

                            Text("All caught up!")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(AppTheme.textPrimary)

                            Text("No overdue payments or bills due within the next 7 days.")
                                .font(.system(size: 13))
                                .foregroundStyle(AppTheme.textSecondary)
                                .multilineTextAlignment(.center)

                            Button {
                                dismiss()
                            } label: {
                                Text("Done")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 22)
                                    .padding(.vertical, 10)
                                    .background(Capsule().fill(AppTheme.darkSurface))
                            }
                            .buttonStyle(ScalePressButtonStyle())
                            .padding(.top, 4)
                        }
                        .frame(maxWidth: .infinity)
                        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 26)
                    } else {
                        if !overdueItems.isEmpty {
                            reminderGroupSection(
                                title: "Overdue (\(overdueItems.count))",
                                items: overdueItems,
                                tint: AppTheme.danger
                            )
                        }

                        if !upcomingItems.isEmpty {
                            reminderGroupSection(
                                title: "Due Within 7 Days (\(upcomingItems.count))",
                                items: upcomingItems,
                                tint: AppTheme.accent
                            )
                        }
                    }
                }
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
        }
    }

    private func reminderGroupSection(
        title: String,
        items: [ReminderItem],
        tint: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)

            VStack(spacing: 10) {
                ForEach(items) { item in
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(tint.opacity(0.14))
                                .frame(width: 42, height: 42)

                            Image(systemName: item.iconName)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(tint)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.title)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)

                            Text(item.subtitle)
                                .font(.system(size: 12, weight: item.isOverdue ? .semibold : .regular))
                                .foregroundStyle(item.isOverdue ? AppTheme.danger : AppTheme.textSecondary)
                                .lineLimit(2)
                        }

                        Spacer(minLength: 8)

                        Text(CurrencyFormatter.format(item.amount))
                            .font(.system(size: 15, weight: .bold).monospacedDigit())
                            .foregroundStyle(item.isOverdue ? AppTheme.danger : AppTheme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .opaqueGlassCard(cornerRadius: 20, padding: 14)
                }
            }
        }
    }
}

// MARK: - Help Guide Sheet

struct HelpGuideSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            GlassBackground()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        RoundIconButton(systemName: "xmark", accessibilityLabel: "Close help") {
                            dismiss()
                        }
                        Spacer()
                        Text("Help & Tips")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Color.clear.frame(width: 44, height: 44)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(AppTheme.accent.opacity(0.14))
                                    .frame(width: 40, height: 40)
                                Image(systemName: "bolt.circle.fill")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(AppTheme.accent)
                            }
                            Text("Control Center Quick-Add")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(AppTheme.textPrimary)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            stepRow(number: "1", text: "Open PaTrack at least once after each install so iOS registers its Shortcuts action.")
                            stepRow(number: "2", text: "In the Shortcuts app, create a shortcut with PaTrack's \"Add Expense\" action.")
                            stepRow(number: "3", text: "Swipe down to open Control Center, tap +, then tap \"Add a Control\".")
                            stepRow(number: "4", text: "Search for \"Shortcuts\", choose \"Run Shortcut\", and pick \"Add Expense\".")
                        }
                    }
                    .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(AppTheme.success.opacity(0.14))
                                    .frame(width: 40, height: 40)
                                Image(systemName: "externaldrive.fill")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(AppTheme.success)
                            }
                            Text("Offline Backup Reminder")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(AppTheme.textPrimary)
                        }

                        Text("PaTrack stores everything strictly on your iPhone with no cloud sync. Visit the More tab regularly to export a JSON or CSV backup to Files or Google Drive, and use Import JSON backup anytime to restore or merge records.")
                            .font(.system(size: 13))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color(hex: "#8B5CF6").opacity(0.14))
                                    .frame(width: 40, height: 40)
                                Image(systemName: "creditcard.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Color(hex: "#8B5CF6"))
                            }
                            Text("PayLater & Utang Tips")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(AppTheme.textPrimary)
                        }

                        Text("Expenses on TikTok PayLater track what you owe separately from your Home wallet total. Tap \"Pay bill\" on the Accounts tab to transfer from Cash, GCash, or Maya Savings and pay down the balance.")
                            .font(.system(size: 13))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .opaqueGlassCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)
                }
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
        }
    }

    private func stepRow(number: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Circle().fill(AppTheme.darkSurface))

            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(AppTheme.textSecondary)
        }
    }
}
