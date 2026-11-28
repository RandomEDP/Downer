import SwiftUI

/// Two peer regions of list sections. On compact width (outer iPhone display, iPhone Duo folded)
/// they stack in one list; with regular width (iPhone Duo inner display, landscape Pro Max) they sit
/// side by side, so the gutter lands over the fold when the device is open.
///
/// The iOS 27.1 `ArrangementView` would do this natively, but CI builds with the iOS 26 SDK, so this
/// is the documented `HStack` fallback. Swap it in once the build moves to Xcode 27.1.
struct SplitSections<Primary: View, Secondary: View>: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ViewBuilder let primary: Primary
    @ViewBuilder let secondary: Secondary

    var body: some View {
        if horizontalSizeClass == .regular && !dynamicTypeSize.isAccessibilitySize {
            HStack(spacing: 0) {
                List { primary }
                    .accessibilitySortPriority(2)
                Divider().ignoresSafeArea(edges: .vertical)
                List { secondary }
                    .accessibilitySortPriority(1)
            }
        } else {
            List {
                primary
                secondary
            }
        }
    }
}

/// Two peer regions that aren't both lists, such as a map beside a list. Stacked on a portrait
/// iPhone (and iPhone Duo folded); side by side with regular width (iPhone Duo inner display) or
/// compact height (landscape), so the divider lands over the fold when the device is open.
///
/// Uses `AnyLayout` so both regions keep their identity, and state such as the map camera, when
/// the device folds or rotates. Same `ArrangementView` note as `SplitSections`.
struct SplitRegions<Primary: View, Secondary: View>: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.displayScale) private var displayScale

    @ViewBuilder let primary: Primary
    @ViewBuilder let secondary: Secondary

    var body: some View {
        let sideBySide = horizontalSizeClass == .regular || verticalSizeClass == .compact
        let layout = sideBySide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
        let hairline = 1 / displayScale
        layout {
            primary
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilitySortPriority(2)
            Rectangle()
                .fill(.separator)
                .frame(width: sideBySide ? hairline : nil, height: sideBySide ? nil : hairline)
                .accessibilityHidden(true)
            secondary
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilitySortPriority(1)
        }
    }
}

/// Rows that put a label and a value side by side, stacking them at accessibility text sizes so
/// nothing truncates.
struct AdaptiveRow<Leading: View, Trailing: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            leading
            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 8) }
            trailing
        }
    }
}

extension View {
    /// Bottom action bar. Uses `safeAreaBar` on iOS 26 for the system bar appearance and
    /// scroll-edge effect, and falls back to `safeAreaInset` with a bar material.
    @ViewBuilder
    func bottomActionBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(iOS 26, *) {
            safeAreaBar(edge: .bottom) {
                bar()
                    .padding(16)
                    .frame(maxWidth: 600)
            }
        } else {
            safeAreaInset(edge: .bottom) {
                bar()
                    .padding(16)
                    .frame(maxWidth: 600)
                    .frame(maxWidth: .infinity)
                    .background(.bar)
            }
        }
    }
}
