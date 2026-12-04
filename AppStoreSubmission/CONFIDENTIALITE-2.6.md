# Confidentialité — réponses à donner pour la 2.6 (import en ligne)

Préparé le 04/12/2026. **Rien n'a été saisi** dans App Store Connect ni dans Play Console : ce sont des formulaires que
Thierry remplit lui-même, et la dernière décision lui revient.

## Les faits (vérifiés dans le code)
- Le développeur ne reçoit rien et n'a aucun serveur, aucun SDK d'analytique, de publicité ou de suivi.
- Une seule fonction ouvre une connexion, sur un geste explicite (« Chercher mes parties ») : l'import de SES parties depuis
  `lichess.org` ou `api.chess.com`, en HTTPS. Part : le pseudo tapé + les filtres choisis (période, cadences, couleur,
  adversaire éventuel). Rien d'autre (ni identifiant d'appareil, ni mot de passe, aucun compte).
  Android : `analysis/OnlineGames.kt` est le SEUL fichier qui ouvre une connexion ; le manifeste déclare `INTERNET` une fois.
- iCloud (iOS seulement) : désactivé par défaut, espace privé de l'utilisateur, inchangé.

## Apple — étiquette « App Privacy »
Réponse actuelle : **« Données non collectées »**. Recommandation : la **garder**, parce que le développeur ne reçoit
jamais le pseudo ; l'échange est direct entre l'appareil et Lichess / Chess.com, que l'utilisateur a choisi.
- `PrivacyInfo.xcprivacy` : `NSPrivacyCollectedDataTypes` reste vide, `NSPrivacyTracking` reste `false`. Pas de domaine de suivi.
- **Point à trancher par Thierry** : la définition d'Apple de « collecter » vise aussi les données envoyées à un partenaire
  tiers. Si l'on veut la lecture la plus prudente, déclarer : *Identifiants → ID utilisateur* (le pseudo), **non lié à
  l'identité, non utilisé pour le suivi, finalité « Fonctionnalités de l'app »**. Je ne peux pas trancher à la place de
  Thierry ni de la relecture Apple ; les deux réponses sont défendables, la seconde est la moins risquée en cas de doute.
- Notes de revue : le paragraphe de `METADATA.md` (section App Review Notes) décrit déjà l'import et dit qu'il est explicite.

## Google Play — « Sécurité des données »
- Réponse prudente (déjà notée dans `android/PUBLIER.md`) : **« Collecte de données : non »** (le développeur ne reçoit rien).
- Si la console demande de déclarer le transfert : *Informations personnelles → ID utilisateur* (le pseudo), **partagé
  avec un tiers choisi par l'utilisateur**, finalité « Fonctionnalités de l'app », **facultatif**, **chiffré en transit**,
  suppression : non applicable (rien n'est conservé de notre côté).
- À valider dans la console **avant** de publier une version qui contient l'import (la 2.6).
- Rappel : Play affiche la permission `INTERNET` ; la fiche et la politique de confidentialité en disent la raison.

## Politique de confidentialité publique
`docs/privacy-policy.html` (français et anglais) est mise à jour dans le dépôt : section « Ce qui peut sortir (2) », phrase
d'ouverture corrigée, six langues, permission `INTERNET` expliquée. **À ne publier (pousser `docs/`) qu'avec la 2.6** : avant,
elle décrirait une fonction que les versions en vente (iOS 2.5, Android 2.5) n'ont pas.
