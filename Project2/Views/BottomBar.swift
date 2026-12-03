import SwiftUI

struct BottomBar: View {
    @EnvironmentObject var router: Router
    @Environment(\.isShortLayout) private var isShort

    var body: some View {
        HStack {
            item("Tuner", "tuningfork", .tuner)
            item("Metronome", "metronome", .metronome)
            item("Notes", "note.text", .practiceNotes)
        }
        .padding(.vertical, isShort ? 4 : 8)
        .background(Theme.surface)
        .overlay(alignment: .top) { Theme.divider.frame(height: 1) }
    }

    private func item(_ title: String, _ icon: String, _ tab: AppTab) -> some View {
        Button { router.select(tab) } label: {
            // In landscape: icon and label side by side, in a slim row.
            Group {
                if isShort {
                    HStack(spacing: 6) {
                        Image(systemName: icon)
                        Text(title).font(.caption)
                    }
                } else {
                    VStack(spacing: 2) {
                        Image(systemName: icon)
                        Text(title).font(.caption)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(router.selectedTab == tab ? Theme.accent : Theme.secondaryText)
    }
}