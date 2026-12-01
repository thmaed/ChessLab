import Foundation

/// Le précalcul Stockfish du recueil de « Coup de maître » (29/11/2026) : `master_engine.tsv`, produit sur le Mac par
/// `tools/master-games/precompute_engine.py` (profondeur 20, une recherche par position). Pour chaque position où un
/// coup est à deviner et chaque coup de maître qui y a été joué : les SIX meilleurs coups et leurs évaluations
/// (trois au départ, idée de Ron ; six depuis le 01/12/2026) et celle du coup du maître, tirées de la MÊME recherche.
///
/// Ce qu'il change (études moteur du 29/11) : la qualité du coup du maître et la flèche du meilleur coup sont les
/// mêmes sur tous les appareils, et le téléphone ne calcule plus que le coup du joueur — rien s'il joue celui du
/// maître ou le meilleur coup. Une partie importée, absente de la table, garde le calcul sur le téléphone.
/// Pendant Android : `MasterEngineTable.kt`, même fichier, même clé.
enum MasterEngineTable {
    struct Score: Equatable {
        var cp: Int
        var mate: Int?
    }

    struct Candidate: Equatable {
        var lan: String
        var score: Score
    }

    struct Entry: Equatable {
        var masterLAN: String
        /// Les meilleurs coups de Stockfish, du meilleur au sixième (moins s'il y a moins de coups légaux ; trois dans
        /// la table du 29/11). Tous servent à juger le coup joué sans calcul ; l'écran n'en montre que trois.
        var top: [Candidate]
        /// `nil` : le maître a joué le meilleur coup.
        var master: Score?

        var bestLAN: String { top[0].lan }
        var best: Score { top[0].score }
        var second: Score? { top.count > 1 ? top[1].score : nil }
        /// La valeur du coup du maître, dans la même recherche que celle des meilleurs.
        var masterScore: Score { master ?? best }
    }

    /// La clé d'une position : FNV-1a 64 bits des trois premiers champs du FEN (pièces, trait, roques), en
    /// hexadécimal. Sans la prise en passant, que python-chess et ChessKit n'écrivent pas de la même façon, et avec les
    /// seuls roques possibles (``possibleCastling(_:placement:)``).
    static func key(fen: String) -> String {
        var fields = fen.split(separator: " ", omittingEmptySubsequences: true).prefix(3).map(String.init)
        if fields.count == 3 { fields[2] = possibleCastling(fields[2], placement: fields[0]) }
        let text = fields.joined(separator: " ")
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100_0000_01b3
        }
        let hex = String(hash, radix: 16)
        return String(repeating: "0", count: 16 - hex.count) + hex
    }

    /// Les droits de roque RÉELLEMENT possibles : roi et tour encore sur leurs cases de départ, comme python-chess les
    /// écrit. ChessKit garde le droit d'une tour prise chez elle (« B3k2r/… w kq », la tour a8 prise par le fou) ;
    /// sans ce nettoyage, ces positions manquaient la table (10 sur les 8 830 premières lignes, 29/11/2026).
    static func possibleCastling(_ rights: String, placement: String) -> String {
        let ranks = placement.split(separator: "/").map { rank in
            rank.flatMap { square -> [Character] in square.wholeNumberValue.map { Array(repeating: ".", count: $0) } ?? [square] }
        }
        guard ranks.count == 8, ranks[0].count == 8, ranks[7].count == 8 else { return rights }
        let white = ranks[7], black = ranks[0]
        let kept = rights.filter { right in
            switch right {
            case "K": white[4] == "K" && white[7] == "R"
            case "Q": white[4] == "K" && white[0] == "R"
            case "k": black[4] == "k" && black[7] == "r"
            case "q": black[4] == "k" && black[0] == "r"
            default: false
            }
        }
        return kept.isEmpty ? "-" : String(kept)
    }

    /// La table, lue une fois (hors du fil principal : voir ``prewarm()``). Vide si le fichier manque.
    static let entries: [String: [Entry]] = {
        guard let url = Bundle.main.url(forResource: "master_engine", withExtension: "tsv"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [:] }
        return parse(text)
    }()

    static func parse(_ text: String) -> [String: [Entry]] {
        var result: [String: [Entry]] = [:]
        func score(_ cp: Substring, _ mate: Substring) -> Score? {
            guard let value = Int(cp) else { return nil }
            return Score(cp: value, mate: Int(mate))
        }
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false)
            // 2 + 3 × n + 2 colonnes : n = 3 (table du 29/11) ou 6 (depuis le 01/12/2026).
            guard f.count >= 7, (f.count - 4) % 3 == 0 else { continue }
            let ranks = (f.count - 4) / 3
            let top: [Candidate] = (0..<ranks).compactMap { rank in
                let at = 2 + rank * 3
                guard !f[at].isEmpty, let value = score(f[at + 1], f[at + 2]) else { return nil }
                return Candidate(lan: String(f[at]), score: value)
            }
            guard !top.isEmpty else { continue }
            let master = score(f[f.count - 2], f[f.count - 1])
            result[String(f[0]), default: []].append(Entry(masterLAN: String(f[1]), top: top, master: master))
        }
        return result
    }

    /// L'entrée d'une position et du coup qu'y a joué le maître, si le recueil la contient.
    static func entry(fen: String, masterLAN: String) -> Entry? {
        entries[key(fen: fen)]?.first { $0.masterLAN == masterLAN }
    }

    /// Lit la table en tâche de fond, dès l'accueil — comme le recueil (``MasterGameLibrary/prewarm()``).
    static func prewarm() {
        Task.detached(priority: .utility) { _ = entries }
    }
}
