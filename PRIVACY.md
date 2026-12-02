# Politique de confidentialité — ChessLab

*Dernière mise à jour : 2 décembre 2026*

ChessLab existe sur **iPhone/iPad** et sur **Android**. Cette politique couvre
les deux. Elles se ressemblent beaucoup, et là où elles diffèrent, c'est dit.

**ChessLab ne collecte aucune donnée personnelle, n'en transmet à personne, et
ne communique avec aucun de nos serveurs — nous n'en avons aucun.**

Pas de compte, pas d'inscription, pas de mesure d'audience, pas de traceur, pas
de publicité, aucun service tiers — sauf, **uniquement si vous le demandez**,
l'import de vos parties depuis Lichess ou Chess.com (voir plus bas).

## Ce qui reste sur votre appareil

Vos parties, votre progression (ouvertures, finales, puzzles), vos répertoires
importés et vos réglages sont enregistrés dans l'espace privé de l'application.
Le système réserve cet espace à ChessLab : aucune autre application n'y accède,
et il disparaît entièrement quand vous désinstallez l'app.

L'application est disponible en français, anglais, espagnol, allemand et
italien. Les cinq langues sont **embarquées dans l'application** : rien n'est
téléchargé et aucun service de traduction n'est appelé. Le choix de la langue
reste sur l'appareil, comme les autres réglages.

## La seule chose qui peut sortir : iCloud, sur iPhone et iPad

L'application iOS peut synchroniser vos parties (y compris la partie en cours),
votre progression, vos répertoires et vos réglages **entre vos propres
appareils**, par iCloud.

- Elle est **désactivée par défaut**. Rien ne part tant que vous ne l'allumez
  pas vous-même dans les réglages de l'app.
- Les données vont dans **votre** espace iCloud privé, celui de votre compte
  Apple. Nous n'y avons aucun accès, et il n'existe aucun moyen technique pour
  nous d'en avoir : nous ne détenons ni serveur ni clé.
- Pour vous montrer quels appareils synchronisent (« Vos appareils », dans les
  réglages), chaque appareil y dépose une petite fiche : son type et son modèle
  (par exemple « iPhone 11 »), le nom que vous lui avez éventuellement donné
  dans l'app, les versions de l'app et du système, la date de sa dernière
  activité et un identifiant tiré au hasard par l'app. Ni votre nom, ni le nom
  de l'appareil défini dans les réglages du système, ni aucun identifiant
  matériel ou publicitaire. Comme le reste, cette fiche ne quitte pas votre
  espace iCloud privé.
- L'usage d'iCloud est régi par la politique de confidentialité d'Apple.
- L'éteindre arrête la synchronisation ; les données déjà copiées s'effacent en
  supprimant les données de l'app depuis les réglages iCloud de votre appareil.

**L'application Android n'a pas cette fonction** : elle n'a pas de synchronisation
entre appareils (le transfert passe par un fichier `.clab` que vous exportez et
importez vous-même). Vous pouvez la faire fonctionner en mode avion — tout y
marche, y compris l'analyse des parties et les adversaires artificiels, qui
calculent sur le téléphone.

## L'import en ligne de vos parties (Lichess, Chess.com)

C'est la **seule** fonction de ChessLab qui parle à un serveur, et elle ne le
fait que lorsque vous touchez **« Chercher mes parties »**, dans *Analyser ›
Importer depuis Lichess ou Chess.com*.

- **Ce qui part** : votre pseudo (celui que vous tapez), vers `lichess.org` ou
  `api.chess.com` — le site que vous avez choisi, et lui seul. Rien d'autre :
  ni identifiant de l'appareil, ni compte, ni autre donnée de l'app.
- **Ce qui revient** : vos parties publiques, que ChessLab range sur
  l'appareil. Ces sites reçoivent la requête comme n'importe quel navigateur ;
  leur propre politique de confidentialité s'applique à cette requête.
- Jamais en tâche de fond, jamais au lancement, jamais sans votre geste. Pas de
  compte, pas de clé, pas de traceur.
