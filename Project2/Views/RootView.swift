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

    /// Always fills the window: a screen with little in it (like an empty
    /// Practice Notes list) mustn't shrink the window's content on the Mac.
    private var rootContent: some View {
        Group {
            switch router.selectedTab {
            case .tuner:     Tuner()
            case .metronome: Metronome()
            case .practiceNotes: PracticeNotes()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
        // Behind everything, so no bare (white) window ever shows.
        .background(Theme.background.ignoresSafeArea())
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
        .task { await debugLogInIfRequested() }
        .task(id: journal?.userID) { await debugSeedIfRequested() }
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
            case .active:
                Task { await audio.appBecameActive() }
                Task { await accounts.appBecameActive() }
            default: break
            }
        }
        .onChange(of: accounts.currentAccount?.uid) { old, new in
            // Logged out, perhaps because the account was deleted on another
            // device: leave any screen that belonged to it.
            guard old != nil, new == nil else { return }
            if audio.recording != .none {
                audio.stopRecording()
                audio.discardRecording()
            }
            router.popToRoot()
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

#if DEBUG
extension RootView {
    /// Debug builds: `-debugAccount "email,password"` logs in to (or creates)
    /// that account on the emulators, for screenshots of logged-in screens.
    func debugLogInIfRequested() async {
        guard let parts = UserDefaults.standard.string(forKey: "debugAccount")?.split(separator: ","),
              parts.count == 2 else { return }
        let email = String(parts[0]), password = String(parts[1])
        guard accounts.currentAccount?.email != email else { return }
        try? accounts.logOut()
        do {
            try await accounts.logIn(email: email, password: password)
        } catch {
            try? await accounts.signUp(email: email, password: password, displayName: "Test Cellist")
        }
    }

    /// Debug builds: `-debugSeedPracticeNotes <n>` adds sample Practice Notes
    /// until the logged-in user has at least n.
    func debugSeedIfRequested() async {
        let wanted = UserDefaults.standard.integer(forKey: "debugSeedPracticeNotes")
        guard wanted > 0, let journal else { return }
        while !journal.hasLoaded { try? await Task.sleep(for: .milliseconds(100)) }
        let titles = ["Bach Suite No. 1 Prelude", "", "Elgar Concerto, opening", "Scales in thumb position", ""]
        for index in journal.practiceNotes.count..<wanted {
            var practiceNote = journal.newPracticeNote()
            practiceNote.title = titles[index % titles.count]
            practiceNote.body = "Long tones and slow bows."
            try? await journal.save(practiceNote)
        }
    }
}
#endif
