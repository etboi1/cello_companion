import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// MARK: - Appearance

/// Light or dark: follows the system until the user picks one, then that
/// choice is remembered on this device (like the Reference pitch).
enum AppearanceSetting: String, CaseIterable, Identifiable {
    case system, light, dark

    static let storageKey = "appearance"

    var id: Self { self }

    var label: String {
        switch self {
        case .system: "Same as System Settings"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var symbol: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }

    /// Applies the choice to every window, including sheets already open.
    /// (SwiftUI's preferredColorScheme doesn't reliably switch back to the
    /// system's appearance, so this sets it at the window/app level.)
    func apply() {
        #if os(iOS)
        let style: UIUserInterfaceStyle = switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
        for scene in UIApplication.shared.connectedScenes {
            for window in (scene as? UIWindowScene)?.windows ?? [] {
                window.overrideUserInterfaceStyle = style
            }
        }
        #elseif os(macOS)
        NSApplication.shared.appearance = switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
        #endif
    }
}

// MARK: - Reference pitch controls

/// The A4 Reference pitch: a readout, −/+ and a slider (415–445 Hz), and a
/// reset to 440. Used in Settings and from Detect's reference button.
struct ReferencePitchControls: View {
    @Binding var referenceA4Hz: Double

    private var range: ClosedRange<Double> { ReferencePitch.range }

    var body: some View {
        VStack(spacing: 20) {
            Text("\(referenceA4Hz.formatted(.number.precision(.fractionLength(0)))) Hz")
                .font(Theme.display(size: 48).monospacedDigit())
                .contentTransition(.numericText(value: referenceA4Hz))
                .accessibilityLabel("A4 equals \(Int(referenceA4Hz)) hertz")

            HStack(spacing: 12) {
                stepButton("minus", change: -1)
                    .disabled(referenceA4Hz <= range.lowerBound)
                    .accessibilityLabel("Lower reference pitch")

                Slider(value: $referenceA4Hz, in: range, step: 1) {
                    Text("Reference pitch")
                } minimumValueLabel: {
                    Text(range.lowerBound.formatted(.number.precision(.fractionLength(0)))).font(.caption).monospacedDigit()
                } maximumValueLabel: {
                    Text(range.upperBound.formatted(.number.precision(.fractionLength(0)))).font(.caption).monospacedDigit()
                }

                stepButton("plus", change: 1)
                    .disabled(referenceA4Hz >= range.upperBound)
                    .accessibilityLabel("Raise reference pitch")
            }

            Button("Reset to 440 Hz") {
                withAnimation { referenceA4Hz = ReferencePitch.default }
            }
            .disabled(referenceA4Hz == ReferencePitch.default)
        }
    }

    private func stepButton(_ symbol: String, change: Double) -> some View {
        Button {
            withAnimation {
                referenceA4Hz = ReferencePitch.clamped(referenceA4Hz + change)
            }
        } label: {
            Image(systemName: symbol)
                .font(.headline)
                .frame(width: 44, height: 44)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
    }
}

// MARK: - Settings sheet

struct SettingsSheet: View {
    @Environment(AudioCoordinator.self) private var audio
    @AppStorage(AppearanceSetting.storageKey) private var appearance: AppearanceSetting = .system
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            FittingScrollView { content }
                .themedScreen(title: "Settings", showsAppControls: false)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
        .sheetSizedToContent { content }
    }

    private var content: some View {
        @Bindable var audio = audio
        return VStack(alignment: .leading, spacing: 28) {
            section("Appearance") {
                VStack(spacing: 0) {
                    ForEach(AppearanceSetting.allCases) { option in
                        appearanceRow(option)
                        if option != AppearanceSetting.allCases.last {
                            Theme.divider.frame(height: 1)
                        }
                    }
                }
            }

            section("Reference Pitch (A4)") {
                ReferencePitchControls(referenceA4Hz: $audio.referencePitch)
                    .padding(.vertical, 8)
            }
        }
        .padding(24)
        .frame(idealWidth: 460)
    }

    private func appearanceRow(_ option: AppearanceSetting) -> some View {
        Button {
            appearance = option
        } label: {
            HStack(spacing: 12) {
                Image(systemName: option.symbol)
                    .frame(width: 24)
                    .foregroundStyle(Theme.accent)
                Text(option.label)
                    .foregroundStyle(Theme.primaryText)
                Spacer()
                if appearance == option {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.accent)
                }
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(appearance == option ? .isSelected : [])
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(Theme.heading(.headline))
            content()
                .padding(16)
                .frame(maxWidth: .infinity)
                .themedCard()
        }
    }
}

// MARK: - Account menu and settings button on every screen

/// The account menu (top left) and the Settings button (top right) that every
/// screen shows, with what they open: Settings, the login page, Log Out, and
/// Delete Account (confirmed with the password).
struct AppControls: ViewModifier {
    var showsAccountMenu = true

    @EnvironmentObject private var router: Router
    @Environment(AccountService.self) private var accounts
    @Environment(PracticeJournal.self) private var journal: PracticeJournal?

    @State private var showingSettings = false
    @State private var confirmingDelete = false
    @State private var password = ""
    @State private var isDeleting = false
    @State private var accountError: String?

    func body(content: Content) -> some View {
        content
            .toolbar {
                if showsAccountMenu {
                    ToolbarItem(placement: .navigation) { accountMenu }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Settings", systemImage: "gearshape") { showingSettings = true }
                }
            }
            .sheet(isPresented: $showingSettings) { SettingsSheet() }
            .alert("Delete your account?", isPresented: $confirmingDelete) {
                SecureField("Password", text: $password)
                Button("Delete Account", role: .destructive, action: deleteAccount)
                Button("Cancel", role: .cancel) { password = "" }
            } message: {
                Text("Your account and all your Practice Notes and Recordings will be deleted. This can't be undone. Enter your password to confirm.")
            }
            .errorAlert("Account", message: $accountError)
            .overlay {
                if isDeleting {
                    ProgressView("Deleting account…")
                        .padding(24)
                        .themedCard()
                }
            }
            .disabled(isDeleting)
    }

    private var accountMenu: some View {
        Menu {
            if let account = accounts.currentAccount {
                Section {
                    Button("Log Out", systemImage: "rectangle.portrait.and.arrow.right", action: logOut)
                    Button("Delete Account…", systemImage: "person.crop.circle.badge.xmark", role: .destructive) {
                        password = ""
                        confirmingDelete = true
                    }
                } header: {
                    Text(account.displayName.isEmpty ? account.email : "\(account.displayName)\n\(account.email)")
                }
            } else {
                Button("Log In", systemImage: "person.crop.circle") { router.showLogin() }
            }
        } label: {
            Image(systemName: accounts.currentAccount == nil ? "person.crop.circle" : "person.crop.circle.fill")
        }
        .accessibilityLabel("Account")
    }

    private func logOut() {
        do {
            try accounts.logOut()
            router.popToRoot()
        } catch {
            accountError = "Couldn't log out: \(error.localizedDescription)"
        }
    }

    private func deleteAccount() {
        guard let uid = accounts.currentAccount?.uid else { return }
        let journal = self.journal ?? PracticeJournal(userID: uid)
        let password = self.password
        self.password = ""
        isDeleting = true
        Task {
            defer { isDeleting = false }
            do {
                try await accounts.deleteAccount(password: password) { try await journal.deleteEverything() }
                router.popToRoot()
            } catch {
                accountError = "Couldn't delete your account: \(error.localizedDescription)"
            }
        }
    }
}
