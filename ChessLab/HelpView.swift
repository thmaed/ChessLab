import SwiftUI
import UIKit

/// Aide : décrit brièvement chaque module de l'app.
///
/// Volontairement succinct — une carte par module, l'essentiel de ce qu'on y
/// fait. Tous les libellés sont des `LocalizedStringKey` : ils basculent
/// FR/EN comme le reste de l'app.
struct HelpView: View {
    /// Les écrans qu'une réponse de la FAQ sait ouvrir — c'est l'accueil, qui tient
    /// la pile, qui les ouvre (voir ``HomeView``).
    enum Destination { case analysis, positionEditor, puzzles, settings }
    var onOpen: (Destination) -> Void = { _ in }
    /// La rubrique à ouvrir d'emblée, et vers laquelle défiler (« guess » depuis la petite aide du module).
    var focus: String?
    /// Ouverte DEPUIS un module (petite aide › « Toute l'aide du mode ») : seulement les rubriques — ni visite, ni
    /// FAQ, dont les liens ouvrent des écrans de l'accueil, ni contact.
    var embedded = false

    init(focus: String? = nil, embedded: Bool = false, onOpen: @escaping (Destination) -> Void = { _ in }) {
        self.focus = focus
        self.embedded = embedded
        self.onOpen = onOpen
        _openModule = State(initialValue: focus)
    }

    @State private var openModule: String?

    /// Une question PRATIQUE, telle qu'on se la pose, et sa réponse. Née des
    /// retours d'utilisateurs (28/10/2026) : les fonctions existaient, l'Aide les
    /// décrivait par module, et personne ne les trouvait par la tâche.
    private struct Question: Identifiable {
        let id: String
        /// Clés FRANÇAISES, et non des `LocalizedStringKey` : la recherche doit LIRE le texte traduit, ce qu'une
        /// `LocalizedStringKey` ne permet pas (31/12/2026). Elles s'affichent par ``LocalizationController``.
        let question: String
        let answer: String
        var action: (label: LocalizedStringKey, destination: Destination)?
    }

    private let questions: [Question] = [
        .init(
            id: "takeback",
            question: "Comment revenir sur un coup ?",
            answer: "Dans une partie sans pendule, touchez ‹ sous le plateau pour remonter jusqu'au coup voulu, puis « Reprendre ici » : la partie repart de là (« Annuler la reprise » rattrape une erreur pendant quelques secondes). Avec une pendule, la reprise n'existe pas : « Analyser ici » ouvre la position dans l'Analyse."
        ),
        .init(
            id: "variation",
            question: "Comment essayer une autre variante ?",
            answer: "Dans Analyser, jouez librement sur le plateau : chaque coup devient une variante, à côté de la partie, que vous quittez et retrouvez à volonté. En fin de partie, le bouton « Analyser » y ouvre toute la partie ; pendant une partie, « Modes » › Analyser y ouvre la position affichée.",
            action: ("Ouvrir Analyser", .analysis)
        ),
        .init(
            id: "position",
            question: "Comment étudier une position précise ?",
            answer: "L'Éditeur de position (dans Analyser) compose n'importe quelle position, ou la reprend d'une FEN. Ensuite, analysez-la, ou touchez « Jouer cette position » pour la jouer contre l'ordinateur et revenir en arrière autant qu'il faut.",
            action: ("Ouvrir l'éditeur", .positionEditor)
        ),
        .init(
            id: "missed",
            question: "Où retrouver mes puzzles ratés ?",
            answer: "Dans Puzzles, rubrique Historique : « Ratés » pour les puzzles manqués dès le premier coup, « À revoir » pour ceux trouvés à moitié. Les ratés reviennent aussi dans la Séance du jour.",
            action: ("Ouvrir les puzzles", .puzzles)
        ),
        .init(
            id: "version",
            question: "Quelle version de l'app ai-je ?",
            answer: "Le numéro de version est en bas des Réglages — utile pour signaler un problème.",
            action: ("Ouvrir les Réglages", .settings)
        ),
    ]
    @State private var openQuestion: String?

    /// Les groupes de l'Aide (29/11/2026) : vingt rubriques dépliées d'un bloc faisaient ~3 000 mots à faire défiler.
    private enum Group: CaseIterable {
        case play, train, analyze, data

        var title: LocalizedStringKey {
            switch self {
            case .play: "Jouer"
            case .train: "S'entraîner"
            case .analyze: "Analyser"
            case .data: "Vos données"
            }
        }
    }

    /// Ce qu'une rubrique montre SOUS son texte : une vue partagée avec le module, plutôt qu'un texte recopié.
    enum Extra { case guessScoring }

