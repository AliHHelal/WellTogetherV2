import SwiftUI

/// Shown by screens that haven't been built yet. Delete it from your screen when you start building.
struct ScreenPlaceholder: View {
    let title: String
    let feature: String
    let owner: String
    var summary: String? = nil

    var body: some View {
        WTScreen(title: title, subtitle: "\(feature) · \(owner)") {
            WTCard {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Not built yet", systemImage: "hammer.fill")
                        .font(.headline)
                        .foregroundStyle(WTColor.orangeText)
                    Text("This is \(owner)'s screen. Open the Swift file named after this screen — its header comment lists exactly what the design document says it must contain.")
                        .wtSecondaryText()
                    if let summary {
                        WTDivider()
                        Text(summary)
                            .font(.footnote)
                            .foregroundStyle(WTColor.textSecondary)
                    }
                }
            }
        }
    }
}
