import Foundation
import Testing
@testable import Downer

struct PubMapTests {
    @Test func savedGamesWithoutLocationsStillLoad() throws {
        var old = Hole(pubName: "The Crown", drink: "Pint", par: 5)
        old.latitude = nil
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as! [String: Any]
        json["latitude"] = nil
        json["longitude"] = nil
        let hole = try JSONDecoder().decode(Hole.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(hole.pubName == "The Crown")
        #expect(!hole.hasLocation)
        #expect(hole.coordinate == nil)
    }

    @Test func badLocationsAreDropped() {
        var hole = Hole(pubName: "Pub", drink: "Pint", par: 5, latitude: 95, longitude: 0)
        hole.validateLocation()
        #expect(hole.latitude == nil && hole.longitude == nil)

        hole = Hole(pubName: "Pub", drink: "Pint", par: 5, latitude: 51.5, longitude: nil)
        hole.validateLocation()
        #expect(hole.latitude == nil)

        hole = Hole(pubName: "Pub", drink: "Pint", par: 5, latitude: 51.5, longitude: -0.13)
        hole.validateLocation()
        #expect(hole.hasLocation)
    }

    @Test func stagesFollowTheRound() {
        let live = Game.preview(status: .live) // on hole 3
        #expect(live.stage(ofHoleAt: 1) == .done)
        #expect(live.stage(ofHoleAt: 2) == .current)
        #expect(live.stage(ofHoleAt: 3) == .upcoming)
        #expect(Game.preview(status: .lobby).stage(ofHoleAt: 0) == .upcoming)
        #expect(Game.preview(status: .finished).stage(ofHoleAt: 8) == .done)
    }

    @Test func onlyPinnedPubsGoOnTheMapInRouteOrder() {
        let game = Game.preview(status: .live)
        let pinned = game.pinnedHoles
        #expect(pinned.count == 7)
        #expect(pinned.map(\.number) == Array(1...7))
        #expect(pinned[2].stage == .current)
        #expect(game.routeCenter != nil)
        #expect(AppleMaps.camera(fitting: pinned.map(\.coordinate)) != nil)
    }

    @Test func pinnedPubOpensAsMapItem() {
        let hole = Hole(pubName: "The Crown", drink: "Pint", par: 5, latitude: 51.5136, longitude: -0.13)
        let item = AppleMaps.mapItem(for: hole)
        #expect(item?.name == "The Crown")
        #expect(AppleMaps.mapItem(for: Hole(pubName: "Typed", drink: "Pint", par: 5)) == nil)
    }

    @Test func typedPubSearchesByNameNearTheRoute() throws {
        let hole = Hole(pubName: "The Old Bell ", address: "Fleet St", drink: "Pint", par: 5)
        let center = Game.preview(status: .live).routeCenter
        let url = try #require(AppleMaps.searchURL(for: hole, near: center))
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        #expect(url.host() == "maps.apple.com")
        #expect(items.first { $0.name == "q" }?.value == "The Old Bell, Fleet St")
        #expect(items.contains { $0.name == "sll" })

        let bare = try #require(AppleMaps.searchURL(for: Hole(pubName: "The Old Bell", drink: "Pint", par: 5)))
        #expect(!bare.absoluteString.contains("sll"))
        #expect(AppleMaps.searchURL(for: Hole(pubName: "  ", drink: "Pint", par: 5)) == nil)
    }

    @Test func createKeepsValidPins() async throws {
        var holes = Hole.defaultCourse()
        holes[0].latitude = 51.5
        holes[0].longitude = -0.13
        holes[1].latitude = 200
        holes[1].longitude = 0
        let setup = GameSetup(name: "Golf", organiserName: "", organiserPlays: false, holes: holes, penalties: [])
        let game = try await LocalGameRepository(fileURL: nil).createGame(setup, organiserToken: UUID())
        #expect(game.holes[0].hasLocation)
        #expect(!game.holes[1].hasLocation)
    }
}