    /// Une rubrique : REPLIÉE (icône, titre, une phrase), dépliée d'un toucher.
    private struct Module: Identifiable {
        /// Stable : ``focus`` et les identifiants d'accessibilité (« help-guess »).
        let id: String
        /// `nil` : en tête, hors groupe (les nouveautés).
        let group: Group?
        let icon: String
        let tint: Color
        /// Clés FRANÇAISES du titre et du résumé (voir ``Question``) : affichées traduites, et lues par la recherche.
        let title: String
        /// Ce que le titre intercale à la place de son `%@` (le numéro de version des nouveautés).
        var titleArgument: String? = nil
        let summary: String
        /// La clé FRANÇAISE du texte, traduite à l'affichage puis découpée en intertitres (``HelpText``).
        let body: String
        var extra: Extra? = nil
    }

    /// La version affichée vient du BUNDLE : le titre des nouveautés
    /// mentionnait « 1.6 » alors que l'app était en 1.7.1 — un numéro écrit
    /// en dur périme à chaque livraison, celui-ci ne peut plus.
    private static let appVersion = Bundle.main.object(
        forInfoDictionaryKey: "CFBundleShortVersionString"
    ) as? String ?? ""

    private let modules: [Module] = [
        // Le titre prend le numéro de version TOUT SEUL : le corps doit donc être celui de la version courante. À
        // chaque version, réécrire ici ses nouveautés ; les précédentes ne restent pas dans l'Aide (29/11/2026 : les
        // blocs 2.2 et 2.3 retirés — « Revoir les nouveautés » montre la version en cours). 07/12/2026 : la 2.7 mêle les
        // nouveautés de la 2.6, sorties à quelques jours d'écart. 22/12/2026 : retour à la règle du 29/11 — la 2.9
        // seule (demande de Thierry) ; le parcours des nouveautés rejoué depuis l'Aide garde, lui, les étapes 2.6 → 2.9.
        .init(
            id: "news", group: nil, icon: "sparkles", tint: Theme.accent,
            title: "Nouveautés de la version %@", titleArgument: Self.appVersion,
            summary: "Ce qui change dans cette version.",
            body: "VERSION 2.9\n• Tous mes puzzles : dans « Mes erreurs », la liste de tous les puzzles tirés de vos parties, triée par date, par thème ou par nombre d'échecs. Touchez un puzzle pour le rejouer, marquez d'une étoile ceux que vous voulez travailler, supprimez ceux dont vous n'avez plus besoin.\n• Puzzles marqués : « Répéter les marqués » rejoue seulement vos puzzles étoilés, et la méthode Woodpecker peut s'y limiter (« Marqués seulement »).\n• iCloud : avec la synchronisation active, vos puzzles, leurs étoiles et leurs suppressions suivent sur vos autres appareils.\n• Woodpecker : un programme créé sur un petit ensemble ne tire plus deux fois le même puzzle."
        ),
        .init(
            id: "engine", group: .play, icon: "cpu", tint: Theme.accent,
            title: "Contre l'ordinateur",
            summary: "Neuf personnages qui jouent comme des humains, ou Stockfish à votre niveau.",
            body: "Choisissez d'abord votre adversaire : un personnage, ou Stockfish. Neuf personnages sont joués par Maia-3, un réseau entraîné sur des millions de parties humaines qui ne cherche pas le meilleur coup mais celui qu'un humain de ce niveau jouerait — gaffes comprises. Chacun a son style, son répertoire d'ouvertures et son tempérament, et son niveau se règle sur l'échelle humaine (proche de Lichess, pas comparable à l'Elo de Stockfish). Stockfish n'intervient derrière eux que pour les mats courts, les finales à peu de pièces et les répétitions. Sinon, Stockfish lui-même, bridé au niveau de votre choix, du débutant au maximum. Réglez ensuite votre couleur, la limite de temps (éteinte par défaut : allumez-la pour choisir une cadence — l'app retient votre dernier choix) et les aides : indice (flèches des meilleurs coups), alerte en cas de coup risqué et barre d'évaluation. Après la partie, un bouton mène directement à l'analyse. En cours de partie, « Changer de mode » (en haut à droite) envoie la position affichée vers l'analyse, le Laboratoire ou une partie à deux — la partie vous attend au retour."
        ),
        .init(
            id: "voice", group: .play, icon: "mic.fill", tint: Theme.accent,
            title: "Jouer à la voix",
            summary: "Dictez vos coups, reconnus sur l'appareil, sans réseau.",
            body: "Dans Nouvelle partie, carte « Partie », allumez « Coups à la voix ». Pendant la partie, le micro écoute seul quand c'est à vous de jouer : dites votre coup — « cavalier f3 », « fou prend c6 », « e4 », « petit roque », « e8 dame » pour une promotion.\n\nLe coup compris est joué tout de suite et s'affiche en haut de l'échiquier ; dites « annule » pour le reprendre. Un coup impossible ou une phrase mal comprise vous est dit à voix haute. Si deux pièces peuvent aller sur la même case, ajoutez la colonne de départ : « cavalier b d2 ». La pastille du micro, sous l'échiquier, à côté de votre nom, coupe le micro le temps d'une conversation ; touchez-la de nouveau pour le rallumer. Vous pouvez toujours jouer sur l'échiquier, que le micro soit allumé ou non.\n\nVotre voix est reconnue sur l'appareil, sans réseau, et n'est jamais enregistrée. La reconnaissance est plus précise sur les iPhone récents ; sur un appareil plus ancien, dites des coups courts, « e quatre » plutôt que « pion en e quatre »."
        ),
        .init(
            id: "twoPlayers", group: .play, icon: "person.2.fill", tint: Theme.info,
            title: "Deux joueurs",
            summary: "Une partie à deux sur le même appareil.",
            body: "Deux personnes jouent sur le même appareil. Le mode « table » retourne les pièces pour rester lisible face à face. La partie terminée s'enregistre dans la bibliothèque."
        ),
        .init(
            id: "variants", group: .play, icon: "die.face.5.fill", tint: Theme.accent,
            title: "Variantes",
            summary: "Chess960 et onze autres façons de jouer.",
            body: "D'autres façons de jouer aux échecs, présentées en tuiles — douze en tout. Chess960 (Fischer Random) : position de départ tirée au hasard, choisie par numéro (0-959) ou composée vous-même — contre l'ordinateur ou à deux, avec analyse de fin de partie. Contre l'ordinateur : Roi de la colline (le premier roi au centre gagne), Trois échecs, Horde (les Blancs n'ont que des pions), Course des rois, Atomique (chaque capture explose), Antéchecs (perdez tout pour gagner), Crazyhouse (les pièces capturées rejoignent votre réserve et se reposent sur l'échiquier), Coup Volé (jouez un coup avec une pièce adverse), Duck Chess (un canard bloque une case et bouge à chaque tour), Barricades (d4 et e5 murées) et Barricades aléatoires (les murs changent de case à chaque coup). Chaque tuile explique ses règles sur son écran de réglages ; indice, alerte gaffe, barre d'évaluation et analyse partout, force de l'ordinateur réglable comme ailleurs."
        ),
        .init(
            id: "daily", group: .train, icon: "flame.fill", tint: Theme.warning,
            title: "Séance du jour",
            summary: "Vos révisions du jour en une courte séance, et votre série de jours.",
            body: "Chaque jour, l'app rassemble ce qu'il faut revoir, dans l'ordre : positions d'ouverture dues (répétition espacée), puzzles ratés, puzzles tirés de vos parties, votre cycle Woodpecker s'il est en cours (fait dès que vous y avez travaillé aujourd'hui), et une finale du jour. Elle se veut courte : 5 puzzles au plus par étape et un plafond d'ouvertures que vous réglez en bas de l'écran (2, 5 ou 8). Seules les positions DUES comptent : parcourir une ligne jusqu'à la position à revoir n'épuise pas votre quota. Une étape passe à « fait » quand son objectif du jour est atteint. Votre série compte les jours d'entraînement de suite ; des médailles marquent 3, 7, 30, 100 et 365 jours. L'écran « Médailles » — depuis la ligne de médaille de la séance ou la carte « Régularité » de Progression — garde celles que vous avez gagnées, avec leur date : une série interrompue ne les retire pas. Les révisions que l'app planifie après une partie ne comptent pas dans la série."
        ),
        .init(
            id: "puzzles", group: .train, icon: "puzzlepiece.fill", tint: Theme.violet,
            title: "Puzzles",
            summary: "La tactique de Lichess ou de vos parties, votre cote, Woodpecker et vos collections.",
            body: "Des problèmes tactiques de la bibliothèque Lichess embarquée, ou tirés de vos erreurs en analyse. Filtrez par provenance, niveau, phase et thème, ou rejouez vos ratés. Un coup qui mate est toujours accepté.\n\nUN SEUL ESSAI\nUn puzzle se résout en calculant la variante jusqu'au bout, pas en tentant un coup pour voir. Trois essais restent possibles dans les Réglages.\n\nVOTRE COTE\nSur l'échelle des puzzles Lichess, elle bouge vite au début puis se stabilise ; réussi avec l'indice, un puzzle coûte quelques points. « À mon niveau » propose des puzzles proches de votre cote, et la répétition espacée planifie les révisions.\n\nWOODPECKER\nUn lot fixe de 10, 25 ou 50 puzzles, repris cycle après cycle dans un nouvel ordre, pour en trouver plus et plus vite.\n\nVOS COLLECTIONS\nUn fichier PGN dont chaque partie est un puzzle (en-tête FEN ; le premier coup est joué d'avance, comme sur Lichess) s'importe depuis l'écran Puzzles. Chaque fichier devient une collection, travaillée en série ou en Woodpecker, qui s'exporte en PGN depuis son menu.\n\nVOS ERREURS\nDans Puzzles, « Mes erreurs » rassemble les puzzles tirés de vos parties : ce qui est à revoir, ce qui est acquis, par thème et par phase. « Répéter » les rejoue tous tout de suite, autant de fois que vous voulez, sans toucher aux révisions programmées. « Tous mes puzzles » en donne la liste : touchez un puzzle pour le rejouer, marquez d'une étoile ceux à travailler, supprimez les autres. « Répéter les marqués » et Woodpecker (« Marqués seulement ») ne servent alors que vos puzzles étoilés."
        ),
        .init(
            id: "openings", group: .train, icon: "books.vertical.fill", tint: Theme.info,
            title: "Ouvertures",
            summary: "58 ouvertures commentées, à mémoriser en répétition espacée.",
            body: "Progressez sur 58 ouvertures rédigées à la main et multilingues, toutes relues au moteur. Un index en arbre montre toutes les variantes sans doublon : touchez n'importe quel coup pour ouvrir sa position. Sous le plateau, les coups des maîtres avec leurs pourcentages, les trois meilleurs coups de Stockfish et une barre d'évaluation ; des flèches colorées signalent le coup recommandé, les pièges et les imprécisions. Deux menus filtrent la liste : Camp (Blancs ou Noirs) et Niveau (Classiques — les 19 ouvertures les plus jouées —, Club, Avancé). Chaque carte montre la position clé, le niveau et votre maîtrise. Entraînez-les en répétition espacée — l'app planifie vos révisions toute seule — et retrouvez votre progression sur tous vos appareils via iCloud. Depuis le lecteur, « Changer de mode » envoie la position atteinte vers le Laboratoire, l'ordinateur ou une partie à deux."
        ),
        .init(
            id: "endgames", group: .train, icon: "crown.fill", tint: Theme.rose,
            title: "Finales",
            summary: "78 cours de finales vérifiés par table, en ligne guidée ou libre.",
            body: "78 cours pour convertir vos finales, groupés par famille : pions, tours, fous, cavaliers, déséquilibres, dames, mats élémentaires, études célèbres (Réti, Saavedra, Lasker, Troitsky, Kubbel…) et thèmes transversaux (deux faiblesses, domination, pat comme ressource…). Chaque ligne est vérifiée par table de finales — le verdict mathématique exact : aucun coup enseigné ne lâche le gain, aucune défense proposée ne perd la nulle. Depuis le lecteur, le menu « S'entraîner » propose la ligne guidée OU l'entraînement libre — conclure la position contre la meilleure défense, où tout coup qui préserve le verdict est accepté, pas seulement celui de la leçon, et un coup qui le lâche est repris avec l'explication. Révision espacée et synchronisation iCloud, comme les ouvertures."
        ),
        .init(
            id: "visualization", group: .train, icon: "eye", tint: Theme.teal,
            title: "Visualisation",
            summary: "Voir l'échiquier dans sa tête, en cinq marches.",
            body: "Voir l'échiquier dans sa tête, marche après marche. Cochez les marches à travailler : la série mélange celles qui sont cochées.\n\nLES CINQ MARCHES\n1. Les cases : la couleur d'une case, la trouver sur un plateau sans coordonnées, la nommer.\n2. Les lignes : même diagonale, croisements, trajets du cavalier.\n3. Suivre les pièces : des coups annoncés en notation, sans plateau — sont-ils possibles, qu'attaque la pièce ?\n4. La position sans plateau : échec, pièce en prise, case attaquée.\n5. Calculer : un puzzle s'affiche, choisi un peu sous votre cote ; « J'ai mémorisé » cache les pièces, puis vous jouez le coup — ou la suite après deux coups donnés — sur le plateau vide, en touchant la case de départ puis celle d'arrivée. Tout coup qui mate est juste.\n\nRÉGLAGES\nDurée : 10 ou 20 questions, 1 ou 2 minutes. Chrono par question : Sans, Court, Moyen ou Long ; il grandit avec la marche (une position laisse quatre fois plus de temps qu'une case). « Vu des Noirs » retourne le plateau.\n\nPROGRÈS\nLes exercices sont générés à l'infini. Une question ratée revient dans les séries suivantes jusqu'à deux réussites. Le pourcentage affiché à côté d'une marche porte sur ses 50 dernières questions. La flèche de retour ramène aux réglages ; ce qui a été répondu reste compté."
        ),
        .init(
            id: "guess", group: .train, icon: AppSymbol.masterstroke, tint: Theme.gold,
            title: "Coup de maître",
            summary: "Devinez les coups des grandes parties ; Stockfish juge les vôtres.",
            body: "Rejouez une partie de maître en cachant la suite et devinez chaque coup — le « Solitaire Chess » de Bruce Pandolfini.\n\nCHOISIR UNE PARTIE\nPlus de 1 100 parties de maîtres, de Morphy à Gukesh, dont plus de 90 célèbres. Cherchez un joueur, un tournoi, une ouverture ou une année, filtrez, ou touchez un maître pour voir ses parties. Vos parties importées y sont aussi : dans Analyser › Bibliothèque, leur menu propose « Deviner les coups ».\n\nJOUER\nChoisissez le camp à deviner (ou le vainqueur) et le coup de départ, puis jouez votre coup sur le plateau ; « Moments clés seulement » ne demande que les coups que Stockfish annote (!!, !, ?!, ?, ??). Stockfish le compare à celui du maître ; les flèches montrent le coup du maître (vert), le vôtre (rouge) et celui de Stockfish (bleu). Le barème est ci-dessous ; pendant la partie, le bouton « ? » ou le compteur de points le rappelle.\n\nLE BILAN\nCoups justes, part des points, sortie de la théorie et chaque coup en détail ; « Analyser la partie » l'ouvre dans l'analyse.", extra: .guessScoring
        ),
        .init(
            id: "analysis", group: .analyze, icon: "chart.xyaxis.line", tint: Theme.warning,
            title: "Analyser",
            summary: "Stockfish décortique une partie ou une position.",
            body: "Analysez une partie ou une position avec Stockfish : classification des coups (imprécision, erreur, gaffe), courbe d'évaluation, flèches des meilleurs coups et flèche rouge de la menace adverse, lecture automatique, création de puzzles depuis les erreurs, et recherche des mats manqués par l'un ou l'autre camp. Export PGN rechargeable. À la fin de l'analyse d'une de vos parties contre l'ordinateur, vos erreurs deviennent des puzzles ; l'écran Analyser met la dernière partie en tête, avec un accès direct aux mats manqués. Entrée par PGN, FEN, éditeur ou scanner. Le Coach ajoute, sous l'explication d'une faute, la part des joueurs de votre niveau qui jouent ce coup (d'après Maia : ce que jouent les humains, pas ce qui est bon)."
        ),
        .init(
            id: "lab", group: .analyze, icon: "flask", tint: Theme.violet,
            title: "Laboratoire",
            summary: "Deux Stockfish s'affrontent pour comparer des réglages.",
            body: "Faites s'affronter deux instances de Stockfish sur une série de parties pour comparer des réglages. Statistiques, écart Elo estimé avec intervalle de confiance, courbe de progression et répartition des résultats. On y arrive aussi depuis une partie ou une analyse — « Changer de mode », puis « Laboratoire » : la série démarre alors sur votre position. En fin de série, la dernière partie s'ouvre d'un tap dans l'analyse. En Chess960, une position différente est tirée pour chaque paire de parties (ou un numéro de votre choix), Stockfish seul ; la dernière partie s'ouvre alors dans l'analyse Chess960."
        ),
        .init(
            id: "editor", group: .analyze, icon: "camera.viewfinder", tint: Theme.accent,
            title: "Éditeur et scanner de position",
            summary: "Composer une position, ou la lire sur une image.",
            body: "Composez une position à la main sur le plateau, ou scannez-la depuis une capture d'écran, la photo d'un écran, ou un plateau réel vu du dessus. Un écran de confirmation vous laisse corriger la lecture avant de jouer ou d'analyser la position. Depuis Photos, Partager › ChessLab envoie l'image au scanner : ouvrez ensuite ChessLab, il la lit tout de suite."
        ),
        .init(
            id: "progress", group: .data, icon: "chart.bar.fill", tint: Theme.rose,
            title: "Progrès",
            summary: "Votre bilan, vos thèmes faibles et votre profil de joueur.",
            body: "Un tableau de bord accessible depuis l'accueil : votre bilan face à l'ordinateur (victoires, nulles, défaites) et vos statistiques de puzzles par thème. Le bilan contre l'ordinateur se filtre sur les 7 ou 30 derniers jours, ou sur tout l'historique. En un tap sur un thème faible, l'app vous prépare un set de puzzles ciblé pour le travailler. Votre profil de faiblesses — phase de partie, ouvertures qui vous coûtent des points, motifs tactiques manqués — se construit au fil des parties que vous analysez."
        ),
        .init(
            id: "repertoires", group: .data, icon: "square.and.arrow.up", tint: Theme.warning,
            title: "Vos répertoires et le partage",
            summary: "Importer vos propres répertoires et les partager par fichier.",
            body: "AJOUTER LE VÔTRE\nDans Ouvertures, touchez « + » : collez un PGN ou ouvrez un fichier .pgn. Les variantes sont conservées : vous obtenez l'arbre complet. Indiquez le camp étudié. Vos annotations suivent : ? et ?? deviennent des pièges, ?! des imprécisions, et vos commentaires s'affichent sous le plateau.\n\nLE PARTAGER\n« … » à droite du répertoire, puis « Partager » : un simple fichier, par AirDrop, Messages ou Fichiers. Celui qui le reçoit touche « + », puis « Ouvrir un fichier ». Ni compte ni serveur : le fichier EST le répertoire. Il emporte les coups, les commentaires et les annotations, jamais votre progression — elle est attachée aux positions, et profite aussi aux répertoires que vous importez.\n\nSUPPRIMER\n« … », puis « Supprimer » : le fichier quitte l'appareil, votre progression reste. Les 58 ouvertures livrées ne se suppriment ni ne se partagent.\n\nÀ SAVOIR\nVos répertoires suivent la synchronisation iCloud quand elle est activée. Le contenu d'un livre ou d'un cours payant appartient à son auteur : ne partagez que ce que vous avez le droit de partager."
        ),
        .init(
            id: "icloud", group: .data, icon: "icloud", tint: Theme.info,
            title: "Synchronisation iCloud",
            summary: "Vos parties et votre progression sur tous vos appareils.",
            body: "Vos parties et votre progression sur iPhone, iPad et Mac, par votre iCloud privé : aucun compte ChessLab, aucun serveur tiers. Désactivée par défaut.\n\nACTIVER\nRéglages › Synchronisation › « Synchroniser via iCloud », sur chaque appareil. ChessLab se relance de lui-même ; si une tâche l'en empêche, l'app vous dit comment faire. La carte Synchronisation dit où en est l'échange, et « Vos appareils » liste ceux qui sont reliés. Un appareil manque ? Même compte Apple, app à jour, synchronisation activée sur lui aussi.\n\nCE QUI SUIT\nParties terminées et partie en cours, progression des ouvertures et des finales, répertoires, programmes Woodpecker, Visualisation, collections de puzzles importées et préférences. La langue et les sons restent propres à chaque appareil.\n\nÀ SAVOIR\niOS choisit le moment des échanges : de quelques secondes à quelques minutes, et « Synchroniser maintenant » relance ce qui peut l'être. Deux parties en cours sur deux appareils : la plus récemment jouée l'emporte. Si l'autre appareil joue pendant que l'échiquier est ouvert ici, un bandeau propose de rattraper ses coups."
        ),
        .init(
            id: "settings", group: .data, icon: "gearshape.fill", tint: Theme.textSecondary,
            title: "Réglages",
            summary: "Langue, plateau, notation et synchronisation.",
            body: "Langue de l'interface (français, anglais, espagnol, allemand, italien, portugais, ou celle du système), thème du plateau — choisi ici une fois pour tous les écrans —, notation des pièces (française R D T F C, anglaise, espagnole, allemande, italienne ou portugaise), affichage du thème d'un puzzle (mat, fourchette, clouage… à masquer pour chercher sans indice), et synchronisation iCloud."
        ),
    ]

