#!/bin/zsh
# Enregistre le parcours d'un aperçu iPhone Duo : l'app se rouvre sur chaque écran (`-openRoute`, Debug) pendant
# que `simctl` filme l'écran voulu. Écrit la prise brute et un fichier .marques (écran, seconde de lancement,
# attente) pour découper les fenêtres stables avec tools/appstore-preview/make_preview.swift.
# Usage : tools/video-duo.sh <udid> <uuid de l'écran> <fr|en|es|de|it|pt> <prise.mov>
set -eu
UDID=$1 DISPLAY_ID=$2 LANG_=$3 OUT=$4
BUNDLE=com.chesslab.ChessLab
case $LANG_ in fr) LOCALE=fr_FR;; es) LOCALE=es_ES;; de) LOCALE=de_DE;; it) LOCALE=it_IT;; pt) LOCALE=pt_BR;; *) LOCALE=en_US;; esac
: > "$OUT.marques"
xcrun simctl terminate "$UDID" $BUNDLE >/dev/null 2>&1 || true
xcrun simctl io "$UDID" recordVideo --codec=h264 --force --display "$DISPLAY_ID" "$OUT" >/dev/null 2>&1 &
REC=$!
sleep 3
T0=$(python3 -c 'import time;print(time.time())')
scene() { # nom route attente [args...]
  local name=$1 route=$2 wait=$3; shift 3
  local -a launch=(-resetPlaySettings -discoveryTourSeen -AppleLanguages "($LANG_)" -AppleLocale $LOCALE)
  # Es/de/it : la notation des coups suit la langue ; sans cet argument, un réglage resté dans le simulateur l'emporte.
  case $LANG_ in es) launch+=(-settings.pieceNotation spanish);; de) launch+=(-settings.pieceNotation german);; it) launch+=(-settings.pieceNotation italian);; pt) launch+=(-settings.pieceNotation portuguese);; esac
  [[ -n $route ]] && launch+=(-openRoute $route)
  xcrun simctl terminate "$UDID" $BUNDLE >/dev/null 2>&1 || true
  xcrun simctl launch "$UDID" $BUNDLE "${launch[@]}" "$@" >/dev/null
  python3 -c "import time;print('$name', round(time.time()-$T0,2), $wait)" >> "$OUT.marques"
  sleep "$wait"
}
# Attentes allongées le 04/12/2026 : sur un simulateur Duo l'app met 2 à 6 s à afficher chaque écran (16 s pour l'accueil,
# qui charge le plus) ; avec 7 s, la fenêtre stable ne durait qu'une seconde.
scene seance        ""             16
scene puzzles       puzzles        12
scene puzzle        puzzleSession  12
scene coach         analysisCoach  14 -analysisPly 10
scene ouvertures    openings       12
scene lecteur       endgameReader  12
scene variantes     variants       12
kill -INT $REC 2>/dev/null || true
wait $REC 2>/dev/null || true
echo "prise : $OUT"; cat "$OUT.marques"
