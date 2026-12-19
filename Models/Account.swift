import Foundation
import SwiftData

@Model
final class Account {
    var uuid: UUID = UUID()
    var name: String = ""
    var iconName: String = "banknote.fill"
    var colorHex: String = "#2563EB"
    var initialBalance: Decimal = 0
    var isDefault: Bool = false
    var isArchived: Bool = false
    var sortOrder: Int = 0
    var createdAt: Date = Date()

    @Relationship(deleteRule: .nullify, inverse: \Transaction.account)
    var transactions: [Transaction] = []

    init(
        uuid: UUID = UUID(),
        name: String,
        iconName: String = "banknote.fill",
        colorHex: String = "#2563EB",
        initialBalance: Decimal = 0,
        isDefault: Bool = false,
        isArchived: Bool = false,
        sortOrder: Int = 0,
        createdAt: Date = Date()
    ) {
        self.uuid = uuid
        self.name = name
        self.iconName = iconName
        self.colorHex = colorHex
        self.initialBalance = CurrencyFormatter.rounded(initialBalance)
        self.isDefault = isDefault
        self.isArchived = isArchived
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }
}