    /// La saisie du champ de recherche (31/12/2026). Vide : l'Aide s'affiche en entier, comme avant.
    @State private var query = ""

    /// Le titre TRADUIT d'une rubrique, tel qu'il s'affiche — et tel que la recherche le lit.
    private func title(of module: Module) -> String {
        if let argument = module.titleArgument { return LocalizationController.string(module.title, argument) }
        return LocalizationController.string(module.title)
    }

    private func matches(_ module: Module) -> Bool {
        HelpSearch.matches(query, in: [
            title(of: module), LocalizationController.string(module.summary), LocalizationController.string(module.body),
        ])
    }

    private func matches(_ item: Question) -> Bool {
        HelpSearch.matches(query, in: [LocalizationController.string(item.question), LocalizationController.string(item.answer)])
    }

    /// Sous le titre : le résumé — ou, pendant une recherche dont le mot n'est QUE dans le corps de la rubrique,
    /// l'extrait qui le porte : sans lui, on ne verrait pas pourquoi la rubrique répond.
    private func subline(of module: Module, searching: Bool) -> String {
        let summary = LocalizationController.string(module.summary)
        guard searching, !HelpSearch.matches(query, in: [title(of: module), summary]),
              let excerpt = HelpSearch.excerpt(query, in: LocalizationController.string(module.body)) else { return summary }
        return excerpt
    }

