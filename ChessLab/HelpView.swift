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

    /// Une question PRATIQUE, telle qu'on se la pose, et sa réponse. Née des
    /// retours d'utilisateurs (28/10/2026) : les fonctions existaient, l'Aide les
    /// décrivait par module, et personne ne les trouvait par la tâche.
    private struct Question: Identifiable {
        let id: String
        let question: LocalizedStringKey
        let answer: LocalizedStringKey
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

    private struct Module: Identifiable {
        let id = UUID()
        let icon: String
        let tint: Color
        let title: LocalizedStringKey
        let body: LocalizedStringKey
    }

    /// La version affichée vient du BUNDLE : le titre des nouveautés
    /// mentionnait « 1.6 » alors que l'app était en 1.7.1 — un numéro écrit
    /// en dur périme à chaque livraison, celui-ci ne peut plus.
    private static let appVersion = Bundle.main.object(
        forInfoDictionaryKey: "CFBundleShortVersionString"
    ) as? String ?? ""

    private let modules: [Module] = [
        // Le titre prend le numéro de version TOUT SEUL : le corps doit donc être celui de la version courante.
        // (Build 23 : ce bloc annonçait « 2.3 » au-dessus des nouveautés de la 2.2 ; 2.4 : même contrôle.) À chaque version, écrire
        // ici ses nouveautés et faire descendre les précédentes dans un bloc au titre FIGÉ, comme ci-dessous.
        .init(
            icon: "sparkles", tint: Theme.accent,
            title: "Nouveautés de la version \(Self.appVersion)",
            body: "• Coups à la voix : dictez votre coup (« cavalier f3 », « petit roque », « annule »), reconnu sur l'appareil, sans réseau. Réglage dans Nouvelle partie.\n• À l'aveugle : jouez sans voir tout ou partie des pièces ; « Coup d'œil » pour vérifier, et une voix au choix qui répète les coups.\n• Visualisation : un nouveau module pour voir l'échiquier dans sa tête, en cinq marches.\n• Puzzles : « Contre la montre » — 3 minutes, autant de puzzles que possible.\n• Nouvelle partie : écran refait, l'adversaire en vedette et les aides en pastilles.\n• iCloud : la liste « Vos appareils » dans les Réglages, et les changements d'un appareil arrivent plus vite sur l'autre."
        ),
        .init(
            icon: "sparkles", tint: Theme.info,
            title: "Nouveautés 2.3",
            body: "• Langues : l'app parle aussi espagnol, allemand et italien — interface, aide, cours d'ouvertures et de finales.\n• Notation des coups : « Automatique » suit la langue de l'app ; un autre choix reste mémorisé.\n• Accueil : quatre grandes tuiles, les autres modes sous « Plus ».\n• Analyser : un seul « Importer un fichier », qui reconnaît une partie, une position ou une base de parties.\n• Réglages : thèmes et jeux de pièces en vignettes."
        ),
        .init(
            icon: "sparkles", tint: Theme.teal,
            title: "Nouveautés 2.2",
            body: "• Scanner : lecture plus fiable des captures d'écran, des photos d'écran et des plateaux réels.\n• Partager : depuis Photos, Partager › ChessLab envoie l'image au scanner.\n• Puzzles : vos collections s'importent en PGN, se travaillent en série ou en programme Woodpecker et s'exportent ; un réglage masque le thème du puzzle.\n• Laboratoire : séries en Chess960, une position tirée pour chaque paire de parties.\n• Moteur : Stockfish 19 ; une jauge de progression suit l'analyse en cours.\n• Coup Volé : correction de la prise en passant au second coup."
        ),
        .init(
            icon: "flame.fill", tint: Theme.warning,
            title: "Séance du jour",
            body: "Chaque jour, l'app rassemble ce qu'il faut revoir, dans l'ordre : positions d'ouverture dues (répétition espacée), puzzles ratés, puzzles tirés de vos parties, votre cycle Woodpecker s'il est en cours (fait dès que vous y avez travaillé aujourd'hui), et une finale du jour. Elle se veut courte : 5 puzzles au plus par étape et un plafond d'ouvertures que vous réglez en bas de l'écran (2, 5 ou 8). Seules les positions DUES comptent : parcourir une ligne jusqu'à la position à revoir n'épuise pas votre quota. Une étape passe à « fait » quand son objectif du jour est atteint. Votre série compte les jours d'entraînement de suite ; des médailles marquent 3, 7, 30, 100 et 365 jours. Les révisions que l'app planifie après une partie ne comptent pas dans la série."
        ),
        .init(
            icon: "cpu", tint: Theme.accent,
            title: "Contre l'ordinateur",
            body: "Choisissez d'abord votre adversaire : un personnage, ou Stockfish. Neuf personnages sont joués par Maia-3, un réseau entraîné sur des millions de parties humaines qui ne cherche pas le meilleur coup mais celui qu'un humain de ce niveau jouerait — gaffes comprises. Chacun a son style, son répertoire d'ouvertures et son tempérament, et son niveau se règle sur l'échelle humaine (proche de Lichess, pas comparable à l'Elo de Stockfish). Stockfish n'intervient derrière eux que pour les mats courts, les finales à peu de pièces et les répétitions. Sinon, Stockfish lui-même, bridé au niveau de votre choix, du débutant au maximum. Réglez ensuite votre couleur, la limite de temps (éteinte par défaut : allumez-la pour choisir une cadence — l'app retient votre dernier choix) et les aides : indice (flèches des meilleurs coups), alerte en cas de coup risqué et barre d'évaluation. Après la partie, un bouton mène directement à l'analyse. En cours de partie, « Changer de mode » (en haut à droite) envoie la position affichée vers l'analyse, le Laboratoire ou une partie à deux — la partie vous attend au retour."
        ),
        .init(
            icon: "mic.fill", tint: Theme.accent,
            title: "Jouer à la voix",
            body: "Dans Nouvelle partie, carte « Partie », allumez « Coups à la voix ». Pendant la partie, le micro écoute seul quand c'est à vous de jouer : dites votre coup — « cavalier f3 », « fou prend c6 », « e4 », « petit roque », « e8 dame » pour une promotion.\n\nLe coup compris est joué tout de suite et s'affiche en haut de l'échiquier ; dites « annule » pour le reprendre. Un coup impossible ou une phrase mal comprise vous est dit à voix haute. Si deux pièces peuvent aller sur la même case, ajoutez la colonne de départ : « cavalier b d2 ». La pastille du micro, sous l'échiquier, à côté de votre nom, coupe le micro le temps d'une conversation ; touchez-la de nouveau pour le rallumer. Vous pouvez toujours jouer sur l'échiquier, que le micro soit allumé ou non.\n\nVotre voix est reconnue sur l'appareil, sans réseau, et n'est jamais enregistrée. La reconnaissance est plus précise sur les iPhone récents ; sur un appareil plus ancien, dites des coups courts, « e quatre » plutôt que « pion en e quatre »."
        ),
        .init(
            icon: "person.2.fill", tint: Theme.info,
            title: "Deux joueurs",
            body: "Deux personnes jouent sur le même appareil. Le mode « table » retourne les pièces pour rester lisible face à face. La partie terminée s'enregistre dans la bibliothèque."
        ),
        .init(
            icon: "die.face.5.fill", tint: Theme.violet,
            title: "Variantes",
            body: "D'autres façons de jouer aux échecs, présentées en tuiles — douze en tout. Chess960 (Fischer Random) : position de départ tirée au hasard, choisie par numéro (0-959) ou composée vous-même — contre l'ordinateur ou à deux, avec analyse de fin de partie. Contre l'ordinateur : Roi de la colline (le premier roi au centre gagne), Trois échecs, Horde (les Blancs n'ont que des pions), Course des rois, Atomique (chaque capture explose), Antéchecs (perdez tout pour gagner), Crazyhouse (les pièces capturées rejoignent votre réserve et se reposent sur l'échiquier), Coup Volé (jouez un coup avec une pièce adverse), Duck Chess (un canard bloque une case et bouge à chaque tour), Barricades (d4 et e5 murées) et Barricades aléatoires (les murs changent de case à chaque coup). Chaque tuile explique ses règles sur son écran de réglages ; indice, alerte gaffe, barre d'évaluation et analyse partout, force de l'ordinateur réglable comme ailleurs."
        ),
        .init(
            icon: "puzzlepiece.fill", tint: Theme.violet,
            title: "Puzzles",
            body: "Résolvez des problèmes tactiques, issus de la bibliothèque Lichess embarquée ou générés depuis vos propres erreurs en analyse. Filtrez par provenance (vos parties ou la bibliothèque), niveau, phase de partie et thème, ou ne rejouez que les puzzles ratés à votre dernière tentative. Un coup qui mate est toujours accepté, même s'il diffère de la solution. Vous avez UN essai : un puzzle se résout en calculant la variante jusqu'au bout, pas en tentant un coup pour voir. Si vous préférez chercher en tâtonnant, repassez à trois essais dans les Réglages. Votre cote personnelle, sur l'échelle des puzzles Lichess, suit vos réussites : elle bouge vite au début puis se stabilise ; réussi avec l'indice, un puzzle ne rapporte rien et coûte quelques points ; la puce « À mon niveau » propose des puzzles proches de votre cote. La répétition espacée planifie les révisions et un bilan suit votre réussite et vos thèmes faibles. La méthode Woodpecker reprend un lot fixe de 10, 25 ou 50 puzzles, cycle après cycle dans un nouvel ordre, pour en trouver plus et plus vite ; elle ne touche pas à la répétition espacée. Vos propres puzzles (un fichier PGN dont chaque partie est un puzzle, avec son en-tête FEN ; le premier coup est joué d'avance, comme sur Lichess) s'importent depuis l'écran Puzzles : chaque fichier devient une collection, rangée à part, qu'on travaille en série ou en programme Woodpecker complet. « Changer de mode » (en haut à droite) emporte la position du puzzle vers le Laboratoire, l'ordinateur ou Deux joueurs. Le menu d'une collection l'exporte en PGN : c'est aussi sa sauvegarde, et le fichier se réimporte tel quel."
        ),
        .init(
            icon: "chart.bar.fill", tint: Theme.rose,
            title: "Progrès",
            body: "Un tableau de bord accessible depuis l'accueil : votre bilan face à l'ordinateur (victoires, nulles, défaites) et vos statistiques de puzzles par thème. Le bilan contre l'ordinateur se filtre sur les 7 ou 30 derniers jours, ou sur tout l'historique. En un tap sur un thème faible, l'app vous prépare un set de puzzles ciblé pour le travailler. Votre profil de faiblesses — phase de partie, ouvertures qui vous coûtent des points, motifs tactiques manqués — se construit au fil des parties que vous analysez."
        ),
        .init(
            icon: "books.vertical.fill", tint: Theme.warning,
            title: "Ouvertures",
            body: "Progressez sur 58 ouvertures rédigées à la main et multilingues, toutes relues au moteur. Un index en arbre montre toutes les variantes sans doublon : touchez n'importe quel coup pour ouvrir sa position. Sous le plateau, les coups des maîtres avec leurs pourcentages, les trois meilleurs coups de Stockfish et une barre d'évaluation ; des flèches colorées signalent le coup recommandé, les pièges et les imprécisions. Deux menus filtrent la liste : Camp (Blancs ou Noirs) et Niveau (Classiques — les 19 ouvertures les plus jouées —, Club, Avancé). Chaque carte montre la position clé, le niveau et votre maîtrise. Entraînez-les en répétition espacée — l'app planifie vos révisions toute seule — et retrouvez votre progression sur tous vos appareils via iCloud. Depuis le lecteur, « Changer de mode » envoie la position atteinte vers le Laboratoire, l'ordinateur ou une partie à deux."
        ),
        .init(
            icon: "crown.fill", tint: Theme.gold,
            title: "Finales",
            body: "78 cours pour convertir vos finales, groupés par famille : pions, tours, fous, cavaliers, déséquilibres, dames, mats élémentaires, études célèbres (Réti, Saavedra, Lasker, Troitsky, Kubbel…) et thèmes transversaux (deux faiblesses, domination, pat comme ressource…). Chaque ligne est vérifiée par table de finales — le verdict mathématique exact : aucun coup enseigné ne lâche le gain, aucune défense proposée ne perd la nulle. Depuis le lecteur, le menu « S'entraîner » propose la ligne guidée OU l'entraînement libre — conclure la position contre la meilleure défense, où tout coup qui préserve le verdict est accepté, pas seulement celui de la leçon, et un coup qui le lâche est repris avec l'explication. Révision espacée et synchronisation iCloud, comme les ouvertures."
        ),
        .init(
            icon: "eye", tint: Theme.teal,
            title: "Visualisation",
            body: "Voir l'échiquier dans sa tête, marche après marche. Cochez les marches à travailler : la série mélange celles qui sont cochées.\n\nLES CINQ MARCHES\n1. Les cases : la couleur d'une case, la trouver sur un plateau sans coordonnées, la nommer.\n2. Les lignes : même diagonale, croisements, trajets du cavalier.\n3. Suivre les pièces : des coups annoncés en notation, sans plateau — sont-ils possibles, qu'attaque la pièce ?\n4. La position sans plateau : échec, pièce en prise, case attaquée.\n5. Calculer : un puzzle s'affiche, choisi un peu sous votre cote ; « J'ai mémorisé » cache les pièces, puis vous jouez le coup — ou la suite après deux coups donnés — sur le plateau vide, en touchant la case de départ puis celle d'arrivée. Tout coup qui mate est juste.\n\nRÉGLAGES\nDurée : 10 ou 20 questions, 1 ou 2 minutes. Chrono par question : Sans, Court, Moyen ou Long ; il grandit avec la marche (une position laisse quatre fois plus de temps qu'une case). « Vu des Noirs » retourne le plateau.\n\nPROGRÈS\nLes exercices sont générés à l'infini. Une question ratée revient dans les séries suivantes jusqu'à deux réussites. Le pourcentage affiché à côté d'une marche porte sur ses 50 dernières questions. La flèche de retour ramène aux réglages ; ce qui a été répondu reste compté."
        ),
        .init(
            icon: "questionmark.square.dashed", tint: Theme.gold,
            title: "Devinez le coup",
            body: "Rejouez une partie de maître en cachant la suite et devinez chaque coup — l'exercice que Bruce Pandolfini a rendu célèbre sous le nom de « Solitaire Chess ».\n\nCHOISIR UNE PARTIE\nLe recueil compte plus de 1 000 parties de maîtres, de Morphy à Kasparov, dont 150 de Rubinstein et une soixantaine de parties célèbres ; les autres sont choisies parmi les mieux jouées, mesurées par Stockfish. Cherchez un joueur, un tournoi, une ouverture ou une année ; filtrez par époque, famille d'ouvertures, résultat ou miniatures (25 coups au plus) ; ou touchez un maître pour voir ses parties. Vos parties importées dans Analyser › Bibliothèque y sont aussi, et le menu d'une partie de la bibliothèque propose « Deviner les coups ».\n\nRÉGLAGES\nLe camp à deviner (Blancs, Noirs ou les deux) et le coup de départ (7 par défaut) : les coups d'avant sont joués d'office.\n\nLE VERDICT\nJouez votre coup sur le plateau. Le coup du maître, ou un coup que Stockfish juge aussi bon, compte juste ; un coup un peu moins bon rapporte une partie des points, un coup nettement moins bon aucun. Les flèches montrent le coup du maître (vert), le vôtre (rouge) et celui que préfère Stockfish (bleu). Le coup du maître reçoit sa qualité (!!, !, ?!…), et une phrase dit pourquoi votre coup était moins bon. « Montrer le coup » donne la réponse, comptée fausse.\n\nLE BILAN\nCoups justes et faux, part des points, coup où la partie quitte la théorie, et chaque coup en détail. « Analyser la partie » l'ouvre dans l'analyse."
        ),
        .init(
            icon: "square.and.arrow.up", tint: Theme.warning,
            title: "Vos répertoires et le partage",
            body: "AJOUTER LE VÔTRE\nDans Ouvertures, touchez « + » en haut à droite. Collez un PGN, ou ouvrez un fichier .pgn : les variantes entre parenthèses sont conservées, vous obtenez donc l'arbre complet et pas seulement la ligne principale. Indiquez le camp que vous étudiez — c'est le seul renseignement qu'un PGN ne contient pas. Vos annotations suivent : ? et ?? deviennent des pièges signalés, ?! des imprécisions, et vos commentaires s'affichent sous le plateau.\n\nLE PARTAGER\nTouchez le bouton « … » à droite d'un de vos répertoires, puis « Partager » : l'app envoie un simple fichier, par AirDrop, Messages, Fichiers ou ce que vous voulez. Celui qui le reçoit fait « + » puis « Ouvrir un fichier ». Il n'y a ni compte à créer, ni serveur ChessLab : le fichier EST le répertoire, et il ne passe que par où vous l'envoyez.\n\nCE QUI EST PARTAGÉ, ET CE QUI NE L'EST PAS\nLe fichier contient les coups, vos commentaires et vos annotations. Il ne contient PAS votre progression : ce que vous avez mémorisé reste chez vous. À l'inverse, un répertoire que vous importez profite tout de suite de ce que vous savez déjà des positions qu'il contient, même apprises dans une ouverture livrée avec l'app — la mémorisation est attachée aux positions, pas aux fichiers.\n\nSUPPRIMER\nLe même bouton « … », puis « Supprimer ». Le fichier quitte cet appareil ; votre progression sur ces positions est conservée. Les 58 ouvertures livrées, elles, ne peuvent être ni supprimées ni partagées.\n\nSUR TOUS VOS APPAREILS\nVos répertoires suivent la synchronisation iCloud, comme vos parties et votre progression : importé sur l'iPhone, un répertoire apparaît sur l'iPad. Activez la synchronisation dans les Réglages — elle est désactivée par défaut, l'app fonctionnant entièrement hors ligne.\n\nET LES DROITS D'AUTEUR\nLe contenu d'un livre ou d'un cours payant appartient à son auteur. Le saisir pour votre usage personnel est une chose ; le rediffuser en est une autre. Partagez ce que vous avez écrit, ou ce que vous avez le droit de partager."
        ),
        .init(
            icon: "chart.xyaxis.line", tint: Theme.teal,
            title: "Analyser",
            body: "Analysez une partie ou une position avec Stockfish : classification des coups (imprécision, erreur, gaffe), courbe d'évaluation, flèches des meilleurs coups et flèche rouge de la menace adverse, lecture automatique, création de puzzles depuis les erreurs, et recherche des mats manqués par l'un ou l'autre camp. Export PGN rechargeable. À la fin de l'analyse d'une de vos parties contre l'ordinateur, vos erreurs deviennent des puzzles ; l'écran Analyser met la dernière partie en tête, avec un accès direct aux mats manqués. Entrée par PGN, FEN, éditeur ou scanner. Le Coach ajoute, sous l'explication d'une faute, la part des joueurs de votre niveau qui jouent ce coup (d'après Maia : ce que jouent les humains, pas ce qui est bon)."
        ),
        .init(
            icon: "flask", tint: Theme.rose,
            title: "Laboratoire",
            body: "Faites s'affronter deux instances de Stockfish sur une série de parties pour comparer des réglages. Statistiques, écart Elo estimé avec intervalle de confiance, courbe de progression et répartition des résultats. On y arrive aussi depuis une partie ou une analyse — « Changer de mode », puis « Laboratoire » : la série démarre alors sur votre position. En fin de série, la dernière partie s'ouvre d'un tap dans l'analyse. En Chess960, une position différente est tirée pour chaque paire de parties (ou un numéro de votre choix), Stockfish seul ; la dernière partie s'ouvre alors dans l'analyse Chess960."
        ),
        .init(
            icon: "camera.viewfinder", tint: Theme.accent,
            title: "Éditeur et scanner de position",
            body: "Composez une position à la main sur le plateau, ou scannez-la depuis une capture d'écran, la photo d'un écran, ou un plateau réel vu du dessus. Un écran de confirmation vous laisse corriger la lecture avant de jouer ou d'analyser la position. Depuis Photos, Partager › ChessLab envoie l'image au scanner : ouvrez ensuite ChessLab, il la lit tout de suite."
        ),
        .init(
            icon: "gearshape.fill", tint: Theme.textSecondary,
            title: "Réglages",
            body: "Langue de l'interface (français, anglais, espagnol, allemand, italien, ou celle du système), thème du plateau — choisi ici une fois pour tous les écrans —, notation des pièces (française R D T F C, anglaise, espagnole, allemande ou italienne), affichage du thème d'un puzzle (mat, fourchette, clouage… à masquer pour chercher sans indice), et synchronisation iCloud."
        ),
        .init(
            icon: "icloud", tint: Theme.info,
            title: "Synchronisation iCloud",
            body: "Pour retrouver vos parties et votre progression sur votre iPhone, votre iPad et votre Mac. Tout passe par votre iCloud privé : aucun compte ChessLab, aucun serveur tiers. Désactivée par défaut ; l'app fonctionne entièrement hors ligne.\n\nACTIVER\nRéglages › Synchronisation › « Synchroniser via iCloud », sur chacun de vos appareils. Tout suit aussitôt : ChessLab se relance de lui-même en un instant. Si une tâche en cours l'en empêche (un import, par exemple), l'app vous demande de le fermer puis de le rouvrir, et vous montre comment. Si un autre de vos appareils synchronise déjà, l'accueil vous propose de le rejoindre.\n\nVÉRIFIER\nLa carte Synchronisation dit en un mot où en est l'échange (« À jour », « Synchronisation en cours… », ou ce qui bloque), et « Vos appareils » liste ceux qui sont reliés. Un appareil manque ? Même compte Apple, ChessLab à jour, synchronisation activée sur lui aussi.\n\nCE QUI SUIT\nVos parties terminées, la partie EN COURS (contre l'ordinateur ou à deux : l'accueil de l'autre appareil la propose à la reprise), votre progression sur les ouvertures et les finales, vos répertoires personnels, vos programmes Woodpecker, vos exercices de Visualisation (réussite et questions à revoir), vos collections de puzzles importées (les puzzles, pas votre progression dessus) et vos préférences — thème de plateau, jeu de pièces, notation, essais par puzzle, réglages de partie. La langue et les sons restent propres à chaque appareil.\n\nÀ SAVOIR\niOS choisit le moment des échanges : comptez de quelques secondes à quelques minutes ; « Synchroniser maintenant » relance ce qui peut l'être. Si deux parties différentes sont en cours sur deux appareils, la plus récemment jouée devient la partie en cours et remplace l'autre. Et si l'autre appareil joue pendant que l'échiquier est ouvert ici, un bandeau propose de rattraper ses coups."
        ),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Chaque mode de ChessLab en bref.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.bottom, 2)

                // EN TÊTE, pas au fond : celui qui ouvre l'Aide pour
                // retrouver la visite ne doit pas la chercher sous douze
                // modules.
                discoveryReplayCard
                whatsNewReplayCard

                faqSection

                ForEach(modules) { module in
                    moduleCard(module)
                }

                contactCard
                thanksCard
            }
            .padding(20)
            .frame(maxWidth: Theme.readableWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .appBackground()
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
                Image(systemName: "chevron.right")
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
                Image(systemName: "chevron.right")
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
    private var faqSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Questions fréquentes")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
                .padding(.bottom, 8)
            ForEach(Array(questions.enumerated()), id: \.element.id) { index, item in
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
                    Text(item.question)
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
                Text(item.answer)
                    .font(.callout)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let action = item.action {
                    Button { onOpen(action.destination) } label: {
                        HStack(spacing: 4) {
                            Text(action.label)
                            Image(systemName: "arrow.right")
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

    private func moduleCard(_ module: Module) -> some View {
        HStack(alignment: .top, spacing: 14) {
            IconBadge(systemImage: module.icon, tint: module.tint, size: 42)
            VStack(alignment: .leading, spacing: 4) {
                Text(module.title)
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                Text(module.body)
                    .font(.callout)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityElement(children: .combine)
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
                    Link("variospeed67@gmail.com", destination: URL(string: "mailto:variospeed67@gmail.com")!)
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
