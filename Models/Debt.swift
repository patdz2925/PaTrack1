import Foundation
import SwiftData

@Model
final class Debt {
    var uuid: UUID = UUID()
    var directionRawValue: String = DebtDirection.iOwe.rawValue
    var personName: String = ""
    var totalAmount: Decimal = 0
    var note: String = ""
    var dueDate: Date?
    var isSettledManually: Bool = false
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \Repayment.debt)
    var repayments: [Repayment] = []

    init(
        uuid: UUID = UUID(),
        direction: DebtDirection = .iOwe,
        personName: String,
        totalAmount: Decimal,
        note: String = "",
        dueDate: Date? = nil,
        isSettledManually: Bool = false,
        createdAt: Date = Date()
    ) {
        self.uuid = uuid
        self.directionRawValue = direction.rawValue
        self.personName = personName
        self.totalAmount = CurrencyFormatter.nonNegative(totalAmount)
        self.note = note
        self.dueDate = dueDate
        self.isSettledManually = isSettledManually
        self.createdAt = createdAt
    }

    var direction: DebtDirection {
        get { DebtDirection(rawValue: directionRawValue) ?? .iOwe }
        set { directionRawValue = newValue.rawValue }
    }

    var totalPaid: Decimal {
        let sum = repayments.reduce(Decimal.zero) { partial, repayment in
            partial + repayment.amount
        }
        return CurrencyFormatter.rounded(sum)
    }

    var remainingBalance: Decimal {
        if isSettledManually {
            return .zero
        }
        let remaining = totalAmount - totalPaid
        return remaining > .zero ? CurrencyFormatter.rounded(remaining) : .zero
    }

    var isPaidOff: Bool {
        isSettledManually || remainingBalance <= .zero
    }

    /// Normalized 0.0...1.0 progress ratio for UI progress indicators only.
    var progressFraction: Double {
        guard totalAmount > .zero else { return isPaidOff ? 1.0 : 0.0 }
        if isPaidOff { return 1.0 }
        let paidNumber = NSDecimalNumber(decimal: totalPaid)
        let totalNumber = NSDecimalNumber(decimal: totalAmount)
        let ratio = paidNumber.dividing(by: totalNumber).doubleValue
        return min(max(ratio, 0.0), 1.0)
    }

    var sortedRepayments: [Repayment] {
        repayments.sorted { lhs, rhs in
            if lhs.date != rhs.date {
                return lhs.date > rhs.date
            }
            return lhs.createdAt > rhs.createdAt
        }
    }

    func isOverdue(asOf referenceDate: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard !isPaidOff, let dueDate else { return false }
        let dueDay = calendar.startOfDay(for: dueDate)
        let today = calendar.startOfDay(for: referenceDate)
        return dueDay < today
    }
}
