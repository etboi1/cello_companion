import Foundation
public import Combine

enum AppTab: Hashable {
    case tuner, metronome, practiceNotes
}

@MainActor
final class Router: ObservableObject {
    @Published var path: [AppDestination] = []
    @Published var selectedTab: AppTab = Router.launchTab

    /// The app opens on the Tuner. (Debug builds accept `-launchTab metronome`
    /// or `-launchTab practiceNotes`, used to screenshot each screen.)
    private static var launchTab: AppTab {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "launchTab") {
        case "metronome": return .metronome
        case "practiceNotes": return .practiceNotes
        default: return .tuner
        }
        #else
        return .tuner
        #endif
    }

    func select(_ tab: AppTab) {
        selectedTab = tab
        path.removeAll()      // back to the tab's root, no back button
    }
    func push(_ destination: AppDestination) { path.append(destination) }
    func pop() { _ = path.popLast() }
    func popToRoot() { path.removeAll() }

    /// Opens the login page on top of whatever screen is showing.
    func showLogin() {
        guard path.last != .login else { return }
        path.append(.login)
    }

    /// After logging in: back to the screen the login page was opened from.
    func finishLogin() {
        if path.last == .login { path.removeLast() }
    }
}