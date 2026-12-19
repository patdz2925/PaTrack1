import Foundation
import SwiftData

@Model
final class Repayment {
    var uuid: UUID = UUID()
    var amount: Decimal = 0
    var date: Date = Date()
    var note: String = ""
    var accountUUID: UUID?
    var accountNameSnapshot: String = ""
    var linkedTransactionUUID: UUID?
    var createdAt: Date = Date()
    var debt: Debt?

    init(
        uuid: UUID = UUID(),
        amount: Decimal,
        date: Date = Date(),
        note: String = "",
        accountUUID: UUID? = nil,
        accountNameSnapshot: String = "",
        linkedTransactionUUID: UUID? = nil,
        createdAt: Date = Date(),
        debt: Debt? = nil
    ) {
        self.uuid = uuid
        self.amount = CurrencyFormatter.nonNegative(amount)
        self.date = date
        self.note = note
        self.accountUUID = accountUUID
        self.accountNameSnapshot = accountNameSnapshot
        self.linkedTransactionUUID = linkedTransactionUUID
        self.createdAt = createdAt
        self.debt = debt
    }
}
