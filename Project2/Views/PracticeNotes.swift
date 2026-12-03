import SwiftUI

/// Notes tab root: shows the login screen until the user is logged in, then the
/// Practice Notes list.
struct PracticeNotes: View {
    @Environment(AccountService.self) private var accounts

    var body: some View {
        if let account = accounts.currentAccount {
            PracticeNotesList(account: account)
        } else {
            LoginView()
        }
    }
}

// MARK: - Practice Notes list

private struct PracticeNotesList: View {
    @EnvironmentObject private var router: Router
    @Environment(AccountService.self) private var accounts
    @Environment(PracticeJournal.self) private var journal: PracticeJournal?
    let account: Account

    @State private var width: CGFloat = 0
    @Environment(\.isWideLayout) private var isWide

    /// On wide screens the list keeps a readable width instead of stretching.
    /// On the Mac (whose lists aren't inset like iOS's) it always has margins.
    private var listSideMargin: CGFloat {
        #if os(macOS)
        max((width - 760) / 2, 24)
        #else
        isWide ? max((width - 760) / 2, 32) : 16
        #endif
    }

    var body: some View {
        Group {
            if let journal, !journal.hasLoaded {
                ProgressView()
            } else if let error = journal?.loadError, journal?.practiceNotes.isEmpty ?? true {
                ContentUnavailableView(
                    "Couldn't Load Practice Notes",
                    systemImage: "exclamationmark.icloud",
                    description: Text(error)
                )
            } else if journal?.practiceNotes.isEmpty ?? true {
                ContentUnavailableView(
                    "No Practice Notes",
                    systemImage: "note.text",
                    description: Text("Tap + to write about today's practice.")
                )
            } else {
                List {
                    ForEach(journal?.days ?? []) { day in
                        Section {
                            ForEach(day.practiceNotes) { practiceNote in
                                Button {
                                    router.push(.practiceNote(practiceNote))
                                } label: {
                                    row(for: practiceNote)
                                }
                                .buttonStyle(.plain)
                                #if os(macOS)
                                // The Mac list isn't inset, so each row is its
                                // own rounded card.
                                .padding(.vertical, 6)
                                .listRowBackground(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(Theme.surface)
                                        .padding(.vertical, 3)
                                )
                                .listRowSeparator(.hidden)
                                #else
                                .listRowBackground(Theme.surface)
                                .listRowSeparatorTint(Theme.divider)
                                #endif
                            }
                        } header: {
                            Text(day.startOfDay.formatted(.dateTime.weekday(.wide).month(.abbreviated).day().year()))
                                .font(Theme.heading(.subheadline))
                                .foregroundStyle(Theme.secondaryText)
                                .textCase(nil)
                        }
                    }
                }
                #if os(macOS)
                // contentMargins doesn't inset the Mac's list rows, so pad it.
                .padding(.horizontal, listSideMargin)
                #else
                // Inset like Settings: margins at the sides, rounded groups.
                .listStyle(.insetGrouped)
                .contentMargins(.horizontal, listSideMargin, for: .scrollContent)
                #endif
                .scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, isWide ? 60 : 44)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack {
                Spacer()
                addButton
            }
            .padding(isWide ? 32 : 20)
        }
        .themedScreen(title: "Practice Notes")
        .errorAlert("Couldn't Update Practice Note", message: Binding(
            get: { journal?.writeFailure },
            set: { if $0 == nil { journal?.dismissWriteFailure() } }
        ))
    }

    private func row(for practiceNote: PracticeNote) -> some View {
        HStack {
            Text(practiceNote.listTitle())
                .font(isWide ? .title3 : .body)
                .foregroundStyle(Theme.primaryText)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.secondaryText.opacity(0.7))
        }
        .contentShape(Rectangle())
    }

    private var addButton: some View {
        Button {
            if let journal {
                router.push(.practiceNote(journal.newPracticeNote()))
            }
        } label: {
            Image(systemName: "plus")
                .font((isWide ? Font.title : .title2).weight(.semibold))
                .foregroundStyle(Theme.background)
                .frame(width: isWide ? 72 : 60, height: isWide ? 72 : 60)
                .background(Theme.accent, in: Circle())
                .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("New Practice Note")
    }
}

#Preview {
    NavigationStack { PracticeNotes() }
        .environmentObject(Router())
        .environment(AccountService.forPreview())
}
