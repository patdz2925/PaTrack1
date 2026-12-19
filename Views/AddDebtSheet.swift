import SwiftData
import SwiftUI

struct AddDebtSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    private let editingDebt: Debt?
    var onDeleted: (() -> Void)?

    @State private var direction: DebtDirection
    @State private var personName: String
    @State private var amountInput: AmountInputState
    @State private var hasDueDate: Bool
    @State private var dueDate: Date
    @State private var note: String
    @State private var isShowingDeleteConfirm: Bool = false
    @State private var isSaving: Bool = false
    @State private var saveErrorMessage: String? = nil

    init(editingDebt: Debt? = nil, onDeleted: (() -> Void)? = nil) {
        self.editingDebt = editingDebt
        self.onDeleted = onDeleted

        if let debt = editingDebt {
            _direction = State(initialValue: debt.direction)
            _personName = State(initialValue: debt.personName)
            _amountInput = State(initialValue: AmountInputState(initialAmount: debt.totalAmount))
            _hasDueDate = State(initialValue: debt.dueDate != nil)
            _dueDate = State(initialValue: debt.dueDate ?? Date())
            _note = State(initialValue: debt.note)
        } else {
            _direction = State(initialValue: .iOwe)
            _personName = State(initialValue: "")
            _amountInput = State(initialValue: AmountInputState())
            _hasDueDate = State(initialValue: false)
            _dueDate = State(initialValue: Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date())
            _note = State(initialValue: "")
        }
    }

    private var trimmedPersonName: String {
        personName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !trimmedPersonName.isEmpty && amountInput.isPositive
    }

    var body: some View {
        ZStack {
            GlassBackground()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    headerBar

                    directionSwitcher

                    amountDisplayCard

                    AmountKeypadView(input: $amountInput)

                    detailsCard

                    if editingDebt != nil {
                        deleteButton
                    }
                }
                .padding(.horizontal, AppTheme.screenHorizontalPadding)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
        }
        .safeAreaInset(edge: .bottom) {
            saveFooter
        }
        .confirmationDialog(
            "Delete this utang?",
            isPresented: $isShowingDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete Utang", role: .destructive) {
                deleteDebt()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the utang record and its repayment log. Existing transactions remain in your transaction history.")
        }
        .alert(
            "Could Not Save",
            isPresented: Binding(
                get: { saveErrorMessage != nil },
                set: { if !$0 { saveErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { saveErrorMessage = nil }
        } message: {
            Text(saveErrorMessage ?? "An unexpected error occurred.")
        }
    }

    // MARK: - Header & Direction

    private var headerBar: some View {
        HStack {
            RoundIconButton(systemName: "xmark", accessibilityLabel: "Close") {
                dismiss()
            }

            Spacer()

            Text(editingDebt == nil ? "Add Utang" : "Edit Utang")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer()

            Color.clear.frame(width: 44, height: 44)
        }
    }

    private var directionSwitcher: some View {
        HStack(spacing: 6) {
            directionButton(.iOwe)
            directionButton(.owedToMe)
        }
        .padding(4)
        .glassCardSurface(cornerRadius: 24)
    }

    private func directionButton(_ option: DebtDirection) -> some View {
        let isSelected = direction == option

        return Button {
            guard direction != option else { return }
            Haptics.selection()
            withAnimation(.easeInOut(duration: 0.2)) {
                direction = option
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: option.iconName)
                    .font(.system(size: 13, weight: .semibold))
                Text(option.displayName)
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(isSelected ? .white : AppTheme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(isSelected ? AppTheme.darkSurface : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Amount Display

    private var amountDisplayCard: some View {
        VStack(spacing: 4) {
            Text("Total Amount")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            Text(amountInput.formattedDisplay)
                .font(.system(size: 36, weight: .bold).monospacedDigit())
                .foregroundStyle(
                    amountInput.isPositive
                        ? (direction == .owedToMe ? AppTheme.incomeAmount : AppTheme.expenseAmount)
                        : AppTheme.textTertiary
                )
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity)
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 18)
    }

    // MARK: - Details

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Person")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                TextField("e.g., Miguel Santos", text: $personName)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary)
                    .submitLabel(.done)
            }

            Divider()

            Toggle(isOn: $hasDueDate.animation(.easeInOut(duration: 0.2))) {
                Text("Due Date")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
            }
            .tint(AppTheme.accent)

            if hasDueDate {
                DatePicker(
                    "Select Due Date",
                    selection: $dueDate,
                    displayedComponents: [.date]
                )
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
                .tint(AppTheme.accent)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Note")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                TextField("Optional note (e.g., Dinner split)", text: $note)
                    .font(.system(size: 15))
                    .foregroundStyle(AppTheme.textPrimary)
                    .submitLabel(.done)
            }
        }
        .paTrackCard(cornerRadius: AppTheme.cardCornerRadius, padding: 16)
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            Haptics.impactLight()
            isShowingDeleteConfirm = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "trash.fill")
                Text("Delete Utang")
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(AppTheme.danger)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .paTrackCardSurface(cornerRadius: 18)
        }
        .buttonStyle(ScalePressButtonStyle())
    }

    // MARK: - Save Footer

    private var saveFooter: some View {
        VStack(spacing: 0) {
            Button {
                saveDebt()
            } label: {
                Text(isSaving ? "Saving…" : (editingDebt == nil ? "Save Utang" : "Save Changes"))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        Capsule()
                            .fill((canSave && !isSaving) ? AppTheme.darkSurface : AppTheme.textTertiary.opacity(0.45))
                    )
            }
            .buttonStyle(ScalePressButtonStyle())
            .disabled(!canSave || isSaving)
            .padding(.horizontal, AppTheme.screenHorizontalPadding)
            .padding(.top, 10)
            .padding(.bottom, 12)
        }
        .background(.ultraThinMaterial)
    }

    // MARK: - Persistence

    private func saveDebt() {
        guard !isSaving, canSave else { return }
        isSaving = true

        let amount = amountInput.decimalValue
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedDueDate: Date? = hasDueDate ? dueDate : nil

        var insertedDebt: Debt? = nil
        if let existing = editingDebt {
            existing.direction = direction
            existing.personName = trimmedPersonName
            existing.totalAmount = amount
            existing.dueDate = resolvedDueDate
            existing.note = trimmedNote
        } else {
            let newDebt = Debt(
                direction: direction,
                personName: trimmedPersonName,
                totalAmount: amount,
                note: trimmedNote,
                dueDate: resolvedDueDate
            )
            modelContext.insert(newDebt)
            insertedDebt = newDebt
        }

        do {
            try modelContext.save()
            NotificationScheduler.shared.scheduleDebouncedRebuild()
            Haptics.impactLight()
            dismiss()
        } catch {
            if let insertedDebt {
                modelContext.delete(insertedDebt)
            }
            isSaving = false
            saveErrorMessage = error.localizedDescription
        }
    }

    private func deleteDebt() {
        guard !isSaving, let existing = editingDebt else { return }
        isSaving = true
        modelContext.delete(existing)
        do {
            try modelContext.save()
            NotificationScheduler.shared.scheduleDebouncedRebuild()
            Haptics.impactLight()
            dismiss()
            onDeleted?()
        } catch {
            isSaving = false
            saveErrorMessage = error.localizedDescription
        }
    }
}

#Preview {
    AddDebtSheet()
        .modelContainer(PersistenceController.makeInMemoryContainer(seeded: true))
}
