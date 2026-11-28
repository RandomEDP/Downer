import MapKit

extension Hole {
    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

extension Game {
    /// Pinned holes in route order, with their hole number (1-based) and stage.
    var pinnedHoles: [PinnedHole] {
        holes.enumerated().compactMap { index, hole in
            hole.coordinate.map { PinnedHole(hole: hole, number: index + 1, stage: stage(ofHoleAt: index), coordinate: $0) }
        }
    }

    /// Middle of the pinned pubs. Used to keep Apple Maps searches for typed-in pubs local.
    var routeCenter: CLLocationCoordinate2D? {
        let coordinates = holes.compactMap(\.coordinate)
        guard !coordinates.isEmpty else { return nil }
        let count = Double(coordinates.count)
        return CLLocationCoordinate2D(
            latitude: coordinates.map(\.latitude).reduce(0, +) / count,
            longitude: coordinates.map(\.longitude).reduce(0, +) / count
        )
    }
}

struct PinnedHole: Identifiable {
    let hole: Hole
    let number: Int
    let stage: HoleStage
    let coordinate: CLLocationCoordinate2D
    var id: Hole.ID { hole.id }
}

/// Handing a pub over to Apple Maps.
enum AppleMaps {
    /// A map item for a pinned pub, which Apple Maps opens with walking directions.
    static func mapItem(for hole: Hole) -> MKMapItem? {
        guard let coordinate = hole.coordinate else { return nil }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
        item.name = hole.pubName
        return item
    }

    /// An Apple Maps search for a pub typed in by name (plus its address if there is one),
    /// centred on the rest of the route when any of it is pinned.
    static func searchURL(for hole: Hole, near center: CLLocationCoordinate2D? = nil) -> URL? {
        let query = [hole.pubName, hole.address]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
        guard !query.isEmpty else { return nil }
        var components = URLComponents(string: "https://maps.apple.com/")
        var items = [URLQueryItem(name: "q", value: query)]
        if let center {
            items.append(URLQueryItem(name: "sll", value: "\(center.latitude),\(center.longitude)"))
        }
        components?.queryItems = items
        return components?.url
    }

    /// Frames the whole route with some room around it.
    static func camera(fitting coordinates: [CLLocationCoordinate2D]) -> MKCoordinateRegion? {
        guard let first = coordinates.first else { return nil }
        guard coordinates.count > 1 else {
            return MKCoordinateRegion(center: first, latitudinalMeters: 800, longitudinalMeters: 800)
        }
        let rect = coordinates.reduce(MKMapRect.null) { rect, coordinate in
            let point = MKMapPoint(coordinate)
            return rect.union(MKMapRect(x: point.x, y: point.y, width: 0, height: 0))
        }
        let minimumPadding = MKMapPointsPerMeterAtLatitude(first.latitude) * 150
        let padded = rect.insetBy(
            dx: -max(rect.width * 0.2, minimumPadding),
            dy: -max(rect.height * 0.2, minimumPadding)
        )
        return MKCoordinateRegion(padded)
    }
}
