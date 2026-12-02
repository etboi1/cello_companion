import Foundation
public import Combine

enum AppTab: Hashable {
    case tuner, metronome, practiceNotes
}

@MainActor
final class Router: ObservableObject {
    @Published var path: [AppDestination] = []
    @Published var selectedTab: AppTab = .tuner

    func select(_ tab: AppTab) {
        selectedTab = tab
        path.removeAll()      // back to the tab's root, no back button
    }
    func push(_ destination: AppDestination) { path.append(destination) }
    func pop() { _ = path.popLast() }
    func popToRoot() { path.removeAll() }
}