- Une fois les parties importées, **tout fonctionne sans réseau**, comme avant.
- Sur Android, c'est la seule raison de la permission `INTERNET`. Elle est
  déclarée pour cela, et pour rien d'autre.

## L'appareil photo

Le scanner de position photographie un échiquier réel ou lit une capture
d'écran, et reconstitue la position.

L'image est traitée **entièrement sur l'appareil** et n'est envoyée nulle part.
Sur Android, l'application ne demande même pas la permission `CAMERA` : elle
passe par l'application photo du système, qui lui rend une image et garde la
caméra pour elle.

Vous pouvez aussi envoyer une image à ChessLab depuis une autre application
(Photos, par exemple) avec le bouton **Partager** : l'image est transmise à
ChessLab sur l'appareil même, lue par le scanner, et ne va nulle part ailleurs.

## Le micro

Le micro ne sert qu'à une chose : **dire vos coups** pendant une partie contre
l'ordinateur, si vous allumez vous-même « Coups à la voix » dans Nouvelle
partie. Le système vous demande alors l'autorisation ; sans elle, rien ne
change.

Le micro n'écoute que pendant une telle partie, quand c'est à vous de jouer.
Ce qu'il entend est reconnu **entièrement sur l'appareil** — la reconnaissance
vocale de l'appareil est réglée pour ne jamais passer par le réseau —, comparé
aux coups possibles, puis oublié : **aucun son n'est enregistré, conservé ni
envoyé**. Sur iPhone et iPad, iOS peut télécharger une fois, auprès d'Apple, le
modèle de langue de la reconnaissance, comme il télécharge une voix ; rien de
ce que vous dites ne part avec. Sur Android (à partir d'Android 12), c'est le
système qui, si vous allumez la fonction, propose de télécharger ce modèle
auprès de Google ; l'application elle-même n'a toujours pas accès au réseau.

## Quand vous exportez quelque chose

L'application sait exporter une partie (PGN), une position (FEN) ou une
sauvegarde de vos données. Cela n'arrive **que sur votre demande**, par le
bouton de partage, et c'est **vous** qui choisissez la destination : messagerie,
fichiers, une autre application. ChessLab ne décide de rien et n'envoie rien de
lui-même. Une fois le fichier remis à l'application que vous avez choisie, il
suit la politique de confidentialité de celle-ci.

## Autres permissions

**Vibreur** (Android) — le retour haptique du plateau, et rien d'autre. Elle
n'ouvre l'accès à aucune donnée.

**Micro** (Android) — demandé seulement quand vous allumez « Coups à la voix » ;
voir « Le micro » plus haut.

## Supprimer vos données

Désinstallez l'application : tout part avec elle. Vous pouvez aussi vider ses
données depuis les réglages du système. Si vous aviez allumé la synchronisation
iCloud, effacez-y les données de ChessLab depuis les réglages iCloud.

Il n'y a rien à nous demander d'effacer : nous ne détenons rien.

## Enfants

L'application ne collecte aucune donnée, d'aucun utilisateur, quel que soit son
âge.

## Modifications

Toute modification sera publiée sur cette page, avec sa date. L'historique
complet est consultable dans le dépôt du code source.

## Code source

ChessLab embarque Stockfish, publié sous licence GPLv3, qui impose de mettre le
code source complet à disposition. Il l'est : <https://github.com/thmaed/ChessLab>

## Contact

thmaed@icloud.com

---

# Privacy Policy — ChessLab

*Last updated: 2 December 2026*

ChessLab exists on **iPhone/iPad** and on **Android**. This policy covers both.
They are very similar, and where they differ, it is said.

**ChessLab collects no personal data, transmits none to anyone, and talks to
none of our servers — we have none.**

No account, no sign-up, no analytics, no trackers, no advertising, no
third-party services — except, **only when you ask for it**, importing your
games from Lichess or Chess.com (see below).

## What stays on your device

Your games, your progress (openings, endgames, puzzles), the repertoires you
import and your settings are stored in the app's private storage. The system
reserves that storage for ChessLab: no other app can reach it, and it is
removed entirely when you uninstall the app.

The app is available in French, English, Spanish, German and Italian. All five
languages are **built into the app**: nothing is downloaded and no translation
service is called. Your language choice stays on the device, like your other
settings.

## The one thing that can leave: iCloud, on iPhone and iPad

The iOS app can sync your games (including the game in progress), progress,
repertoires and settings **between your own devices**, through iCloud.

- It is **off by default**. Nothing leaves until you switch it on yourself in
  the app's settings.
- The data goes to **your** private iCloud, under your Apple account. We have
  no access to it, and no technical means of ever having any: we hold neither
  server nor key.
- To show you which devices sync ("Your devices", in the settings), each
  device leaves a small record there: its type and model (for example
  "iPhone 11"), the name you may have given it in the app, the app and system
  versions, when it was last active, and an identifier the app draws at
  random. Not your name, not the device name set in the system settings, and
  no hardware or advertising identifier. Like everything else, this record
  never leaves your private iCloud.
- Use of iCloud is governed by Apple's privacy policy.
- Turning it off stops the sync; data already copied is removed by deleting
  ChessLab's data from your device's iCloud settings.

**The Android app has no such feature**: it has no sync between devices (transfer
goes through a `.clab` file you export and import yourself). You can run it in
airplane mode — everything works, including game analysis and the computer
opponents, which compute on the phone.

## Importing your games online (Lichess, Chess.com)

This is the **only** ChessLab feature that talks to a server, and it does so only
when you tap **"Find my games"**, in *Analyse › Import from Lichess or Chess.com*.

- **What is sent**: your username (the one you type), to `lichess.org` or
  `api.chess.com` — the site you chose, and that site only. Nothing else: no
  device identifier, no account, no other app data.
- **What comes back**: your public games, which ChessLab stores on the device.
  These sites receive the request like any web browser's; their own privacy
  policy applies to that request.
- Never in the background, never at launch, never without your tap. No account,
  no key, no tracker.
- Once the games are imported, **everything works without a network**, as before.
- On Android, this is the only reason for the `INTERNET` permission. It is
  declared for that, and nothing else.

## The camera

The position scanner photographs a real chessboard or reads a screenshot, and
reconstructs the position.

The image is processed **entirely on the device** and is sent nowhere. On
Android the app does not even request the `CAMERA` permission: it goes through
the system's camera app, which hands back an image and keeps the camera to
itself.

You can also send an image to ChessLab from another app (Photos, for example)
with the **Share** button: the image is handed to ChessLab on the device itself,
read by the scanner, and goes nowhere else.

## The microphone

The microphone has one use only: **saying your moves** during a game against
the computer, if you switch on "Voice moves" yourself in New game. The system
then asks for your permission; without it, nothing changes.

The microphone only listens during such a game, when it is your turn. What it
hears is recognised **entirely on the device** — the device's speech
recognition is set never to go through the network —, matched against the
possible moves, then forgotten: **no sound is recorded, kept or sent**. On
iPhone and iPad, iOS may download the recognition's language model from Apple
once, as it downloads a voice; nothing you say goes with it. On Android (from
Android 12), it is the system that, if you switch the feature on, offers to
download that model from Google; the app itself still has no network access.

## When you export something

The app can export a game (PGN), a position (FEN) or a backup of your data.
This happens **only when you ask**, through the share button, and **you** choose
the destination: mail, files, another app. ChessLab decides nothing and sends
nothing by itself. Once the file is handed to the app you chose, it follows
that app's privacy policy.

## Other permissions

**Vibrate** (Android) — the board's haptic feedback, and nothing else. It opens
access to no data.

**Microphone** (Android) — requested only when you switch on "Voice moves"; see
"The microphone" above.

## Deleting your data

Uninstall the app: everything goes with it. You can also clear its data from
system settings. If you had switched iCloud sync on, remove ChessLab's data
from your iCloud settings.

There is nothing to ask us to erase: we hold nothing.

## Children

The app collects no data, from any user, of any age.

## Changes

Any change will be published on this page, with its date. The full history is
visible in the source code repository.

## Source code

ChessLab embeds Stockfish, released under the GPLv3 licence, which requires
making the app's complete source code available. It is:
<https://github.com/thmaed/ChessLab>

## Contact

thmaed@icloud.com
