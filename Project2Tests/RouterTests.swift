import Foundation
import Testing
@testable import Project2

@MainActor
struct RouterTests {
    static let practiceNote = PracticeNote(id: "p", userID: "u", title: "Bach", body: "",
                                           createdAt: .now, updatedAt: .now)

    @Test func loggingInFromTheAccountMenuReturnsToTheSameScreen() {
        let router = Router()
        router.select(.practiceNotes)
        router.push(.practiceNote(Self.practiceNote))

        router.showLogin()
        #expect(router.path == [.practiceNote(Self.practiceNote), .login])

        router.finishLogin()
        #expect(router.path == [.practiceNote(Self.practiceNote)])
        #expect(router.selectedTab == .practiceNotes)
    }

    @Test func loggingInFromATabsFirstScreenReturnsToThatTab() {
        let router = Router()
        router.select(.metronome)

        router.showLogin()
        router.finishLogin()

        #expect(router.path.isEmpty)
        #expect(router.selectedTab == .metronome)
    }

    @Test func theLoginPageIsNeverOpenedTwice() {
        let router = Router()
        router.showLogin()
        router.showLogin()
        #expect(router.path == [.login])
    }
}