    var body: some View {
        // Une recherche ne garde que ce qui y répond : questions et rubriques. La visite, le contact et les
        // remerciements s'effacent, ils ne sont pas ce qu'on cherche. Ouverte depuis un module, pas de recherche.
        let searching = !embedded && HelpSearch.isActive(query)
        let shownQuestions = searching ? questions.filter(matches) : questions
        let shownModules = searching ? modules.filter(matches) : modules
        return ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !embedded && !searching {
                        Text("Chaque mode de ChessLab en bref.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                            .padding(.bottom, 2)

                        // EN TÊTE, pas au fond : celui qui ouvre l'Aide pour
                        // retrouver la visite ne doit pas la chercher sous douze
                        // modules.
                        discoveryReplayCard
                        whatsNewReplayCard
                    }
                    if !embedded && !shownQuestions.isEmpty {
                        faqSection(shownQuestions)
                    }

                    ForEach(shownModules.filter { $0.group == nil }) { module in
                        moduleCard(module, searching: searching)
                    }
                    ForEach(Group.allCases, id: \.self) { group in
                        let inGroup = shownModules.filter { $0.group == group }
                        // Un groupe sans rubrique qui réponde ne garde pas son intertitre tout seul.
                        if !inGroup.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(group.title)
                                    .font(.caption.weight(.heavy)).tracking(1.1).textCase(.uppercase)
                                    .foregroundStyle(Theme.textTertiary)
                                    .padding(.top, 8)
                                    .accessibilityAddTraits(.isHeader)
                                ForEach(inGroup) { module in
                                    moduleCard(module, searching: searching)
                                }
                            }
                        }
                    }

