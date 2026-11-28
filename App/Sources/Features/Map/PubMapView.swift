import MapKit
import SwiftUI

/// The route on a map: numbered pins in hole order, the current pub flagged, and every pub
/// (pinned or typed in) listed with one tap to Apple Maps.
struct PubMapView: View {
    let game: Game

    @State private var position: MapCameraPosition = .automatic
    @State private var selection: Hole.ID?
    @State private var hasFramedRoute = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pinned = game.pinnedHoles
        SplitRegions {
            if pinned.isEmpty {
                ContentUnavailableView {
                    Label("No pubs on the map", systemImage: "mappin.slash")
                } description: {
                    Text("These pubs were typed in by name. Open one in Apple Maps to find it.")
                }
            } else {
                RouteMap(pinned: pinned, position: $position, selection: $selection)
            }
        } secondary: {
            PubList(game: game, selection: selection, select: focus)
        }
        .navigationTitle("Map")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !pinned.isEmpty {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Show whole route", systemImage: "point.topleft.down.to.point.bottomright.curvepath") {
                        frameRoute(animated: true)
                    }
                }
            }
        }
        .onAppear {
            // Frame the route once; after that keep wherever the user panned to across tab switches.
            guard !hasFramedRoute else { return }
            hasFramedRoute = true
            frameRoute(animated: false)
        }
    }

    private func frameRoute(animated: Bool) {
        guard let region = AppleMaps.camera(fitting: game.pinnedHoles.map(\.coordinate)) else { return }
        move(to: .region(region), animated: animated)
    }

    private func focus(on hole: Hole) {
        selection = hole.id
        guard let coordinate = hole.coordinate else { return }
        move(to: .region(MKCoordinateRegion(center: coordinate, latitudinalMeters: 600, longitudinalMeters: 600)), animated: true)
    }

    private func move(to camera: MapCameraPosition, animated: Bool) {
        if animated && !reduceMotion {
            withAnimation { position = camera }
        } else {
            position = camera
        }
    }
}

private struct RouteMap: View {
    let pinned: [PinnedHole]
    @Binding var position: MapCameraPosition
    @Binding var selection: Hole.ID?

    var body: some View {
        Map(position: $position, selection: $selection) {
            if pinned.count > 1 {
                MapPolyline(coordinates: pinned.map(\.coordinate))
                    .stroke(.tint, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round, dash: [8, 8]))
            }
            ForEach(pinned) { pin in
                marker(for: pin)
            }
            UserAnnotation()
        }
        .mapControls {
            MapCompass()
            MapScaleView()
        }
    }

    /// Numbered pins; the current pub gets a flag and red, done pubs go grey.
    @MapContentBuilder
    private func marker(for pin: PinnedHole) -> some MapContent {
        let title = "\(pin.number). \(pin.hole.pubName)"
        switch pin.stage {
        case .current:
            Marker(title + " (now)", systemImage: "flag.fill", coordinate: pin.coordinate)
                .tint(.red)
                .tag(pin.id)
        case .done:
            Marker(title, monogram: Text("\(pin.number)"), coordinate: pin.coordinate)
                .tint(.gray)
                .tag(pin.id)
        case .upcoming:
            Marker(title, monogram: Text("\(pin.number)"), coordinate: pin.coordinate)
                .tint(Color.accentColor)
                .tag(pin.id)
        }
    }
}

private struct PubList: View {
    let game: Game
    let selection: Hole.ID?
    let select: (Hole) -> Void

    var body: some View {
        let near = game.routeCenter
        ScrollViewReader { proxy in
            List {
                Section {
                    ForEach(Array(game.holes.enumerated()), id: \.element.id) { index, hole in
                        PubRow(
                            hole: hole,
                            number: index + 1,
                            stage: game.stage(ofHoleAt: index),
                            isSelected: hole.id == selection,
                            near: near,
                            select: { select(hole) }
                        )
                        .id(hole.id)
                    }
                } header: {
                    Text("Route")
                } footer: {
                    if game.holes.contains(where: { !$0.hasLocation }) {
                        Text("Pubs that were typed in have no pin. Apple Maps searches for them by name.")
                    }
                }
            }
            .onChange(of: selection) { _, id in
                guard let id else { return }
                withAnimation { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }
}

private struct PubRow: View {
    let hole: Hole
    let number: Int
    let stage: HoleStage
    let isSelected: Bool
    let near: CLLocationCoordinate2D?
    let select: () -> Void

    var body: some View {
        AdaptiveRow {
            if hole.hasLocation {
                Button(action: select) { details }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows the pub on the map")
            } else {
                details
            }
        } trailing: {
            OpenInMapsButton(hole: hole, near: near, title: "Maps")
                .buttonStyle(.bordered)
                .frame(minHeight: 44)
        }
        .frame(minHeight: 44)
        .listRowBackground(isSelected ? Color(.tertiarySystemFill) : nil)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var details: some View {
        HStack(spacing: 12) {
            Group {
                if stage == .done {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                } else {
                    Text("\(number)")
                        .foregroundStyle(stage == .current ? Color.red : Color.accentColor)
                }
            }
            .font(.headline.monospacedDigit())
            .frame(minWidth: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(hole.pubName)
                    .font(stage == .current ? .body.weight(.semibold) : .body)
                Text(statusLine)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if !hole.hasLocation {
                    Label("Not on the map", systemImage: "mappin.slash")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if !hole.address.isEmpty {
                    Text(hole.address)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var statusLine: String {
        let drink = "\(hole.drink) · par \(hole.par)"
        switch stage {
        case .current: return "Now · \(drink)"
        case .done: return "Done · \(drink)"
        case .upcoming: return drink
        }
    }

    private var accessibilityText: String {
        var parts = ["Hole \(number)", hole.pubName, statusLine]
        if !hole.hasLocation { parts.append("Not on the map") }
        return parts.joined(separator: ", ")
    }
}

#Preview {
    NavigationStack {
        PubMapView(game: .preview(status: .live))
    }
}
