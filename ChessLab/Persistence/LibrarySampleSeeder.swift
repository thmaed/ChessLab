import Foundation
import SwiftData

/// Peuple la bibliothèque d'un échantillon couvrant les QUATRE issues —
/// victoire des Blancs, victoire des Noirs, nulle, partie inachevée.
///
/// Activé par l'argument de lancement `-seedLibrarySample`, même parti pris
/// que ``LayoutTraitsProbe`` et ``SkeletonOverride`` : sans lui, un écran dont
/// l'apparence dépend des données ne se vérifie qu'en jouant des parties à la
/// main, autrement dit jamais. Les pastilles de résultat, en particulier, ne
/// se jugent qu'avec les quatre cas côte à côte.
///
/// **Tout ce fichier est compilé sous `#if DEBUG`** : rien n'existe dans le
/// binaire livré.
enum LibrarySampleSeeder {

    #if DEBUG
    static var isRequested: Bool {
        CommandLine.arguments.contains("-seedLibrarySample")
    }

    /// Quatre parties minimales — le contenu importe peu, ce sont les
    /// RÉSULTATS qu'on vient regarder.
    private static let samples: [(white: String, black: String, result: String)] = [
        ("Jorel, Martin", "Gauthey, Nils", "1-0"),
        ("Gauthey, Nils", "George", "0-1"),
        ("Ranieri, Pierpaolo", "Gauthey, Nils", "1/2-1/2"),
        ("Ungureanu, Emil", "Gauthey, Nils", "*"),
    ]

    /// Une bibliothèque bien remplie pour juger les DOSSIERS (`-seedOnlineLibrary`, Debug) : deux comptes Chess.com, un compte Lichess.
    @MainActor
    private static func seedOnlineLibrary(in context: ModelContext) {
        guard CommandLine.arguments.contains("-seedOnlineLibrary") else { return }
        let existing = (try? context.fetch(FetchDescriptor<GameRecord>())) ?? []
        guard !existing.contains(where: { $0.whiteName == "madfly7" || $0.blackName == "madfly7" }) else { return }
        let openings = ["e4 e5 Nf3 Nc6", "d4 d5 c4 e6", "e4 c5 Nf3 d6", "c4 e5 Nc3 Nf6", "e4 e6 d4 d5", "Nf3 d5 g3 Nf6"]
        func game(site: String, account: String, opponent: String, month: Int, index: Int) -> String {
            let white = index % 2 == 0
            let result = ["1-0", "0-1", "1/2-1/2", "1-0", "0-1"][index % 5]
            let moves = openings[index % openings.count].split(separator: " ").enumerated().map { i, m in i % 2 == 0 ? "\(i / 2 + 1). \(m)" : String(m) }.joined(separator: " ")
            return """
            [Event "Live"]
            [Site "\(site)"]
            [Date "2026.\(String(format: "%02d", month)).\(String(format: "%02d", 1 + index % 27))"]
            [UTCDate "2026.\(String(format: "%02d", month)).\(String(format: "%02d", 1 + index % 27))"]
            [White "\(white ? account : opponent)"]
            [Black "\(white ? opponent : account)"]
            [Result "\(result)"]
            [TimeControl "\(["180", "600", "300+3", "60"][index % 4])"]

            \(moves) \(result)
            """
        }
        let rivals = ["Bjorn_Karlsson", "2803ben", "ChainsawAdv", "Rubberdux44", "NadiaK", "LenaPlays", "Marc-B", "BlitzKing"]
        var chess: [String] = [], friend: [String] = [], lichess: [String] = []
        for i in 0..<36 { chess.append(game(site: "Chess.com", account: "madfly7", opponent: rivals[i % rivals.count], month: 6 + i % 6, index: i + 3 * (i % 7))) }
        for i in 0..<9 { friend.append(game(site: "Chess.com", account: "Mohammed77", opponent: rivals[(i + 2) % rivals.count], month: 9 + i % 3, index: i + 40)) }
        for i in 0..<14 { lichess.append(game(site: "https://lichess.org/s\(i)", account: "thierry_m", opponent: rivals[(i + 4) % rivals.count], month: 7 + i % 5, index: i + 80)) }
        _ = GameLibraryService.importPGNCollection(text: chess.joined(separator: "\n\n"), in: context, account: "madfly7")
        _ = GameLibraryService.importPGNCollection(text: friend.joined(separator: "\n\n"), in: context, account: "Mohammed77")
        _ = GameLibraryService.importPGNCollection(text: lichess.joined(separator: "\n\n"), in: context, account: "thierry_m")
    }

    @MainActor
    static func seedIfRequested(in context: ModelContext) {
        seedOnlineLibrary(in: context)
        guard isRequested else { return }
        // Idempotent : relancer l'app ne doit pas empiler des doublons.
        let existing = (try? context.fetch(FetchDescriptor<GameRecord>())) ?? []
        guard !existing.contains(where: { $0.whiteName == samples[0].white }) else { return }

        for (index, sample) in samples.enumerated() {
            let pgn = """
            [Event "Échantillon"]
            [White "\(sample.white)"]
            [Black "\(sample.black)"]
            [Result "\(sample.result)"]

            1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 \(sample.result)
            """
            let record = GameRecord()
            record.modeRaw = GameRecordMode.imported.rawValue
            record.pgn = pgn
            record.whiteName = sample.white
            record.blackName = sample.black
            record.resultRaw = sample.result == "*" ? nil : sample.result
            record.playedAt = Date().addingTimeInterval(TimeInterval(-index * 86_400))
            record.moveCount = 6
            context.insert(record)
        }
        PersistenceLog.save(context)
    }
    #else
    @MainActor
    static func seedIfRequested(in context: ModelContext) {}
    #endif
}
