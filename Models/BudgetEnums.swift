import Foundation

enum TransactionKind: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case expense
    case income
    case transfer

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .expense: return "Expense"
        case .income: return "Income"
        case .transfer: return "Transfer"
        }
    }
}

enum ExpenseCategory: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case food = "Food"
    case transport = "Transport"
    case loadAndData = "Load & Data"
    case school = "School"
    case shopping = "Shopping"
    case entertainment = "Entertainment"
    case health = "Health"
    case bills = "Bills"
    case savings = "Savings"
    case others = "Others"

    var id: String { rawValue }

    var displayName: String { rawValue }

    var iconName: String {
        switch self {
        case .food: return "fork.knife"
        case .transport: return "car.fill"
        case .loadAndData: return "wifi"
        case .school: return "graduationcap.fill"
        case .shopping: return "bag.fill"
        case .entertainment: return "gamecontroller.fill"
        case .health: return "cross.case.fill"
        case .bills: return "bolt.fill"
        case .savings: return "building.columns.fill"
        case .others: return "ellipsis.circle.fill"
        }
    }

    var colorHex: String {
        switch self {
        case .food: return "#F97316"
        case .transport: return "#3B82F6"
        case .loadAndData: return "#06B6D4"
        case .school: return "#6366F1"
        case .shopping: return "#EC4899"
        case .entertainment: return "#8B5CF6"
        case .health: return "#EF4444"
        case .bills: return "#EAB308"
        case .savings: return "#10B981"
        case .others: return "#6B7280"
        }
    }
}

enum IncomeCategory: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case allowance = "Allowance"
    case salary = "Salary"
    case gift = "Gift"
    case interest = "Interest"
    case others = "Others"

    var id: String { rawValue }

    var displayName: String { rawValue }

    var iconName: String {
        switch self {
        case .allowance: return "wallet.pass.fill"
        case .salary: return "briefcase.fill"
        case .gift: return "gift.fill"
        case .interest: return "percent"
        case .others: return "ellipsis.circle.fill"
        }
    }

    var colorHex: String {
        switch self {
        case .allowance: return "#10B981"
        case .salary: return "#2563EB"
        case .gift: return "#EC4899"
        case .interest: return "#0D9488"
        case .others: return "#6B7280"
        }
    }
}

enum DebtDirection: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case iOwe = "i_owe"
    case owedToMe = "owed_to_me"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .iOwe: return "I Owe"
        case .owedToMe: return "Owed to Me"
        }
    }

    var iconName: String {
        switch self {
        case .iOwe: return "arrow.up.right.circle.fill"
        case .owedToMe: return "arrow.down.left.circle.fill"
        }
    }
}
