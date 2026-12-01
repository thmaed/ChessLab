import Foundation
import SwiftData

/// Les scores de « Devinez le coup » (28/11/2026) : chaque partie terminée laisse UN enregistrement, et l'explorateur
/// comme le bilan en tirent le meilleur score et le nombre d'essais. Pendant Android : `GuessScores.kt`.
///
/// Un enregistrement par ESSAI, jamais modifié ensuite (comme ``WoodpeckerAttemptRecord``) : deux appareils qui
/// jouent la même partie ajoutent chacun le leur, iCloud n'a aucun conflit à trancher et aucun essai ne se perd.
@Model
final class GuessAttemptRecord {
    var id: UUID = UUID()
    /// La partie : ``GuessScores/key(pgn:)``.
    var gameKey: String = ""
    var points: Int = 0
    var maxPoints: Int = 0
    var playedAt: Date = Date()
    /// Les coups jugés justes (maître, meilleur ou aussi bon) et, parmi eux, ceux du maître trouvés tels quels —
    /// pour les statistiques générales (29/11/2026). Le nombre de coups devinés, lui, vaut `maxPoints / 3`.
    var rightCount: Int = 0
    var masterCount: Int = 0
    /// Le détail coup par coup (01/12/2026, ``GuessDetail``) : le verdict et la qualité du coup du maître, deux
    /// lettres par coup deviné. Vide pour les essais plus anciens : les statistiques détaillées ne comptent qu'eux.
    var detail: String = ""

    init() {}

    init(gameKey: String, points: Int, maxPoints: Int, rightCount: Int = 0, masterCount: Int = 0,
         detail: String = "", playedAt: Date = Date()) {
        self.gameKey = gameKey
        self.points = points
        self.maxPoints = maxPoints
        self.rightCount = rightCount
        self.masterCount = masterCount
        self.detail = detail
        self.playedAt = playedAt
    }

    /// Le nombre de coups devinés dans cet essai.
    var moveCount: Int { maxPoints / GuessTheMove.maxPointsPerMove }
}

/// Les statistiques générales de « Devinez le coup » (29/11/2026), tirées de tous les essais : affichées en tête de
/// l'explorateur et dans Progression. PUR (essais → bilan), testable ; même calcul qu'Android (`GuessStats`).
struct GuessStats: Equatable {
    /// Parties jouées jusqu'au bilan.
    var games: Int
    /// Coups devinés, toutes parties confondues.
    var moves: Int
    var right: Int
    var master: Int
    var points: Int
    var maxPoints: Int
    /// La meilleure part des points sur une partie d'au moins ``minimumMovesForRecord`` coups devinés — un 3/3 sur
    /// un seul coup n'est pas un record.
    var record: Int?
    /// La moyenne des ``trendWindow`` dernières parties, et celle des dix d'avant (dès trois) : la tendance.
    var recentAverage: Int?
    var recentCount: Int
    var previousAverage: Int?

    static let minimumMovesForRecord = 10
    static let trendWindow = 10

    /// La part des points sur l'ensemble des coups (pondérée par le nombre de coups, pas par partie).
    var percent: Int { Self.percent(points, maxPoints) }
    var rightPercent: Int { moves == 0 ? 0 : Int((Double(right) / Double(moves) * 100).rounded()) }
    var masterPercent: Int { moves == 0 ? 0 : Int((Double(master) / Double(moves) * 100).rounded()) }
    var delta: Int? { previousAverage.flatMap { previous in recentAverage.map { $0 - previous } } }

    static func percent(_ points: Int, _ maxPoints: Int) -> Int {
        maxPoints == 0 ? 0 : Int((Double(points) / Double(maxPoints) * 100).rounded())
    }

