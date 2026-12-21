import Foundation
import SwiftData

/// La copie iCloud d'UN puzzle tiré de vos parties (18/12/2026, demande de Mohammed). Elle vit dans le store « Games »,
/// synchronisé, parce que le store « Puzzles » — où est le puzzle lui-même — ne l'est jamais (voir ``Puzzle``).
///
/// La clé est la POSITION (``fen``) : un appareil n'a jamais deux puzzles maison pour la même position
/// (``PuzzleSessionDrawer/hasOwnPuzzle(fen:in:)``), et deux appareils qui analysent la même partie retombent ainsi
/// sur le même puzzle au lieu d'en faire deux.
///
/// Pas de relation, pas de contrainte d'unicité, tout est valué par défaut : les règles d'un modèle CloudKit. Deux
/// enregistrements pour la même position peuvent donc exister (créés hors ligne sur deux appareils) : le plus
/// récemment modifié fait foi.
///
/// - important: Un nouveau type d'enregistrement (`CD_SyncedOwnPuzzle`). Avant une version publiée, le schéma
///   CloudKit doit être DÉPLOYÉ en production (console CloudKit), sinon ces puzzles ne voyageront pas.
@Model
final class SyncedOwnPuzzle {
    var fen: String = ""
    var playedMoveSAN: String?
    /// La solution, en LAN séparés par des espaces.
    var solution: String = ""
    var themeRaw: String?
    var phaseRaw: String?
    var sourceGamePGN: String?
    var createdAt: Date = Date()
    var isStarred: Bool = false
    /// Supprimé par l'utilisateur : une MARQUE, pas un effacement. Un appareil dont la base locale casserait ne peut
    /// ainsi rien effacer chez les autres — seule une suppression voulue voyage.
    var removed: Bool = false
    /// Dernière modification (création, étoile, suppression) : départage les enregistrements d'une même position.
    var updatedAt: Date = Date()

    init() {}
}

/// Fait suivre les puzzles de vos parties d'un appareil à l'autre, avec leur étoile et leur suppression. Leur
/// progression (réussites, échéances) voyage par ``PuzzleProgressSync``, comme celle des puzzles de la bibliothèque :
/// un puzzle maison porte pour cela un ``Puzzle/externalID`` tiré de sa position (``key(fen:)``).
///
/// Pas de pendant Android : l'iCloud est hors périmètre (voir CLAUDE.md) ; le fichier `.clab` y transporte ces
/// puzzles et leur étoile.
@MainActor
enum OwnPuzzleSync {
    /// L'identifiant de progression d'un puzzle maison — distinct de tout identifiant Lichess (des chiffres et des
    /// lettres, jamais « own: »).
    static func key(fen: String) -> String { "own:" + fen }

    // MARK: Envoyer

    /// Le puzzle vient d'être créé, marqué ou démarqué : sa copie suit. À appeler AVANT l'enregistrement du contexte.
    static func record(_ puzzle: Puzzle, in context: ModelContext, now: Date = Date()) {
        guard let fen = puzzle.fen, !fen.isEmpty else { return }
        if puzzle.externalID == nil { puzzle.externalID = key(fen: fen) }
        let copies = records(fen: fen, in: context)
        let targets = copies.isEmpty ? [insertRecord(in: context)] : copies
        for copy in targets {
            copy.fen = fen
            copy.playedMoveSAN = puzzle.playedMoveSAN
            copy.solution = (puzzle.solutionLANs ?? []).joined(separator: " ")
            copy.themeRaw = puzzle.themeRaw
            copy.phaseRaw = puzzle.phaseRaw
            copy.sourceGamePGN = puzzle.sourceGamePGN
            copy.createdAt = puzzle.createdAt ?? now
            copy.isStarred = puzzle.isStarred ?? false
            copy.removed = false
            copy.updatedAt = now
        }
    }

