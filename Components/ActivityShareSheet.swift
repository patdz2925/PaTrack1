import SwiftUI
import UIKit

struct ShareSheetPayload: Identifiable {
    let id = UUID()
    let items: [URL]
}

struct ActivityShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]
    var onComplete: ((Bool) -> Void)? = nil

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(
            activityItems: activityItems,
            applicationActivities: nil
        )
        let completion = onComplete
        controller.completionWithItemsHandler = { _, completed, _, _ in
            DispatchQueue.main.async {
                completion?(completed)
            }
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
