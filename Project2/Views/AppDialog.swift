import SwiftUI

/// A choice in an `appDialog`. Every dialog also has Cancel.
struct DialogButton {
    let title: String
    var isDestructive = false
    let action: () -> Void
}

extension View {
    /// Asks the user to confirm or choose something, with optional text
    /// fields. Built from ordinary buttons in a small sheet rather than the
    /// system alert, whose buttons ignored clicks on the iPad in Device Hub.
    /// The chosen action runs once the dialog has closed.
    func appDialog<Fields: View>(
        _ title: String,
        message: String? = nil,
        isPresented: Binding<Bool>,
        buttons: [DialogButton],
        @ViewBuilder fields: @escaping () -> Fields = { EmptyView() }
    ) -> some View {
        modifier(AppDialogPresenter(title: title, message: message, isPresented: isPresented,
                                    buttons: buttons, fields: fields))
    }
}

private struct AppDialogPresenter<Fields: View>: ViewModifier {
    let title: String
    let message: String?
    @Binding var isPresented: Bool
    let buttons: [DialogButton]
    @ViewBuilder let fields: () -> Fields

    @State private var chosen: (() -> Void)?
    @State private var height: CGFloat = 240

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: runChosenAction) {
            ScrollView {
                dialog.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(idealWidth: 380, idealHeight: height)
            .background(Theme.background.ignoresSafeArea())
            .tint(Theme.accent)
            .presentationDetents([.height(height)])
            .modifier(FittedPresentation())
        }
    }

    private func runChosenAction() {
        let action = chosen
        chosen = nil
        action?()
    }

    private var dialog: some View {
        VStack(spacing: 16) {
            Text(title)
                .font(Theme.heading(.title3))
                .foregroundStyle(Theme.primaryText)
                .accessibilityAddTraits(.isHeader)
            if let message {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }
            fields()
            VStack(spacing: 10) {
                ForEach(buttons, id: \.title) { button in
                    Button {
                        chosen = button.action
                        isPresented = false
                    } label: {
                        label(button.title)
                            .foregroundStyle(Theme.background)
                            .background(button.isDestructive ? Theme.sharp : Theme.accent, in: RoundedRectangle(cornerRadius: 12))
                    }
                }
                Button { isPresented = false } label: {
                    label("Cancel")
                        .foregroundStyle(Theme.primaryText)
                        .themedCard(cornerRadius: 12)
                }
                .keyboardShortcut(.cancelAction)
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .multilineTextAlignment(.center)
        .padding(24)
        .frame(maxWidth: .infinity)
    }

    private func label(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .contentShape(Rectangle())
    }
}

extension View {
    /// The look of a text field inside an `appDialog`.
    func dialogField() -> some View {
        textFieldStyle(.plain)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 14)
            .frame(height: 46)
            .foregroundStyle(Theme.primaryText)
            .themedCard(cornerRadius: 12)
    }
}
