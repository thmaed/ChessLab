import ChessKit

/// Lecture d'un coup SAN, avec le correctif d'un défaut de ChessKit.
///
/// 🐛 `Move(san:position:)` perd la désambiguïsation d'une CAPTURE : dans
/// `Rfxd7+`, l'expression qui cherche la colonne (ou la rangée) de départ exige
/// qu'elle touche la case d'arrivée ; le `x` s'intercale, elle rend une chaîne
/// vide, et c'est la première tour trouvée qui joue, pas la tour f. La partie
/// continue alors avec une autre position, et le coup suivant « n'est plus
/// jouable ». Un coup sans capture (`Rhf1`) n'est pas touché. Encore présent
/// dans ChessKit 0.17.0, la dernière version.
///
/// Trouvé sur le fichier de 1100 puzzles de Ron (08/11/2026) : sept parties
/// écartées, toutes avec une capture désambiguïsée.
///
/// Le correctif : lire la même capture SANS son `x` (`Rfd7+`, que ChessKit lit
/// correctement), puis la refaire capture avec la pièce qui se trouve sur la
/// case d'arrivée.
enum SAN {
    /// Pièce, colonne et/ou rangée de départ, puis `x` : « Rfx », « R1x », « Ra1x ».
    private static let disambiguatedCapture = #"^[KQRBN]([a-h][1-8]?|[1-8])x"#

    /// Ce coup est-il une capture dont le départ est nommé (`Rfxd7+`, `R1xa3`) ?
    static func isDisambiguatedCapture(_ san: String) -> Bool {
        san.range(of: disambiguatedCapture, options: .regularExpression) != nil
    }

    /// Un roque suivi de son échec ou de son mat (« O-O-O+ », « O-O# »).
    private static let castleWithCheck = #"^([Oo0]-[Oo0](-[Oo0])?)[+#]$"#

    static func move(_ san: String, in position: Position) -> Move? {
        // ChessKit refuse un roque qui donne échec : son expression de validation n'autorise « + » ou « # »
        // qu'après un coup de pièce, pas après « O-O-O ». Une partie s'arrêtait là, sans un mot — 9…O-O-O+ de
        // Steinitz–Chigorin, Vienne 1898, relevé par le recueil de « Devinez le coup » (28/11/2026). Le signe
        // ne sert à rien pour trouver le coup : on le retire, le `Board` qui rejoue le coup refait l'échec seul.
        if san.range(of: castleWithCheck, options: .regularExpression) != nil {
            return Move(san: String(san.dropLast()), position: position)
        }
        guard isDisambiguatedCapture(san) else {
            return Move(san: san, position: position)
        }
        guard let quiet = Move(san: san.replacingOccurrences(of: "x", with: ""), position: position),
              let captured = position.piece(at: quiet.end),
              captured.color != quiet.piece.color
        else { return nil }
        // `disambiguation` n'est pas modifiable de l'extérieur : les appelants ne
        // prennent d'ailleurs que le départ, l'arrivée et la promotion, puis
        // rejouent le coup sur un `Board`, qui retrouve la désambiguïsation seul.
        return Move(
            result: .capture(captured), piece: quiet.piece,
            start: quiet.start, end: quiet.end, checkState: quiet.checkState
        )
    }
}
