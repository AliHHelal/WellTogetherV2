import SwiftUI

/// Firebase must be configured exactly once, before any other Firebase call.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        BackendConfig.configureFirebase()
        return true
    }
}

@main
struct WellTogetherApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var env = AppEnvironment()
    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootView()
                    .injectStores(env)
                    .id(ObjectIdentifier(env))

                if showSplash {
                    SplashView()
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
            .onChange(of: env.session.accountWasDeleted) { _, deleted in
                // Every store still holds the deleted account's data in memory, so start with new ones.
                if deleted { env = AppEnvironment() }
            }
            .preferredColorScheme(AppConfig.forceDarkMode ? .dark : nil)
            .task {
                try? await Task.sleep(for: .seconds(1.4))
                withAnimation(.easeOut(duration: 0.4)) { showSplash = false }
            }
        }
    }
}
