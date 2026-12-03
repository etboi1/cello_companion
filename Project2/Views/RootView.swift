import SwiftUI

struct RootView: View {
    @EnvironmentObject var router: Router
    @Environment(AccountService.self) private var accounts
    @Environment(AudioCoordinator.self) private var audio
    @Environment(\.scenePhase) private var scenePhase
    @State private var isWideLayout = false
    @State private var isShortLayout = false
    @AppStorage(AppearanceSetting.storageKey) private var appearance: AppearanceSetting = .system
    /// Debug builds: `-launchScreen settings` or `-launchScreen login`, used
    /// to screenshot those screens.
    @State private var showingLaunchSettings = false
    /// The logged-in user's Practice Journal; nil when logged out.
    @State private var journal: PracticeJournal?

    private var showsBottomBar: Bool {
        if router.path.isEmpty {
            return true
        }
        return false
    }

    @ViewBuilder private var rootContent: some View {
        switch router.selectedTab {
        case .tuner:     Tuner()
        case .metronome: Metronome()
        case .practiceNotes: PracticeNotes()
        }
    }

    var body: some View {
        NavigationStack(path: $router.path) {
            rootContent
                // The inset goes on the root content (inside the stack) so the
                // tab screens' own layout sits above the bar. Applied outside the
                // NavigationStack, the inset doesn't reach the root content and
                // things like the Drone octave stepper end up under the bar.
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if showsBottomBar {
                        VStack(spacing: 0) {
                            NowPlayingBar()
                            BottomBar()
                        }
                    }
                }
                .navigationDestination(for: AppDestination.self) { destination in
                    switch destination {
                    case .practiceNote(let practiceNote):
                        // The now-playing bar shows on pushed screens too, so the
                        // Drone and Metronome can be stopped from anywhere (but
                        // not on the full-screen recorder).
                        PracticeNoteEditor(practiceNote: practiceNote)
                            .safeAreaInset(edge: .bottom, spacing: 0) { NowPlayingBar() }
                    case .recorder(let practiceNote): Recorder(practiceNote: practiceNote)
                    case .login: LoginView(onLoggedIn: router.finishLogin)
                    default: EmptyView()   // see comment below
                    }
                }
        }
        .animation(.default, value: showsBottomBar)
        .animation(.default, value: audio.isDronePlaying || audio.isMetronomePlaying)
        .onGeometryChange(for: Bool.self) { $0.size.isWideLayout } action: { isWideLayout = $0 }
        .onGeometryChange(for: Bool.self) { $0.size.height < 500 } action: { isShortLayout = $0 }
        .environment(\.isWideLayout, isWideLayout)
        .environment(\.isShortLayout, isShortLayout)
        .tint(Theme.accent)
        .onAppear { appearance.apply() }
        .onChange(of: appearance) { appearance.apply() }
        #if DEBUG
        .sheet(isPresented: $showingLaunchSettings) { SettingsSheet() }
        .onAppear {
            #if os(macOS)
            DebugWindowSnapshot.scheduleIfRequested()
            #endif
            #if os(iOS)
            if UserDefaults.standard.string(forKey: "launchOrientation") == "landscape",
               let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
            }
            #endif
            switch UserDefaults.standard.string(forKey: "launchScreen") {
            case "settings": showingLaunchSettings = true
            case "login": router.showLogin()
            case "recorder":
                router.push(.recorder(PracticeNote(id: "debug", userID: "debug", title: "", body: "",
                                                   createdAt: .now, updatedAt: .now)))
            case "appearanceSwitch":
                // Dark with Settings open, then back to the system's setting.
                showingLaunchSettings = true
                appearance = .dark
                Task {
                    try? await Task.sleep(for: .seconds(3))
                    appearance = .system
                }
            default: break
            }
        }
        #endif
        .environment(journal)
        .onChange(of: scenePhase) { _, phase in
            // Only background/active: a permission prompt makes the app
            // briefly inactive, which shouldn't stop Detect.
            switch phase {
            case .background: audio.appWentToBackground()
            case .active: Task { await audio.appBecameActive() }
            default: break
            }
        }
        .task(id: accounts.currentAccount?.uid) {
            // One journal per logged-in user, replaced on log in / log out.
            journal?.stopListening()
            journal = nil
            guard let uid = accounts.currentAccount?.uid else { return }
            let newJournal = PracticeJournal(userID: uid)
            journal = newJournal
            await newJournal.startListening()
        }
    }
}