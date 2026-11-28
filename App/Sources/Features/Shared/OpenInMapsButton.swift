import MapKit
import SwiftUI

/// One tap to Apple Maps: walking directions to a pinned pub, or a search by name for a typed-in one.
struct OpenInMapsButton: View {
    @Environment(\.openURL) private var openURL

    let hole: Hole
    /// The rest of the route, so a search by name stays nearby.
    var near: CLLocationCoordinate2D?
    var title: LocalizedStringKey = "Open in Apple Maps"

    var body: some View {
        Button(action: open) {
            Label(title, systemImage: "map")
        }
        .accessibilityLabel("Open \(hole.pubName) in Apple Maps")
        .accessibilityHint(Text(hole.hasLocation ? "Shows walking directions." : "Searches for the pub by name."))
    }

    private func open() {
        if let item = AppleMaps.mapItem(for: hole) {
            item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
        } else if let url = AppleMaps.searchURL(for: hole, near: near) {
            openURL(url)
        }
    }
}