    /// Le puzzle va être supprimé : ses copies portent la marque, les autres appareils le suppriment à leur tour. Sa
    /// progression synchronisée part avec lui (« le puzzle et sa progression disparaissent », promet la confirmation) :
    /// sans cela, une nouvelle analyse de la partie le ferait renaître avec ses anciennes échéances.
    static func remove(fen: String, in context: ModelContext, now: Date = Date()) {
        let progressKey = key(fen: fen)
        for progress in (try? context.fetch(FetchDescriptor<PuzzleProgress>(predicate: #Predicate { $0.externalID == progressKey }))) ?? [] {
            context.delete(progress)
        }
        let copies = records(fen: fen, in: context)
        let targets = copies.isEmpty ? [insertRecord(in: context)] : copies
        for copy in targets {
            copy.fen = fen
            copy.removed = true
            copy.updatedAt = now
        }
    }

    // MARK: Fusionner

    /// Fusionne ce qu'iCloud a apporté dans les puzzles locaux, et envoie ce qui n'a pas encore de copie (les puzzles
    /// d'avant cette fonction). Rend vrai si quelque chose a changé en local. Sans effet quand tout est à jour.
    ///
    /// `appliesRemovals` : une suppression faite ailleurs n'est appliquée que depuis un écran qui ne tient AUCUN puzzle
    /// (l'accueil, « Mes erreurs », « Tous mes puzzles »). À la réception iCloud (``CloudImportResponder``), une séance
    /// peut être ouverte : effacer sous elle le puzzle qu'elle montre la ferait tomber. La suppression attend alors le
    /// prochain passage par ces écrans.
    @discardableResult
    static func sync(in context: ModelContext, appliesRemovals: Bool = true) -> Bool {
        let own = PuzzleSource.ownGames.rawValue
        let locals = (try? context.fetch(FetchDescriptor<Puzzle>(predicate: #Predicate { ($0.sourceRaw ?? own) == own }))) ?? []
        var localByFEN: [String: Puzzle] = [:]
        for puzzle in locals { if let fen = puzzle.fen, !fen.isEmpty { localByFEN[fen] = puzzle } }
        let copies = (try? context.fetch(FetchDescriptor<SyncedOwnPuzzle>())) ?? []
        // Le plus récemment modifié fait foi pour chaque position.
        var winners: [String: SyncedOwnPuzzle] = [:]
        for copy in copies where !copy.fen.isEmpty {
            if let current = winners[copy.fen], current.updatedAt >= copy.updatedAt { continue }
            winners[copy.fen] = copy
        }

        var changedLocally = false
        var changedCopies = false
        var inserted = false
        for (fen, copy) in winners {
            let local = localByFEN[fen]
            if copy.removed {
                if let local, appliesRemovals { context.delete(local); changedLocally = true }
                localByFEN[fen] = nil
                continue
            }
            if let local {
                if (local.isStarred ?? false) != copy.isStarred { local.isStarred = copy.isStarred; changedLocally = true }
                if local.externalID == nil { local.externalID = key(fen: fen); changedLocally = true }
            } else {
                context.insert(makePuzzle(from: copy))
                changedLocally = true
                inserted = true
            }
        }
        // Ce qui n'a aucune copie : un puzzle d'avant cette fonction, ou créé avant que la copie n'arrive.
        for (fen, puzzle) in localByFEN where winners[fen] == nil {
            let hadKey = puzzle.externalID != nil
            record(puzzle, in: context, now: puzzle.createdAt ?? Date())
            // Déjà travaillé avant d'avoir sa clé : sa progression part tout de suite, sans attendre la prochaine résolution.
            if !hadKey, (puzzle.successCount ?? 0) + (puzzle.failureCount ?? 0) > 0 {
                PuzzleProgressSync.mirror(puzzle, in: context, save: false)
            }
            changedCopies = true
        }
        if changedLocally || changedCopies { PersistenceLog.save(context) }
        // Un puzzle arrivé d'ailleurs reçoit tout de suite sa progression (réussites, échéance) déjà synchronisée.
        if inserted { PuzzleProgressSync.reconcile(in: context) }
        return changedLocally
    }

    // MARK: Outils

    static func makePuzzle(from copy: SyncedOwnPuzzle) -> Puzzle {
        let puzzle = Puzzle()
        puzzle.fen = copy.fen
        puzzle.playedMoveSAN = copy.playedMoveSAN
        puzzle.solutionLANs = copy.solution.split(separator: " ").map(String.init)
        puzzle.themeRaw = copy.themeRaw
        puzzle.phaseRaw = copy.phaseRaw ?? GamePhaseClassifier.classify(fen: copy.fen).rawValue
        puzzle.sourceGamePGN = copy.sourceGamePGN
        puzzle.sourceRaw = PuzzleSource.ownGames.rawValue
        puzzle.createdAt = copy.createdAt
        puzzle.isStarred = copy.isStarred
        puzzle.externalID = key(fen: copy.fen)
        return puzzle
    }

    private static func records(fen: String, in context: ModelContext) -> [SyncedOwnPuzzle] {
        (try? context.fetch(FetchDescriptor<SyncedOwnPuzzle>(predicate: #Predicate { $0.fen == fen }))) ?? []
    }

    private static func insertRecord(in context: ModelContext) -> SyncedOwnPuzzle {
        let copy = SyncedOwnPuzzle()
        context.insert(copy)
        return copy
    }
}
