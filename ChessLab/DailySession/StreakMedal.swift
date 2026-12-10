import SwiftUI

/// Les médailles de la série de jours d'entraînement (C8) : un palier franchi
/// se voit, au lieu de rester un chiffre dans un coin. Les paliers sont fixes
/// et identiques sur Android (`StreakMedal.kt`).
enum StreakMedal: Int, CaseIterable, Equatable {
    case bronze = 3
    case silver = 7
    case gold = 30
    case platinum = 100
    case diamond = 365

    /// Nombre de jours de suite qui donne la médaille.
    var days: Int { rawValue }

    /// La plus haute médaille méritée par une série, `nil` sous trois jours.
    static func earned(forStreak days: Int) -> StreakMedal? {
        allCases.last { days >= $0.days }
    }

    /// La prochaine à gagner, `nil` une fois le diamant acquis.
    static func next(afterStreak days: Int) -> StreakMedal? {
        allCases.first { days < $0.days }
    }

    /// Vrai quand ce jour de série vient d'ATTEINDRE un palier.
    static func isMilestone(_ days: Int) -> Bool {
        allCases.contains { $0.days == days }
    }

    var name: String {
        switch self {
        case .bronze: LocalizationController.string("Médaille de bronze")
        case .silver: LocalizationController.string("Médaille d'argent")
        case .gold: LocalizationController.string("Médaille d'or")
        case .platinum: LocalizationController.string("Médaille de platine")
        case .diamond: LocalizationController.string("Médaille de diamant")
        }
    }

    /// La teinte du texte et de la face de la médaille. Chaque palier diffère aussi en CLARTÉ, pas seulement en teinte
    /// (avant la 2.8, le bronze et l'or étaient deux orangés voisins). Mêmes valeurs sur Android (`StreakMedal.kt`).
    var color: Color { face }

    /// La face du disque.
    var face: Color {
        switch self {
        case .bronze: Color(red: 0.753, green: 0.478, blue: 0.259)
        case .silver: Color(red: 0.804, green: 0.831, blue: 0.871)
        case .gold: Color(red: 0.949, green: 0.749, blue: 0.302)
        case .platinum: Color(red: 0.867, green: 0.945, blue: 0.937)
        case .diamond: Color(red: 0.710, green: 0.631, blue: 0.980)
        }
    }

    /// Le bord du disque et le ruban : le même métal, plus sombre.
    var rim: Color {
        switch self {
        case .bronze: Color(red: 0.541, green: 0.322, blue: 0.157)
        case .silver: Color(red: 0.529, green: 0.573, blue: 0.639)
        case .gold: Color(red: 0.722, green: 0.525, blue: 0.165)
        case .platinum: Color(red: 0.184, green: 0.612, blue: 0.612)
        case .diamond: Color(red: 0.420, green: 0.310, blue: 0.816)
        }
    }

    /// Le nombre gravé sur la face.
    var ink: Color {
        switch self {
        case .bronze: Color(red: 0.118, green: 0.063, blue: 0.024)
        case .silver: Color(red: 0.086, green: 0.106, blue: 0.133)
        case .gold: Color(red: 0.165, green: 0.110, blue: 0.008)
        case .platinum: Color(red: 0.031, green: 0.188, blue: 0.184)
        case .diamond: Color(red: 0.102, green: 0.059, blue: 0.271)
        }
    }

    /// « Médaille d'argent · prochaine : or dans 23 jours ».
    /// `hasPastMedal` : une médaille a déjà été gagnée par une série passée — « première » serait faux.
    static func caption(forStreak days: Int, hasPastMedal: Bool = false) -> String? {
        guard let medal = earned(forStreak: days) else {
            guard let first = next(afterStreak: days) else { return nil }
            return hasPastMedal
                ? LocalizationController.string("Prochaine médaille à %lld jours", first.days)
                : LocalizationController.string("Première médaille à %lld jours", first.days)
        }
        guard let next = next(afterStreak: days) else { return medal.name }
        return medal.name + " · " + LocalizationController.string("prochaine à %lld jours", next.days)
    }
}
