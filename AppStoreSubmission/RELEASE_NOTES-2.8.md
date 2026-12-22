# Notes de version — ChessLab 2.8 (EN VENTE depuis le 15/12/2026, build 47)

Notes DÉTAILLÉES pour le dépôt. Les textes à coller sont dans `METADATA.md` (App Store) et `android/app/src/main/play/release-notes/` (Play). iOS : version 2.8, build 47 ; Android : versionName 2.8, versionCode 47.

## Ce qui est nouveau depuis la 2.7

- **Médailles : le palmarès** (demande d'Olivier, 10/12/2026). Une médaille gagnée reste acquise : tout se relit dans les jours d'entraînement (`MedalHistory`), rien n'est enregistré à part. Médaille dessinée à trois états (obtenue, prochaine avec anneau, à venir), écran « Médailles » (prochaine médaille, cinq paliers datés, record, total des jours), carte « Régularité » en tête de Progression, ligne de médaille de la séance du jour devenue un lien, confettis une seule fois le jour du palier. Les jours d'entraînement sont gardés 4 000 jours (400 avant).
- **Séance du jour : « Puzzles à retenter » se vide enfin** (retour d'Olivier). Un puzzle raté puis réussi à sa reprise restait compté raté ; l'objectif du jour ne pouvait pas se finir.
- **Android** : les jours d'entraînement voyagent dans le fichier `.clab` (réunion à l'import).
- **Parcours des nouveautés** : qui a déjà vu celui de la 2.7 ne reçoit que deux étapes (les médailles, l'Aide) ; les autres, le parcours entier 2.6 → 2.8 (sept étapes). Rejeu depuis l'Aide : le parcours entier.

## Ajouts du 13 au 15/12/2026 (avant téléversement)

- **« Mes erreurs » : bouton « Répéter »** (demande de Mohammed) : rejoue tout de suite les puzzles tirés de ses parties, sans toucher aux échéances. iOS + Android.
- **Clavier** : ← et → parcourent de nouveau la partie (régression du 07/12, partie dans la 2.7). iOS seul.
- **Accueil : « Parties récentes » relues à la main, plus par un `@Query` vivant** (15/12). Correction PROBABLE, NON PROUVÉE, du plantage à la première activation d'iCloud vu en production (2.7 build 45, trois rapports le 14/12 : `PuzzleProgressSync.reconcile` → `save` → observateur `@Query` → piège SwiftData). Un seul essai comparable en sa faveur ; le plantage n'était plus reproductible le soir même. À vérifier sur TestFlight : installation neuve, activer iCloud. Non mentionnée dans les nouveautés de la fiche. iOS seul (pas d'iCloud sur Android).
- Android : parties contre un personnage relisibles (déjà publié en 2.7.1, versionCode 47), « Voir tout » ouvre la bibliothèque, « Mes parties » ne sert que les puzzles dus. La 2.8 Android prendra le versionCode 48.

## Ce qui n'y est PAS

- La synchro iCloud des jours d'entraînement (iOS) : ils restent dans `UserDefaults`, comme la série depuis toujours. Les médailles ne suivent donc pas d'un iPhone à un iPad.
- iOS 17 : l'essai en 17.4 (build 46, TestFlight interne, branche `ios17-support`) attend un essai réel sur un appareil sous iOS 17 ; non fusionné.

## Avant de soumettre

- Arabe : les 12 textes des médailles, l'étape du parcours et le bloc « Nouveautés » sont à faire relire par la locutrice.
- À voir sur le Galaxy : l'écran « Médailles » et la carte « Régularité » (vus sur l'émulateur seulement).
- Aucun nouveau type CloudKit : rien à déployer dans le schéma.

---

Les textes de la fiche tels qu'ils ont été soumis, déplacés INTACTS de `METADATA.md` le 22/12/2026 (la 2.9 y prend leur place). iOS : soumise le 15/12/2026 à 13 h 50, en vente le même jour à 19 h 33. Android : 2.8, versionCode 48, envoyée en production Play le 21/12/2026.

## Nouveautés de cette version — 2.8 (4000 car. max)

C'est le champ « What's New in This Version ». Rédigé pour l'utilisateur final : ce qu'il va sentir, pas ce qui a été refactorisé. Un texte par langue de la fiche (fr-FR, en-GB, es-ES, de-DE, it, pt-BR, pt-PT, ar-SA) ; les langues autres que le français et l'anglais sont de Claude, faute de locuteur natif, à faire relire.

> Version 2.8 (préparée le 10/12/2026, rien de soumis) : le palmarès des médailles (demande d'un utilisateur) et le correctif « Puzzles à retenter » de la séance du jour. Les textes de la 2.7 sont dans `RELEASE_NOTES-2.7.md`.

### Français

```
CHESSLAB 2.8

VOS MÉDAILLES
Une médaille gagnée reste acquise, même si votre série s'interrompt. Le nouvel écran « Médailles » montre celles que vous avez, la date de chacune, la prochaine à gagner et votre record de jours d'affilée. Il s'ouvre depuis la carte « Régularité » de Progression ou depuis la séance du jour.

SÉANCE DU JOUR
Un puzzle raté puis réussi à sa reprise ne reste plus compté parmi les puzzles à retenter : l'objectif du jour peut enfin se terminer.

MES ERREURS
Le nouveau bouton « Répéter » rejoue tout de suite tous les puzzles tirés de vos parties, autant de fois que vous voulez et dans un ordre nouveau à chaque tour. Vos révisions programmées ne changent pas.

CLAVIER
Avec un clavier, les flèches ← et → parcourent de nouveau les coups d'une partie.
```

### English

```
CHESSLAB 2.8

YOUR MEDALS
A medal you earn is yours to keep, even if your streak breaks. The new "Medals" screen shows the ones you have, the date of each, the next one to earn and your best run of days. Open it from the "Consistency" card in Progress or from the daily session.

DAILY SESSION
A puzzle you missed and then solved on its retry no longer stays counted among the puzzles to retry: the day's goal can finally be completed.

MY MISTAKES
The new "Repeat" button replays all the puzzles from your own games right away, as many times as you like and in a new order each round. Your scheduled reviews do not change.

KEYBOARD
With a keyboard, the ← and → arrows step through the moves of a game again.
```

### Español

```
CHESSLAB 2.8

TUS MEDALLAS
Una medalla ganada es tuya para siempre, aunque tu racha se interrumpa. La nueva pantalla «Medallas» muestra las que tienes, la fecha de cada una, la próxima por ganar y tu récord de días seguidos. Se abre desde la tarjeta «Constancia» de Progreso o desde la sesión diaria.

SESIÓN DIARIA
Un puzle fallado y luego resuelto en su repetición ya no sigue contando entre los puzles para reintentar: el objetivo del día por fin puede completarse.

MIS ERRORES
El nuevo botón «Repetir» vuelve a jugar enseguida todos los puzles sacados de tus partidas, tantas veces como quieras y en un orden nuevo en cada vuelta. Tus repasos programados no cambian.

TECLADO
Con un teclado, las flechas ← y → vuelven a recorrer las jugadas de una partida.
```

### Deutsch

```
CHESSLAB 2.8

DEINE MEDAILLEN
Eine verdiente Medaille bleibt dir erhalten, auch wenn deine Serie reißt. Der neue Bildschirm „Medaillen“ zeigt deine Medaillen, das Datum jeder einzelnen, die nächste und deinen Rekord an Tagen in Folge. Du öffnest ihn über die Karte „Regelmäßigkeit“ im Fortschritt oder über das Tagestraining.

TAGESTRAINING
Ein verfehltes Puzzle, das du beim erneuten Versuch löst, zählt nicht länger zu den Puzzles zum Wiederholen: Das Tagesziel lässt sich endlich abschließen.

MEINE FEHLER
Die neue Taste „Wiederholen“ spielt sofort alle Puzzles aus deinen eigenen Partien erneut, so oft du willst und in jeder Runde in neuer Reihenfolge. Deine geplanten Wiederholungen ändern sich nicht.

TASTATUR
Mit einer Tastatur blättern die Pfeiltasten ← und → wieder durch die Züge einer Partie.
```

### Italiano

```
CHESSLAB 2.8

LE TUE MEDAGLIE
Una medaglia conquistata resta tua, anche se la serie si interrompe. La nuova schermata «Medaglie» mostra quelle che hai, la data di ciascuna, la prossima da conquistare e il tuo record di giorni di fila. Si apre dalla scheda «Costanza» in Progressi o dalla sessione del giorno.

SESSIONE DEL GIORNO
Un puzzle sbagliato e poi risolto alla ripetizione non resta più contato tra i puzzle da riprovare: l'obiettivo del giorno può finalmente essere completato.

I MIEI ERRORI
Il nuovo pulsante «Ripeti» ripropone subito tutti i puzzle tratti dalle tue partite, quante volte vuoi e in un ordine nuovo a ogni giro. I ripassi programmati non cambiano.

TASTIERA
Con una tastiera, le frecce ← e → scorrono di nuovo le mosse di una partita.
```

### Português (Brasil)

```
CHESSLAB 2.8

SUAS MEDALHAS
Uma medalha conquistada continua sua, mesmo que a sequência seja interrompida. A nova tela «Medalhas» mostra as que você tem, a data de cada uma, a próxima a conquistar e o seu recorde de dias seguidos. Abre-se pelo cartão «Regularidade» de Progresso ou pela sessão do dia.

SESSÃO DO DIA
Um puzzle errado e depois resolvido na repetição já não continua contado entre os puzzles a refazer: a meta do dia pode finalmente ser concluída.

MEUS ERROS
O novo botão «Repetir» joga de novo, na hora, todos os puzzles tirados das suas partidas, quantas vezes você quiser e em uma ordem nova a cada rodada. Suas revisões programadas não mudam.

TECLADO
Com um teclado, as setas ← e → voltam a percorrer os lances de uma partida.
```

### Português (Portugal)

```
CHESSLAB 2.8

AS SUAS MEDALHAS
Uma medalha conquistada continua sua, mesmo que a sequência se interrompa. O novo ecrã «Medalhas» mostra as que tem, a data de cada uma, a próxima a conquistar e o seu recorde de dias seguidos. Abre-se pelo cartão «Regularidade» de Progresso ou pela sessão do dia.

SESSÃO DO DIA
Um puzzle errado e depois resolvido na repetição já não continua contado entre os puzzles a refazer: a meta do dia pode finalmente ser concluída.

OS MEUS ERROS
O novo botão «Repetir» volta a jogar de imediato todos os puzzles tirados das suas partidas, quantas vezes quiser e numa ordem nova em cada volta. As suas revisões programadas não mudam.

TECLADO
Com um teclado, as setas ← e → voltam a percorrer os lances de uma partida.
```

### العربية

```
ChessLab 2.8

ميدالياتك
الميدالية التي تحصل عليها تبقى لك حتى لو انقطعت سلسلتك. تعرض شاشة «الميداليات» الجديدة ما حصلت عليه وتاريخ كل ميدالية والميدالية التالية ورقمك القياسي من الأيام المتتالية. تُفتح من بطاقة «الانتظام» في التقدم أو من جلسة اليوم.

جلسة اليوم
اللغز الفائت الذي تحله عند إعادته لم يعد يُحتسب ضمن ألغاز إعادة المحاولة: صار بالإمكان إتمام هدف اليوم.

أخطائي
زر «كرّر» الجديد يعيد فورًا كل الألغاز المأخوذة من مبارياتك، بقدر ما تشاء وبترتيب جديد في كل جولة. مراجعاتك المجدولة لا تتغير.

لوحة المفاتيح
مع لوحة مفاتيح، يعود السهمان ← و → إلى التنقل بين نقلات المباراة.
```
