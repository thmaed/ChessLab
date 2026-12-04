#!/usr/bin/env python3
"""Deuxième passe de la conversion pt-BR → pt-PT : LanguageTool (serveur LOCAL) corrige ce que les règles ne savent pas faire
(place des pronoms : « ela se move » → « ela move-se » ; « aceito » → « aceite » ; « em um » → « num »…).

Seules les règles de la liste blanche sont appliquées, avec leur PREMIÈRE suggestion ; le reste est signalé, jamais appliqué.
    brew install languagetool ; /opt/homebrew/opt/languagetool/bin/languagetool-server --port 8081 &
"""
import json, re, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor

SAFE = ("VERBO_HIFENIZADOR", "COLOCACAO_PRONOMINAL", "ACEITO_ACEITE", "PT_PT_SIMPLE_REPLACE", "PT_AGREEMENT_REPLACE",
        "MORFOLOGIK_RULE_PT_PT_DIALECT", "ORDINAL_ABREVIATION", "CONTRAÇÃO_EM_UM_NUM", "PRECISAR_DE_PT_PT", "PT_ARCHAISMS_REPLACE",
        "POSSESSIVE_WITHOUT_ARTICLE", "NUMBER_ABREVIATION", "PERCENT_WITHOUT_SPACE")
IGNORE = ("WHITESPACE_RULE,UPPERCASE_SENTENCE_START,SENTENCE_WHITESPACE,COMMA_PARENTHESIS_WHITESPACE,EN_QUOTES,DOUBLE_PUNCTUATION,"
          "PUNTUACAO_FINAL,FINAL_STOPS,PT_QUOTES,DASH_RULE,UNPAIRED_BRACKETS,TYPOGRAPHY,CAPITALIZATION")


def _masked(text):
    """Les emplacements et le balisage deviennent des mots neutres pour LanguageTool, puis reviennent à l'identique."""
    saved = []

    def sub(m):
        saved.append(m.group(0))
        return "Xzq" + str(len(saved) - 1) + "x"

    masked = re.sub(r"%\d*\$?[-+#0]*\d*(?:\.\d+)?(?:ll|l)?[@dsfuxXc]|%%|\\n|\n|\*\*", sub, text)
    return masked, saved


def _unmask(text, saved):
    return re.sub(r"Xzq(\d+)x", lambda m: saved[int(m.group(1))], text)


def check(text, port=8081):
    data = urllib.parse.urlencode({"language": "pt-PT", "text": text, "disabledRules": IGNORE}).encode()
    with urllib.request.urlopen(f"http://localhost:{port}/v2/check", data, timeout=120) as r:
        return json.load(r)["matches"]


def fix(text):
    """(texte corrigé, [remarques non appliquées])."""
    masked, saved = _masked(text)
    for _ in range(3):   # une correction peut en faire apparaître une autre
        applied = False
        matches = [m for m in check(masked) if m["replacements"] and m["rule"]["id"].startswith(SAFE)]
        for m in sorted(matches, key=lambda m: -m["offset"]):
            rep = m["replacements"][0]["value"]
            masked = masked[:m["offset"]] + rep + masked[m["offset"] + m["length"]:]
            applied = True
            break   # les décalages changent : on recommence après chaque correction
        if not applied: break
    todo = [(m["rule"]["id"], masked[m["offset"]:m["offset"] + m["length"]]) for m in check(masked) if not m["rule"]["id"].startswith(SAFE)]
    return _unmask(masked, saved), todo


def fix_many(texts, workers=6):
    with ThreadPoolExecutor(workers) as ex:
        return list(ex.map(fix, texts))
