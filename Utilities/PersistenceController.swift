import Foundation
import SwiftData

enum PersistenceController {
    static let schema = Schema([
        Account.self,
        Transaction.self,
        Debt.self,
        Repayment.self,
        Installment.self
    ])

    static let shared: ModelContainer = {
        let configuration = ModelConfiguration(
            "PaTrack",
            schema: schema,
            isStoredInMemoryOnly: false,
            allowsSave: true,
            groupContainer: .none,
            cloudKitDatabase: .none
        )

        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Failed to initialize PaTrack ModelContainer: \(error)")
        }
    }()

    @MainActor
    static func makeInMemoryContainer(seeded: Bool = true) -> ModelContainer {
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            allowsSave: true,
            groupContainer: .none,
            cloudKitDatabase: .none
        )

        do {
            let container = try ModelContainer(for: schema, configurations: [configuration])
            if seeded {
                SeedData.seedSampleData(in: container.mainContext)
            }
            return container
        } catch {
            fatalError("Failed to initialize in-memory ModelContainer: \(error)")
        }
    }
}
