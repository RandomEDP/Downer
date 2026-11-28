import Foundation

extension Game {
    /// Sample data for previews and tests only.
    static func preview(status: GameStatus) -> Game {
        let teams = [Team(name: "Bogeymen"), Team(name: "Hole in Ones")]
        let players = [
            Player(name: "Ethan", teamID: teams[0].id),
            Player(name: "Sam", teamID: teams[0].id),
            Player(name: "Alex", teamID: teams[1].id),
            Player(name: "Jo", teamID: teams[1].id),
        ]
        // A walk around Soho, London. The last two pubs are typed in, so they have no pin.
        let pins: [(String, Double, Double)] = [
            ("The Crown", 51.5136, -0.1300), ("The Dog and Duck", 51.5143, -0.1318),
            ("The Coach and Horses", 51.5130, -0.1313), ("The French House", 51.5126, -0.1322),
            ("The Blue Posts", 51.5122, -0.1365), ("The Lyric", 51.5113, -0.1345),
            ("The Champion", 51.5160, -0.1357),
        ]
        var holes = Hole.defaultCourse()
        for (index, pin) in pins.enumerated() where holes.indices.contains(index) {
            holes[index].pubName = pin.0
            holes[index].latitude = pin.1
            holes[index].longitude = pin.2
        }
        let penalties = PenaltyRule.defaultRules()
        var game = Game(
            code: "PUB123", name: "Ethan's birthday", organiserToken: UUID(),
            holes: holes, penalties: penalties, teams: teams, players: players,
            status: status, currentHoleIndex: status == .lobby ? 0 : 2
        )
        if status != .lobby {
            for (p, player) in players.enumerated() {
                for (h, hole) in holes.prefix(status == .finished ? holes.count : 2).enumerated() {
                    game.scores.append(Score(
                        playerID: player.id, holeID: hole.id,
                        sips: max(1, hole.par + (p + h) % 3 - 1),
                        penaltyIDs: (p + h) % 4 == 0 ? [penalties[0].id] : []
                    ))
                }
            }
        }
        return game
    }
}
