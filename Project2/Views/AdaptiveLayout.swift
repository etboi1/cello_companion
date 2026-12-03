import SwiftUI

extension EnvironmentValues {
    /// True when the window has room for larger controls: iPad full screen (or
    /// a large split view) and big Mac windows. False on iPhone in either
    /// orientation and in narrow iPad split views. Set by `RootView`.
    @Entry var isWideLayout = false
    /// True when the window is short: an iPhone in landscape (or a short Mac
    /// window). Screens then lay out side by side so nothing needs scrolling.
    /// Set by `RootView`.
    @Entry var isShortLayout = false
}

extension CGSize {
    /// The size threshold for `isWideLayout`.
    var isWideLayout: Bool { width >= 700 && height >= 600 }
}

/// A scroll view whose content is at least as tall as the visible area.
/// Content that fits is positioned with `alignment` (centred by default) and
/// doesn't bounce; content that doesn't fit (e.g. iPhone landscape) scrolls.
/// The visible size is passed to `content` so it can size itself to fill.
struct FillingScrollView<Content: View>: View {
    var alignment: Alignment = .center
    @ViewBuilder let content: (CGSize) -> Content

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content(proxy.size)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: alignment)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}

/// Shows `content` as is when it fits the available height, and only
/// scrolls when it doesn't (e.g. a small phone in landscape).
struct FittingScrollView<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ViewThatFits(in: .vertical) {
            content()
            ScrollView { content() }
        }
    }
}

extension View {
    /// Sizes a sheet to its content: on iPad and Mac the sheet fits the
    /// content (where the system supports it); on iPhone its height is the
    /// content's height (plus the title bar), so nothing is cut off and
    /// nothing needs scrolling unless the screen is too short.
    func sheetSizedToContent<Content: View>(@ViewBuilder _ content: @escaping () -> Content) -> some View {
        modifier(SheetSizedToContent(measured: content))
    }
}

private struct SheetSizedToContent<Measured: View>: ViewModifier {
    let measured: () -> Measured
    @State private var contentHeight: CGFloat = 400

    /// Room for the sheet's title bar above the content.
    private let titleBarHeight: CGFloat = 64

    func body(content: Content) -> some View {
        content
            .background {
                // An invisible copy at its natural height, to measure.
                measured()
                    .fixedSize(horizontal: false, vertical: true)
                    .hidden()
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            // iPad and Mac size the sheet from this; iPhone uses the detent.
            .frame(idealWidth: 480, idealHeight: contentHeight + titleBarHeight)
            .presentationDetents([.height(contentHeight + titleBarHeight), .large])
            .modifier(FittedPresentation())
    }
}

private struct FittedPresentation: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 18.0, macOS 15.0, *) {
            content.presentationSizing(.fitted)
        } else {
            content
        }
    }
}
