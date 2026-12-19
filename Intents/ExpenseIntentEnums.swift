import AppIntents
import Foundation

enum ExpenseCategoryAppEnum: String, AppEnum {
    case food
    case transport
    case loadAndData
    case school
    case shopping
    case entertainment
    case health
    case bills
    case savings
    case others

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Category"

    static var caseDisplayRepresentations: [ExpenseCategoryAppEnum: DisplayRepresentation] = [
        .food: DisplayRepresentation(
            title: "Food",
            image: DisplayRepresentation.Image(systemName: "fork.knife")
        ),
        .transport: DisplayRepresentation(
            title: "Transport",
            image: DisplayRepresentation.Image(systemName: "car.fill")
        ),
        .loadAndData: DisplayRepresentation(
            title: "Load & Data",
            image: DisplayRepresentation.Image(systemName: "wifi")
        ),
        .school: DisplayRepresentation(
            title: "School",
            image: DisplayRepresentation.Image(systemName: "graduationcap.fill")
        ),
        .shopping: DisplayRepresentation(
            title: "Shopping",
            image: DisplayRepresentation.Image(systemName: "bag.fill")
        ),
        .entertainment: DisplayRepresentation(
            title: "Entertainment",
            image: DisplayRepresentation.Image(systemName: "gamecontroller.fill")
        ),
        .health: DisplayRepresentation(
            title: "Health",
            image: DisplayRepresentation.Image(systemName: "cross.case.fill")
        ),
        .bills: DisplayRepresentation(
            title: "Bills",
            image: DisplayRepresentation.Image(systemName: "bolt.fill")
        ),
        .savings: DisplayRepresentation(
            title: "Savings",
            image: DisplayRepresentation.Image(systemName: "building.columns.fill")
        ),
        .others: DisplayRepresentation(
            title: "Others",
            image: DisplayRepresentation.Image(systemName: "ellipsis.circle.fill")
        )
    ]

    var expenseCategory: ExpenseCategory {
        switch self {
        case .food: return .food
        case .transport: return .transport
        case .loadAndData: return .loadAndData
        case .school: return .school
        case .shopping: return .shopping
        case .entertainment: return .entertainment
        case .health: return .health
        case .bills: return .bills
        case .savings: return .savings
        case .others: return .others
        }
    }
}

enum QuickAccountAppEnum: String, AppEnum {
    case cash
    case gcash
    case mayaSavings
    case tiktokPayLater

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Account"

    static var caseDisplayRepresentations: [QuickAccountAppEnum: DisplayRepresentation] = [
        .cash: DisplayRepresentation(
            title: "Cash",
            image: DisplayRepresentation.Image(systemName: "banknote.fill")
        ),
        .gcash: DisplayRepresentation(
            title: "GCash",
            image: DisplayRepresentation.Image(systemName: "iphone")
        ),
        .mayaSavings: DisplayRepresentation(
            title: "Maya Savings",
            image: DisplayRepresentation.Image(systemName: "building.columns.fill")
        ),
        .tiktokPayLater: DisplayRepresentation(
            title: "TikTok PayLater",
            image: DisplayRepresentation.Image(systemName: "creditcard.fill")
        )
    ]

    var accountName: String {
        switch self {
        case .cash: return "Cash"
        case .gcash: return "GCash"
        case .mayaSavings: return "Maya Savings"
        case .tiktokPayLater: return "TikTok PayLater"
        }
    }
}