    /// `nil` tant qu'aucune partie n'a été jouée.
    static func compute(_ records: [GuessAttemptRecord]) -> GuessStats? {
        let played = records.filter { $0.maxPoints > 0 }.sorted { $0.playedAt < $1.playedAt }
        guard !played.isEmpty else { return nil }
        let percents = played.map { percent($0.points, $0.maxPoints) }
        let recent = Array(percents.suffix(trendWindow))
        let earlier = Array(percents.dropLast(recent.count).suffix(trendWindow))
        func average(_ values: [Int]) -> Int { Int((Double(values.reduce(0, +)) / Double(values.count)).rounded()) }
        return GuessStats(
            games: played.count,
            moves: played.reduce(0) { $0 + $1.moveCount },
            right: played.reduce(0) { $0 + $1.rightCount },
            master: played.reduce(0) { $0 + $1.masterCount },
            points: played.reduce(0) { $0 + $1.points },
            maxPoints: played.reduce(0) { $0 + $1.maxPoints },
            record: played.filter { $0.moveCount >= minimumMovesForRecord }.map { percent($0.points, $0.maxPoints) }.max(),
            recentAverage: average(recent),
            recentCount: recent.count,
            previousAverage: earlier.count >= 3 ? average(earlier) : nil
        )
    }
}

enum GuessScores {
    /// Le meilleur score d'une partie, et le nombre d'essais.
    struct Best: Equatable {
        var attempts: Int
        var bestPoints: Int
        var bestMaxPoints: Int
        var percent: Int {
            bestMaxPoints == 0 ? 0 : Int((Double(bestPoints) / Double(bestMaxPoints) * 100).rounded())
        }
    }

    /// L'identité d'une partie, tirée de ses COUPS seulement : ni les en-têtes, ni les commentaires, ni les
    /// variantes, ni les signes d'échec ou d'appréciation ne comptent — la même partie importée deux fois, ou
    /// annotée autrement, garde ses scores. FNV-1a 64 bits sur les coups séparés par une espace, en hexadécimal :
    /// le même calcul qu'Android (`GuessScores.key`), vérifié par le même vecteur de test des deux côtés.
    static func key(pgn: String) -> String {
        let body = pgn.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("[") }
            .joined(separator: "\n")
        var text = body.replacingOccurrences(of: #"\{[^}]*\}"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #";[^\n]*"#, with: " ", options: .regularExpression)
        // Les variantes, imbriquées : on ne garde que la profondeur zéro.
        var depth = 0
        var kept = ""
        for character in text {
            if character == "(" { depth += 1; continue }
            if character == ")" { depth = max(0, depth - 1); continue }
            if depth == 0 { kept.append(character) }
        }
        text = kept.replacingOccurrences(of: #"\$\d+"#, with: " ", options: .regularExpression)
        var tokens: [String] = []
        for raw in text.split(whereSeparator: \.isWhitespace) {
            var token = String(raw).replacingOccurrences(of: #"^\d+\.+"#, with: "", options: .regularExpression)
            if token.isEmpty || ["1-0", "0-1", "1/2-1/2", "*"].contains(token) { continue }
            token = token.replacingOccurrences(of: #"[+#!?]+$"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: "0-0-0", with: "O-O-O")
                .replacingOccurrences(of: "0-0", with: "O-O")
            if !token.isEmpty { tokens.append(token) }
        }
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in tokens.joined(separator: " ").utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100_0000_01b3
        }
        let hex = String(hash, radix: 16)
        return String(repeating: "0", count: 16 - hex.count) + hex
    }

    /// Le meilleur de chaque partie, par clé. Le meilleur = la plus forte PART des points (à part égale, le plus
    /// de points : 18/18 vaut mieux que 3/3).
    static func best(of records: [GuessAttemptRecord]) -> [String: Best] {
        var result: [String: Best] = [:]
        for record in records where record.maxPoints > 0 {
            var entry = result[record.gameKey] ?? Best(attempts: 0, bestPoints: 0, bestMaxPoints: 0)
            entry.attempts += 1
            let candidate = Best(attempts: 0, bestPoints: record.points, bestMaxPoints: record.maxPoints)
            if entry.bestMaxPoints == 0 || isBetter(candidate, than: entry) {
                entry.bestPoints = record.points
                entry.bestMaxPoints = record.maxPoints
            }
            result[record.gameKey] = entry
        }
        return result
    }

    static func isBetter(_ a: Best, than b: Best) -> Bool {
        let left = Double(a.bestPoints) * Double(b.bestMaxPoints)
        let right = Double(b.bestPoints) * Double(a.bestMaxPoints)
        return left != right ? left > right : a.bestPoints > b.bestPoints
    }
}
