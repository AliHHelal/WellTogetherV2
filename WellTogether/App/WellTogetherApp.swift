import SwiftUI

/// Firebase must be configured exactly once, before any other Firebase call.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        BackendConfig.configureFirebase()
        return true
    }
}

/// The starting point of the app.
@main
struct WellTogetherApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel()
    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootView()
                    .injectStores(model.env)
                    .id(ObjectIdentifier(model.env))

                if showSplash {
                    SplashView()
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
            .onChange(of: model.env.session.accountWasDeleted) { _, deleted in
                if deleted { model.startOver() }
            }
            .task { await model.start() }
            .preferredColorScheme(AppConfig.forceDarkMode ? .dark : nil)
            .task {
                try? await Task.sleep(for: .seconds(1.4))
                withAnimation(.easeOut(duration: 0.4)) { showSplash = false }
            }
        }
    }
}
