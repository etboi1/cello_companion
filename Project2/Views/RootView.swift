import SwiftUI

struct RootView: View {
    @EnvironmentObject var router: Router
    @State private var isWideLayout = false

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
        case .notes:     PracticeNotes()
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
                    if showsBottomBar { BottomBar() }
                }
                .navigationDestination(for: AppDestination.self) { destination in
                    switch destination {
                    case .practiceNote(let note): PracticeNote(note: note)
                    case .recorder: Recorder()
                    default: EmptyView()   // see note below
                    }
                }
        }
        .animation(.default, value: showsBottomBar)
        .onGeometryChange(for: Bool.self) { $0.size.isWideLayout } action: { isWideLayout = $0 }
        .environment(\.isWideLayout, isWideLayout)
    }
}