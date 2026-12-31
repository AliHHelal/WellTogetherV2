import SwiftUI

/// Standard screen shell: ambient background, big uppercase title, scrolling content.
/// Every screen in the app should be wrapped in this so the look stays consistent.
///
///     WTScreen(title: "Wellness Goals") {
///         WTCard { Text("Hello") }
///     }
struct WTScreen<Accessory: View, Content: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var accessory: () -> Accessory
    @ViewBuilder var content: () -> Content

    /// Optional: a screen shown outside the app's navigation (a sheet) has no router.
    @Environment(Router.self) private var router: Router?

    var body: some View {
        ZStack {
            WTBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: WTSpace.l) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title).wtTitle().fixedSize(horizontal: false, vertical: true)
                            if let subtitle {
                                Text(subtitle).wtSecondaryText()
                            }
                        }
                        Spacer(minLength: 8)
                        accessory()
                    }
                    content()
                }
                // Readable width on iPad: content stays centred instead of stretching edge to edge.
                .frame(maxWidth: 720, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, WTSpace.l)
                .padding(.top, WTSpace.s)
                .padding(.bottom, WTSpace.xl)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            // The number keyboards have no return key.
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
        .onAppear { router?.report(title: title) }
        .onChange(of: title) { _, new in router?.report(title: new) }
    }
}

/// A shorter way to make a screen that has nothing next to its title.
extension WTScreen where Accessory == EmptyView {
    /// Uses an empty view as the accessory.
    init(title: String, subtitle: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.accessory = { EmptyView() }
        self.content = content
    }
}

/// Pinned bottom bar for Save / Cancel buttons.
/// Usage: `.safeAreaInset(edge: .bottom) { WTBottomBar { PrimaryButton(...); SecondaryButton(...) } }`
struct WTBottomBar<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 10) {
            content()
        }
        .frame(maxWidth: 720)
        .padding(.horizontal, WTSpace.l)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
    }
}
