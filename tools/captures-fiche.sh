#!/bin/zsh
# Captures de la fiche App Store (2.0) par `simctl` : l'app s'ouvre sur l'écran voulu (`-openRoute`, Debug),
# on attend, on photographie. Usage : tools/captures-fiche.sh <udid> <iphone|ipad|duo> <fr|en|es|de|it|pt|ar> <dossier de sortie>
# Le build Debug doit être installé sur le simulateur (voir CAPTURES dans AppStoreSubmission/README.md).
set -eu
UDID=$1 KIND=$2 LANG_=$3 OUT=$4
BUNDLE=com.chesslab.ChessLab
case $LANG_ in fr) LOCALE=fr_FR;; es) LOCALE=es_ES;; de) LOCALE=de_DE;; it) LOCALE=it_IT;; pt) LOCALE=pt_BR;; ar) LOCALE=ar_SA;; *) LOCALE=en_US;; esac
mkdir -p "$OUT"

shoot() { # nom route attente [args...]
  local name=$1 route=$2 wait=$3; shift 3
  [[ -n ${ONLY:-} && $name != *$ONLY* ]] && return 0   # ONLY=07 ne refait que la septième
  xcrun simctl terminate "$UDID" $BUNDLE >/dev/null 2>&1 || true
  local -a launch=(-resetPlaySettings -discoveryTourSeen -AppleLanguages "($LANG_)" -AppleLocale $LOCALE)
  # Es/de/it : la notation des coups suit la langue ; sans cet argument, un réglage resté dans le simulateur l'emporte.
  case $LANG_ in es) launch+=(-settings.pieceNotation spanish);; de) launch+=(-settings.pieceNotation german);; it) launch+=(-settings.pieceNotation italian);; pt) launch+=(-settings.pieceNotation portuguese);; esac
  [[ -n $route ]] && launch+=(-openRoute $route)   # un tableau : zsh ne découpe pas une variable non quotée
  xcrun simctl launch "$UDID" $BUNDLE "${launch[@]}" "$@" >/dev/null
  sleep "$wait"
  local -a display=()
  [[ -n ${DISPLAY_ID:-} ]] && display=(--display "$DISPLAY_ID")   # Duo ouvert : l'écran intérieur se nomme par son UUID
  xcrun simctl io "$UDID" screenshot "${display[@]}" --type=png "$OUT/$name.png" >/dev/null 2>&1
  echo "  $name"
}

shoot 01-seance        ""             20
shoot 02-coach         analysisCoach  100 -analysisPly 10
shoot 03-puzzles-offre  puzzleOffer   6   puzzleOffer
shoot 04-adversaires   newGame        6
shoot 05-coup-de-maitre guessImmortal 45   # 2.5 : remplace 05-puzzles-ecran (rangée dans reserve/)
shoot 06-ouvertures    openings       6
shoot 07-lecteur       endgameReader  9
shoot 08-puzzle-cote   puzzleSession  8
shoot 09-finales       endgames       6
shoot 10-variantes     variants       6
