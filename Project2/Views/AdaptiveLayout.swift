import SwiftUI

extension EnvironmentValues {
    /// True when the window has room for larger controls: iPad full screen (or
    /// a large split view) and big Mac windows. False on iPhone in either
    /// orientation and in narrow iPad split views. Set by `RootView`.
    @Entry var isWideLayout = false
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
