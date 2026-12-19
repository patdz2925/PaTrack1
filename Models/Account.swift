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
    var isCreditLine: Bool = false
    var creditLimit: Decimal = 0
    var dueDay: Int = 0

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
        createdAt: Date = Date(),
        isCreditLine: Bool = false,
        creditLimit: Decimal = 0,
        dueDay: Int = 0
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
        self.isCreditLine = isCreditLine
        self.creditLimit = CurrencyFormatter.nonNegative(creditLimit)
        self.dueDay = (1...31).contains(dueDay) ? dueDay : 0
    }

    var safeDueDay: Int {
        (1...31).contains(dueDay) ? dueDay : 0
    }

    var dueDayOrdinalText: String? {
        let day = safeDueDay
        guard day > 0 else { return nil }
        return "Due on the \(Self.ordinalString(for: day))"
    }

    var isProtectedStarterAccount: Bool {
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return isDefault || Self.protectedStarterNames.contains(normalized)
    }

    static let protectedStarterNames: Set<String> = [
        "cash",
        "gcash",
        "maya savings",
        "tiktok paylater"
    ]

    static func ordinalString(for day: Int) -> String {
        let mod100 = day % 100
        if mod100 >= 11 && mod100 <= 13 {
            return "\(day)th"
        }
        switch day % 10 {
        case 1: return "\(day)st"
        case 2: return "\(day)nd"
        case 3: return "\(day)rd"
        default: return "\(day)th"
        }
    }
}
