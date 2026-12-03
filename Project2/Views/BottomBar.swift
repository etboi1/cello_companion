import SwiftUI

struct BottomBar: View {
    @EnvironmentObject var router: Router

    var body: some View {
        HStack {
            item("Tuner", "tuningfork", .tuner)
            item("Metronome", "metronome", .metronome)
            item("Notes", "note.text", .practiceNotes)
        }
        .padding(.vertical, 8)
        .background(Theme.surface)
        .overlay(alignment: .top) { Theme.divider.frame(height: 1) }
    }

    private func item(_ title: String, _ icon: String, _ tab: AppTab) -> some View {
        Button { router.select(tab) } label: {
            VStack(spacing: 2) {
                Image(systemName: icon)
                Text(title).font(.caption)
            }
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(router.selectedTab == tab ? Theme.accent : Theme.secondaryText)
    }
}