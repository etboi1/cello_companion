import SwiftUI

/// The app's look: a palette drawn from the cello itself (varnished maple,
/// dark ebony, rosin gold) and New York, Apple's serif, for titles and big
/// readouts. Every colour has a light and a dark variant in the asset catalog.
enum Theme {
    static let background = Color("ThemeBackground")
    static let surface = Color("ThemeSurface")
    static let primaryText = Color("ThemePrimaryText")
    static let secondaryText = Color("ThemeSecondaryText")
    /// Varnish: buttons, selection, highlights. (Also the app-wide tint.)
    static let accent = Color("AccentColor")
    /// Rosin gold: secondary highlights.
    static let gold = Color("ThemeGold")
    static let divider = Color("ThemeDivider")

    // Tuner and feedback
    static let inTune = Color("ThemeInTune")
    static let flat = Color("ThemeFlat")
    static let sharp = Color("ThemeSharp")

    /// Big readouts (Pitch, BPM, timer) and headings in New York.
    static func display(size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static func heading(_ style: Font.TextStyle = .headline) -> Font {
        .system(style, design: .serif).weight(.semibold)
    }

    static let cornerRadius: CGFloat = 14
}

extension View {
    /// A screen's shared look: its title centred in New York above the
    /// cream (or ebony) background, with the account menu and Settings
    /// button (sheets and the login page leave out what they don't need).
    @ViewBuilder
    func themedScreen(title: String, showsAppControls: Bool = true, showsAccountMenu: Bool = true) -> some View {
        let styled = self
            .navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .background(Theme.background.ignoresSafeArea())
            .foregroundStyle(Theme.primaryText)
            // Sheets don't inherit the app's tint, so every screen sets it.
            .tint(Theme.accent)
            #if os(macOS)
            // The Mac's title bar otherwise stays the system's near-white.
            .toolbarBackground(Theme.background, for: .windowToolbar)
            .toolbarBackground(.visible, for: .windowToolbar)
            #endif
        if showsAppControls {
            styled.modifier(AppControls(showsAccountMenu: showsAccountMenu))
        } else {
            styled
        }
    }

    /// A menu that looks like its label (a themed card), with no system
    /// pop-up button chrome or arrow on the Mac.
    func plainMenuStyle() -> some View {
        self
            .menuStyle(.button)
            .buttonStyle(.plain)
            #if os(macOS)
            .menuIndicator(.hidden)
            #endif
    }

    /// A rounded card on the surface colour with a hairline border.
    func themedCard(cornerRadius: CGFloat = Theme.cornerRadius) -> some View {
        self
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(Theme.divider, lineWidth: 1))
    }
}

#if os(iOS)
import UIKit

enum ThemeAppearance {
    /// Navigation bars: centred serif titles on the background colour, with
    /// no shadow line. Called once at launch.
    static func apply() {
        let titleFont = UIFont.preferredFont(forTextStyle: .headline)
        let serifTitle = titleFont.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: 0) } ?? titleFont
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(named: "ThemeBackground")
        appearance.shadowColor = .clear
        appearance.titleTextAttributes = [
            .font: UIFont(descriptor: serifTitle.fontDescriptor.withSymbolicTraits(.traitBold) ?? serifTitle.fontDescriptor, size: 0),
            .foregroundColor: UIColor(named: "ThemePrimaryText") ?? .label,
        ]
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
        UINavigationBar.appearance().compactAppearance = appearance

        // Segmented controls (Detect / Play Drone, Cello / Organ): a surface
        // track with the background colour for the selected segment.
        let segmented = UISegmentedControl.appearance()
        segmented.backgroundColor = UIColor(named: "ThemeSurface")
        segmented.selectedSegmentTintColor = UIColor(named: "ThemeBackground")
        segmented.setTitleTextAttributes([.foregroundColor: UIColor(named: "ThemeSecondaryText") ?? .secondaryLabel], for: .normal)
        segmented.setTitleTextAttributes([
            .foregroundColor: UIColor(named: "AccentColor") ?? .tintColor,
            .font: UIFont.systemFont(ofSize: 14, weight: .semibold),
        ], for: .selected)
    }
}
#endif
