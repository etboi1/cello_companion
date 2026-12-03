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

    @State private var logOutError: String?
    @State private var width: CGFloat = 0
    @Environment(\.isWideLayout) private var isWide

    /// On wide screens the list keeps a readable width instead of stretching.
    private var listSideMargin: CGFloat {
        isWide ? max((width - 760) / 2, 32) : 0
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
                                .listRowBackground(Theme.surface)
                                .listRowSeparatorTint(Theme.divider)
                            }
                        } header: {
                            Text(day.startOfDay.formatted(.dateTime.weekday(.wide).month(.abbreviated).day().year()))
                                .font(Theme.heading(.subheadline))
                                .foregroundStyle(Theme.secondaryText)
                                .textCase(nil)
                        }
                    }
                }
                .contentMargins(.horizontal, listSideMargin, for: .scrollContent)
                .scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, isWide ? 60 : 44)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack {
                Spacer()
                addButton
            }
            .padding(isWide ? 32 : 20)
        }
        .themedScreen(title: "Practice Notes")
        .toolbar {
            ToolbarItem(placement: .navigation) {
                accountMenu
            }
        }
        .errorAlert("Couldn't Update Practice Note", message: Binding(
            get: { journal?.writeFailure },
            set: { if $0 == nil { journal?.dismissWriteFailure() } }
        ))
        .errorAlert("Couldn't log out", message: $logOutError)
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

    private var accountMenu: some View {
        Menu {
            Section {
                Button("Log Out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive, action: logOut)
            } header: {
                Text(account.displayName.isEmpty ? account.email : "\(account.displayName)\n\(account.email)")
            }
        } label: {
            Image(systemName: "person.crop.circle")
        }
        .accessibilityLabel("Account")
    }

    private func logOut() {
        do {
            try accounts.logOut()
            router.popToRoot()
        } catch {
            logOutError = error.localizedDescription
        }
    }
}

#Preview {
    NavigationStack { PracticeNotes() }
        .environmentObject(Router())
        .environment(AccountService.forPreview())
}
