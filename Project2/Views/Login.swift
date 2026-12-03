import SwiftUI

/// Log in, sign up, and forgot password. Shown in the Notes tab when the user
/// isn't logged in.
struct LoginView: View {
    enum Mode { case logIn, signUp, forgotPassword }

    @Environment(AccountService.self) private var accounts
    /// Called after logging in or signing up (e.g. to return to the screen
    /// the login page was opened from).
    var onLoggedIn: () -> Void = {}

    @State private var mode: Mode = .logIn
    @State private var email = ""
    @State private var password = ""
    @State private var displayName = ""
    @State private var resetEmailSent = false
    @State private var isWorking = false
    @State private var errorMessage: String?
    @Environment(\.isWideLayout) private var isWide

    private var canSubmit: Bool {
        guard !isWorking else { return false }
        let hasEmail = email.contains("@")
        switch mode {
        case .logIn: return hasEmail && !password.isEmpty
        case .signUp: return hasEmail && password.count >= 6 && !displayName.trimmingCharacters(in: .whitespaces).isEmpty
        case .forgotPassword: return hasEmail
        }
    }

    var body: some View {
        FillingScrollView { _ in
            VStack(spacing: 24) {
                VStack(spacing: 8) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: isWide ? 56 : 44))
                        .foregroundStyle(Theme.accent)
                    Text(heading)
                        .font(Theme.heading(.title))
                    Text(subheading)
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, isWide ? 0 : 24)

                VStack(spacing: 12) {
                    if mode == .signUp {
                        field {
                            TextField("Display name", text: $displayName)
                                .textContentType(.name)
                        }
                    }

                    field {
                        TextField("Email", text: $email)
                            .textContentType(.emailAddress)
                            .autocorrectionDisabled()
                            #if os(iOS)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            #endif
                    }

                    if mode != .forgotPassword {
                        field {
                            SecureField(mode == .signUp ? "Password (6+ characters)" : "Password", text: $password)
                                // Plain `.password`, not `.newPassword`: `.newPassword`
                                // triggers iOS's yellow "Strong Password" overlay, and
                                // without Associated Domains the generated password
                                // can't be reliably saved for this app's login.
                                .textContentType(.password)
                        }
                    }
                }

                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(Theme.sharp)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if mode == .forgotPassword && resetEmailSent {
                    Label("If an account exists for \(email), a reset link is on its way.", systemImage: "envelope.badge")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                }

                Button(action: submit) {
                    Group {
                        if isWorking {
                            ProgressView()
                        } else {
                            Text(submitTitle)
                        }
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: isWide ? 36 : 30)
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(Theme.background)
                .disabled(!canSubmit)

                VStack(spacing: 12) {
                    switch mode {
                    case .logIn:
                        Button("Forgot password?") { switchMode(to: .forgotPassword) }
                        Button("New here? Create an account") { switchMode(to: .signUp) }
                    case .signUp:
                        Button("Already have an account? Log in") { switchMode(to: .logIn) }
                    case .forgotPassword:
                        Button("Back to log in") { switchMode(to: .logIn) }
                    }
                }
                .font(.subheadline)
            }
            .padding(isWide ? 40 : 24)
            // On wide screens the form sits on a card in the middle of the page.
            .background {
                if isWide {
                    RoundedRectangle(cornerRadius: 28)
                        .fill(Theme.surface)
                }
            }
            .frame(maxWidth: isWide ? 520 : 440)
            .padding(isWide ? 32 : 0)
        }
        .scrollDismissesKeyboard(.interactively)
        .themedScreen(title: "", showsAccountMenu: false)
    }

    private var heading: String {
        switch mode {
        case .logIn: "Log In"
        case .signUp: "Create Account"
        case .forgotPassword: "Reset Password"
        }
    }

    private var subheading: String {
        switch mode {
        case .logIn: "Log in to keep your Practice Notes and Recordings in the cloud."
        case .signUp: "Your Practice Notes and Recordings are saved to your account."
        case .forgotPassword: "We'll email you a link to reset your password."
        }
    }

    private var submitTitle: String {
        switch mode {
        case .logIn: "Log In"
        case .signUp: "Sign Up"
        case .forgotPassword: "Send Reset Link"
        }
    }

    private func field<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 14)
            .frame(height: isWide ? 56 : 50)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
    }

    private func switchMode(to newMode: Mode) {
        withAnimation {
            mode = newMode
            password = ""
            resetEmailSent = false
            errorMessage = nil
        }
    }

    private func submit() {
        let email = email.trimmingCharacters(in: .whitespaces)
        let displayName = displayName.trimmingCharacters(in: .whitespaces)
        isWorking = true
        errorMessage = nil
        resetEmailSent = false

        Task {
            defer { isWorking = false }
            do {
                switch mode {
                case .logIn:
                    try await accounts.logIn(email: email, password: password)
                    onLoggedIn()
                case .signUp:
                    try await accounts.signUp(email: email, password: password, displayName: displayName)
                    onLoggedIn()
                case .forgotPassword:
                    try await accounts.sendPasswordReset(email: email)
                    withAnimation { resetEmailSent = true }
                }
            } catch {
                withAnimation { errorMessage = error.localizedDescription }
            }
        }
    }
}

#Preview {
    NavigationStack { LoginView() }
        .environment(AccountService.forPreview())
}
