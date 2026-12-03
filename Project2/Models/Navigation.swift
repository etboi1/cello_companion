import SwiftUI

// ======================================
// NAVIGATION DESTINATIONS
// ======================================

enum AppDestination: Hashable {
    case tuner(mode: String)
    case metronome
    case practiceNotes
    /// Open a Practice Note in the editor (a new one is unsaved until it has
    /// content).
    case practiceNote(PracticeNote)
    /// The full-screen recorder, saving to this Practice Note.
    case recorder(PracticeNote)
    /// The login page, opened from the account menu on top of the current
    /// screen; logging in returns to it.
    case login
}
