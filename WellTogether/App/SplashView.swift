import SwiftUI

/// Branded splash shown for a moment after the system launch screen (same logo and colour, so the hand-off is seamless).
/// Required by the assessment brief ("splash screen, app icon and app name").
struct SplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        ZStack {
            WTBackground()
            VStack(spacing: 18) {
                Image("LaunchLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 120, height: 120)
                    .accessibilityHidden(true)

                Text("WellTogether")
                    .font(.system(size: 34, weight: .black))
                    .fontWidth(.condensed)
                    .textCase(.uppercase)
                    .tracking(1)
                    .foregroundStyle(WTColor.textPrimary)

                Text("Healthier habits, together")
                    .font(.subheadline)
                    .foregroundStyle(WTColor.textSecondary)
            }
            .scaleEffect(appeared || reduceMotion ? 1 : 0.92)
            .opacity(appeared || reduceMotion ? 1 : 0)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.5)) { appeared = true }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("WellTogether")
    }
}
