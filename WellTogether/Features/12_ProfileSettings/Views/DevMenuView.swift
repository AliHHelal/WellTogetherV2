import SwiftUI

/// Developer menu (Profile → Settings → Developer tools).
/// Jump straight to ANY screen, switch role, or wipe local data — so nobody has to build a whole
/// flow before testing their own screen. Remove from Settings before the final demo if you like.
struct DevMenuView: View {
    @Environment(Router.self) private var router
    @Environment(SessionStore.self) private var session

    @State private var didReset = false

    var body: some View {
        WTScreen(title: "Developer tools", subtitle: "For the team — not part of the product design") {
            VStack(alignment: .leading, spacing: WTSpace.l) {

                SectionLabel("Data source")
                WTCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(BackendConfig.dataSource == .demo ? "Demo data (in-app)" : "Firebase")
                            .font(.headline).foregroundStyle(WTColor.textPrimary)
                        Text(BackendConfig.hasFirebaseConfig
                             ? "Firebase config found. Set WT_DATA_SOURCE=firestore in the Xcode scheme to use Firestore."
                             : "No GoogleService-Info.plist in this build, so the app runs on demo data.")
                            .wtSecondaryText()
                        if BackendConfig.useEmulator {
                            Text("Using the local Firebase emulator").font(.footnote).foregroundStyle(WTColor.blue)
                        }
                    }
                }

                SectionLabel("Switch role")
                WTCard {
                    FlowLayout(spacing: 8) {
                        ForEach(UserRole.allCases) { role in
                            SelectableChip(title: role.title, isSelected: session.role == role) {
                                session.signIn(as: role)
                            }
                        }
                    }
                }

                SectionLabel("Local data")
                WTCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SecondaryButton(title: "Reset local data") {
                            Persistence.resetAll()
                            didReset = true
                        }
                        if didReset {
                            InlineMessage(text: "Saved data wiped. Quit and reopen the app to see the defaults.", kind: .success)
                        }
                    }
                }

                SectionLabel("Jump to a screen")
                ForEach(Route.allSamples, id: \.feature) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(group.feature).font(.subheadline.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                        WTCard(padding: 12) {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(group.routes.enumerated()), id: \.offset) { _, route in
                                    Button { router.push(route) } label: {
                                        HStack {
                                            Text(route.debugLabel)
                                                .font(.footnote.monospaced())
                                                .foregroundStyle(WTColor.textSecondary)
                                                .multilineTextAlignment(.leading)
                                            Spacer()
                                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(WTColor.textMuted)
                                        }
                                        .padding(.vertical, 8)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
