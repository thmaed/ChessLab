#!/usr/bin/env python3
"""Cohérence INTERNE du vocabulaire : compte, par langue, les variantes d'un même concept (catalogue iOS + cours d'ouvertures).

    python3 tools/i18n/verifier_coherence.py

Un concept rendu de deux façons dans la même langue (ex. « lance » et « jogada ») est un signal : ce n'est pas toujours une
faute (genre, contexte), mais le glossaire (GLOSSAIRE.md) doit trancher. Les chiffres sont des occurrences de mots entiers.
"""
import glob, json, re
from pathlib import Path

R = Path(__file__).resolve().parents[2]
CONCEPTS = {
    "pt": {"coup": ["lance", "lances", "jogada", "jogadas", "movimento", "movimentos"], "partie": ["partida", "partidas", "jogo", "jogos"],
           "échec": ["xeque", "xeques", "cheque"], "mat": ["xeque-mate", "mate", "mates"], "pat": ["afogamento", "rei afogado"],
           "puzzle": ["puzzle", "puzzles", "problema", "problemas", "quebra-cabeça", "quebra-cabeças", "exercício"],
           "nulle": ["empate", "empates", "igualdade", "remis"], "plateau": ["tabuleiro", "tabuleiros"],
           "abandon": ["abandonar", "abandono", "desistir", "desistência"], "case": ["casa", "casas", "quadrado"],
           "pièce": ["peça", "peças"], "ouverture": ["abertura", "aberturas"], "finale": ["final", "finais", "finalização"]},
    "es": {"coup": ["jugada", "jugadas", "movimiento", "movimientos"], "partie": ["partida", "partidas", "juego"],
           "échec": ["jaque", "jaques"], "mat": ["jaque mate", "mate", "mates"], "puzzle": ["puzle", "puzles", "problema", "problemas", "ejercicio", "ejercicios"],
           "nulle": ["tablas", "empate", "empates"], "abandon": ["abandonar", "abandono", "rendirse", "rendirte"],
           "plateau": ["tablero", "tableros"], "case": ["casilla", "casillas", "escaque"]},
    "de": {"coup": ["zug", "züge", "zügen", "spielzug"], "partie": ["partie", "partien", "spiel", "spiele"], "puzzle": ["puzzle", "puzzles", "aufgabe", "aufgaben"],
           "nulle": ["remis", "unentschieden"], "plateau": ["brett", "schachbrett"], "case": ["feld", "felder"],
           "abandon": ["aufgabe", "aufgeben", "aufgegeben"]},
    "it": {"coup": ["mossa", "mosse", "giocata", "giocate"], "partie": ["partita", "partite", "gioco"], "puzzle": ["puzzle", "problema", "problemi", "esercizio", "esercizi"],
           "nulle": ["patta", "pari", "parità", "pareggio"], "plateau": ["scacchiera", "tavola"], "case": ["casa", "case", "casella", "caselle"],
           "abandon": ["abbandono", "abbandonare", "abbandona", "rinuncia"]},
}
KEY = {"pt": "pt", "es": "es", "de": "de", "it": "it"}


def textos(lang):
    cat = json.loads((R / "ChessLab/Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]
    for v in cat.values():
        t = v.get("localizations", {}).get(KEY[lang], {}).get("stringUnit", {}).get("value", "")
        if t: yield t
    def walk(o):
        if isinstance(o, dict):
            if isinstance(o.get(lang), str) and "en" in o: yield o[lang]
            else:
                for x in o.values(): yield from walk(x)
        elif isinstance(o, list):
            for x in o: yield from walk(x)
    for f in glob.glob(str(R / "ChessLab/Resources/openings/*.json")):
        yield from walk(json.loads(Path(f).read_text(encoding="utf-8")))


for lang, concepts in CONCEPTS.items():
    corpus = " ".join(textos(lang)).lower()
    print(f"\n=== {lang}")
    for concept, mots in concepts.items():
        n = {m: len(re.findall(r"(?<![\w-])" + re.escape(m) + r"(?![\w-])", corpus)) for m in mots}
        n = {m: c for m, c in n.items() if c}
        if len(n) > 1 or any(c == 0 for c in n.values()):
            print(f"  {concept:10} {n}")
