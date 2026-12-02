import SwiftUI

// ======================================
// NAVIGATION DESTINATIONS
// ======================================

enum AppDestination: Hashable {
    case tuner(mode: String)
    case metronome
    case practiceNotes
    case practiceNote(note: String)
    case recorder
}