                    if searching && shownQuestions.isEmpty && shownModules.isEmpty {
                        EmptyStateView(
                            "Aucun résultat", systemImage: "magnifyingglass",
                            description: Text("Aucune rubrique de l'aide ne correspond à cette recherche.")
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                        .accessibilityIdentifier("helpNoResults")
                    }

                    if !embedded && !searching {
                        contactCard
                        thanksCard
                    }
                }
                .padding(20)
                .frame(maxWidth: Theme.readableWidth, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            // Le clavier cache la moitié des résultats : un geste de défilement le range.
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                guard let focus else { return }
                DispatchQueue.main.async { proxy.scrollTo(focus, anchor: .top) }
            }
        }
        .appBackground()
        .modifier(HelpSearchField(query: $query, enabled: !embedded))
        .navigationTitle("Aide")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    /// Rejouer la visite guidée. La demande REMONTE par notification :
    /// l'Aide est poussée dans la pile, et c'est l'accueil — plus haut —
    /// qui possède la visite et videra la pile en la lançant.
    private var discoveryReplayCard: some View {
        Button {
            NotificationCenter.default.post(name: .replayDiscoveryTour, object: nil)
        } label: {
            HStack(alignment: .top, spacing: 14) {
                IconBadge(systemImage: "sparkles", tint: Theme.accent, size: 42)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Revoir la visite guidée")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Deux minutes pour resituer les commandes essentielles.")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier("replayDiscoveryTour")
    }

    /// Rejouer le court parcours des nouveautés de la dernière version.
    private var whatsNewReplayCard: some View {
        Button {
            NotificationCenter.default.post(name: .replayWhatsNewTour, object: nil)
        } label: {
            HStack(alignment: .top, spacing: 14) {
                IconBadge(systemImage: "star.fill", tint: Theme.violet, size: 42)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Revoir les nouveautés")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Un court parcours des nouveautés, là où elles vivent.")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier("replayWhatsNewTour")
    }

    /// Questions fréquentes : une ligne par question, la réponse se déplie au toucher.
    private func faqSection(_ items: [Question]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Questions fréquentes")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
                .padding(.bottom, 8)
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { Divider().overlay(Theme.stroke) }
                faqRow(item)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func faqRow(_ item: Question) -> some View {
        let isOpen = openQuestion == item.id
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { openQuestion = isOpen ? nil : item.id }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(verbatim: LocalizationController.string(item.question))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.textTertiary)
                        .rotationEffect(.degrees(isOpen ? 0 : -90))
                }
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("faq-\(item.id)")
            .accessibilityHint(Text(isOpen ? "Replier" : "Afficher la réponse"))

            if isOpen {
                Text(verbatim: LocalizationController.string(item.answer))
                    .font(.callout)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let action = item.action {
                    Button { onOpen(action.destination) } label: {
                        HStack(spacing: 4) {
                            Text(action.label)
                            Image(systemName: "arrow.forward")
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                    }
                    .buttonStyle(.pressable)
                    .accessibilityIdentifier("faq-\(item.id)-open")
                }
                Spacer().frame(height: 6)
            }
        }
    }

    /// Une rubrique REPLIÉE : icône, titre et une phrase ; le texte se déplie au toucher.
    private func moduleCard(_ module: Module, searching: Bool = false) -> some View {
        let isOpen = openModule == module.id
        return VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { openModule = isOpen ? nil : module.id }
            } label: {
                HStack(alignment: .center, spacing: 14) {
                    IconBadge(systemImage: module.icon, tint: module.tint, size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: title(of: module))
                            .font(.headline)
                            .foregroundStyle(Theme.textPrimary)
                        Text(verbatim: subline(of: module, searching: searching))
                            .font(.footnote)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.textTertiary)
                        .rotationEffect(.degrees(isOpen ? 0 : -90))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("help-\(module.id)")
            .accessibilityHint(Text(isOpen ? "Replier" : "Afficher la réponse"))

            if isOpen {
                HelpText(text: LocalizationController.string(module.body))
                switch module.extra {
                case .guessScoring: GuessScoringTable()
                case nil: EmptyView()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .id(module.id)
    }

    /// Largeur de la photo de l'auteur : 60 % de la **fenêtre**.
    ///
    /// C'était 60 % de `UIScreen.main.bounds`, consommé en `.frame(width:)`,
    /// donc une largeur DURE calculée sur l'écran physique — jamais sur la
    /// fenêtre. Sur iPhone portrait ça passait (marge d'environ 22 pt), mais
    /// en **Slide Over** sur iPad (fenêtre de 320 pt, écran de 1 024) l'image
    /// réclamait 670 pt : 420 pt hors cadre, et la valeur ne s'invalidait
    /// jamais au redimensionnement. `UIScreen.main` est par ailleurs déprécié
    /// depuis iOS 16.
    ///
    /// Le bon modèle était déjà dans le dépôt : ``AppBackground`` mesure la
    /// **vue**. On fait pareil, avec un `containerRelativeFrame`, qui suit la
    /// fenêtre et se réévalue à chaque redimensionnement.
    private static let authorImageWidthFraction: CGFloat = 0.6

    /// Largeur de la colonne icône + espacement du `moduleCard` — reprise ici
    /// pour aligner la photo sous le même retrait que le titre et le texte.
    private static let cardLeadingInset: CGFloat = 42 + 14

    private var contactCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                IconBadge(systemImage: "envelope.fill", tint: Theme.accent, size: 42)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Contactez le développeur")
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Text("Vos retours et suggestions pour améliorer l'app sont toujours les bienvenus : tout est lu, et chaque message compte. En cas de bug ou de comportement inattendu, n'hésitez pas à écrire par e-mail, en précisant le modèle de votre iPhone ou iPad, la version d'iOS, et une courte description du problème.")
                        .font(.callout)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Link("tm@maeder.com", destination: URL(string: "mailto:tm@maeder.com")!)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(Theme.accent)
                }
            }
            HStack {
                Spacer().frame(width: Self.cardLeadingInset)
                Image("Author")
                    .resizable()
                    .scaledToFit()
                    .containerRelativeFrame(.horizontal) { width, _ in
                        width * Self.authorImageWidthFraction
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityElement(children: .combine)
    }

    /// Dernière carte de l'aide, après le contact : ce que l'app doit à
    /// quelqu'un d'autre que son développeur.
    private var thanksCard: some View {
        HStack(alignment: .top, spacing: 14) {
            IconBadge(systemImage: "heart.fill", tint: Theme.rose, size: 42)
            VStack(alignment: .leading, spacing: 4) {
                Text("Remerciements")
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                Text("Un grand merci à Nils Gauthey pour tout le travail accompli sur ChessLab. Ses relectures, ses corrections et ses idées ont fait progresser l'app dans son ensemble, et tout particulièrement la qualité des ouvertures et des finales : les lignes que vous étudiez ici lui doivent beaucoup.")
                    .font(.callout)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityElement(children: .combine)
    }
}

/// Le texte d'une rubrique de l'Aide, découpé (29/11/2026) : un paragraphe dont la première ligne est en CAPITALES
/// (« CHOISIR UNE PARTIE », « ACTIVER »…) devient un intertitre. Ces lignes étaient noyées dans le texte.
/// Pendant Android : `HelpText` (HelpScreen.kt), même règle.
/// Le champ de recherche de l'Aide, le même que celui des listes (parties, finales, ouvertures). Pas de champ quand
/// l'Aide est ouverte depuis un module : elle n'y montre qu'une rubrique.
private struct HelpSearchField: ViewModifier {
    @Binding var query: String
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.searchable(text: $query, prompt: Text("Rechercher dans l'aide"))
        } else {
            content
        }
    }
}

struct HelpText: View {
    let text: String

    struct Section: Equatable {
        var heading: String?
        var body: String
    }

    static func sections(_ text: String) -> [Section] {
        text.components(separatedBy: "\n\n").compactMap { paragraph in
            let lines = paragraph.components(separatedBy: "\n")
            guard let first = lines.first?.trimmingCharacters(in: .whitespaces), !first.isEmpty else { return nil }
            let isHeading = lines.count > 1 && first.count <= 60 && first == first.uppercased()
                && first.contains(where: \.isLetter)
            return isHeading
                ? Section(heading: first, body: lines.dropFirst().joined(separator: "\n"))
                : Section(heading: nil, body: paragraph)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(Self.sections(text).enumerated()), id: \.offset) { _, section in
                VStack(alignment: .leading, spacing: 4) {
                    if let heading = section.heading {
                        Text(verbatim: heading)
                            .font(.caption.weight(.heavy)).tracking(0.8)
                            .foregroundStyle(Theme.accent)
                            .accessibilityAddTraits(.isHeader)
                    }
                    Text(verbatim: section.body)
                        .font(.callout)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
