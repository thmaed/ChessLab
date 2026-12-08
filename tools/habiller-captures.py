#!/usr/bin/env python3
"""Habille les captures brutes de la fiche App Store : un titre court en tête, l'écran dessous.

Bonnes pratiques d'Apple (asset-best-practices) : les trois premières captures sont celles des résultats de
recherche, on ouvre donc sur ce qui compte ; une courte phrase qui souligne l'écran sans le décrire ; texte
localisé ; élément principal au centre, dans la zone sûre.

    tools/habiller-captures.py <dossier brut> <dossier sortie> <fr|en|es|de|it|pt|ar> <largeur> <hauteur>
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter

CAPTIONS = {
    "fr": {
        "01-seance": "Votre séance du jour",
        "02-coach": "Ce que jouent les joueurs de votre niveau",
        "03-puzzles-offre": "Vos erreurs deviennent des puzzles",
        "04-adversaires": "Neuf adversaires qui jouent comme des humains",
        "05-partie": "Une vraie partie, analysée en direct",
        "05-puzzles-ecran": "Vos puzzles, vos collections",
        "05-coup-de-maitre": "Devinez les coups des maîtres",
        "06-ouvertures": "58 ouvertures illustrées",
        "07-lecteur": "Chaque coup est expliqué",
        "08-puzzle-cote": "Plus de 130 000 puzzles",
        "09-finales": "78 finales prouvées",
        "10-variantes": "Douze variantes",
    },
    "en": {
        "01-seance": "Your daily session",
        "02-coach": "What players at your level play",
        "03-puzzles-offre": "Your mistakes become puzzles",
        "04-adversaires": "Nine opponents that play like humans",
        "05-partie": "A real game, analysed live",
        "05-puzzles-ecran": "Your puzzles, your collections",
        "05-coup-de-maitre": "Guess the masters' moves",
        "06-ouvertures": "58 illustrated openings",
        "07-lecteur": "Every move explained",
        "08-puzzle-cote": "130,000+ puzzles",
        "09-finales": "78 proven endgames",
        "10-variantes": "Twelve variants",
    },
    "pt": {   # un seul jeu pour pt-BR et pt-PT : légendes neutres (pas de « tela / ecrã », pas de « seus / os seus »)
        "01-seance": "Sessão do dia",
        "02-coach": "O que jogam os jogadores do seu nível",
        "03-puzzles-offre": "Erros que viram puzzles",
        "04-adversaires": "Nove adversários que jogam como humanos",
        "05-partie": "Partidas analisadas lance a lance",
        "05-puzzles-ecran": "Puzzles e coleções",
        "05-coup-de-maitre": "Adivinhe os lances dos mestres",
        "06-ouvertures": "58 aberturas ilustradas",
        "07-lecteur": "Cada lance explicado",
        "08-puzzle-cote": "Mais de 130 mil puzzles",
        "09-finales": "78 finais comprovados",
        "10-variantes": "Doze variantes",
    },
    "es": {
        "01-seance": "Tu sesión del día",
        "02-coach": "Lo que juegan los jugadores de tu nivel",
        "03-puzzles-offre": "Tus errores se convierten en puzles",
        "04-adversaires": "Nueve rivales que juegan como humanos",
        "05-partie": "Una partida de verdad, analizada en directo",
        "05-puzzles-ecran": "Tus puzles, tus colecciones",
        "05-coup-de-maitre": "Adivina las jugadas de los maestros",
        "06-ouvertures": "58 aperturas ilustradas",
        "07-lecteur": "Cada jugada, explicada",
        "08-puzzle-cote": "Más de 130 000 puzles",
        "09-finales": "78 finales demostrados",
        "10-variantes": "Doce variantes",
    },
    "de": {
        "01-seance": "Dein Tagestraining",
        "02-coach": "Was Spieler deiner Stufe spielen",
        "03-puzzles-offre": "Aus deinen Fehlern werden Puzzles",
        "04-adversaires": "Neun Gegner, die wie Menschen spielen",
        "05-partie": "Eine echte Partie, live analysiert",
        "05-puzzles-ecran": "Deine Puzzles, deine Sammlungen",
        "05-coup-de-maitre": "Errate die Züge der Meister",
        "06-ouvertures": "58 illustrierte Eröffnungen",
        "07-lecteur": "Jeder Zug wird erklärt",
        "08-puzzle-cote": "Über 130 000 Puzzles",
        "09-finales": "78 bewiesene Endspiele",
        "10-variantes": "Zwölf Varianten",
    },
    "it": {
        "01-seance": "La tua sessione del giorno",
        "02-coach": "Cosa giocano i giocatori del tuo livello",
        "03-puzzles-offre": "I tuoi errori diventano puzzle",
        "04-adversaires": "Nove avversari che giocano come umani",
        "05-partie": "Una vera partita, analizzata dal vivo",
        "05-puzzles-ecran": "I tuoi puzzle, le tue raccolte",
        "05-coup-de-maitre": "Indovina le mosse dei maestri",
        "06-ouvertures": "58 aperture illustrate",
        "07-lecteur": "Ogni mossa è spiegata",
        "08-puzzle-cote": "Oltre 130 000 puzzle",
        "09-finales": "78 finali dimostrati",
        "10-variantes": "Dodici varianti",
    },
}
CAPTIONS["ar"] = {   # arabe (06/12/2026) : à relire par un natif ; la mise en forme passe par arabic-reshaper + python-bidi
    "01-seance": "جلسة يومك",
    "02-coach": "ما يلعبه اللاعبون من مستواك",
    "03-puzzles-offre": "تتحول أخطاؤك إلى ألغاز",
    "04-adversaires": "تسعة خصوم يلعبون مثل البشر",
    "05-partie": "مباراة حقيقية، تُحلَّل مباشرة",
    "05-puzzles-ecran": "ألغازك ومجموعاتك",
    "05-coup-de-maitre": "خمّن نقلات الأساتذة",
    "06-ouvertures": "58 افتتاحية مصوَّرة",
    "07-lecteur": "كل نقلة مشروحة",
    "08-puzzle-cote": "أكثر من 130 000 لغز",
    "09-finales": "78 نهاية مثبتة",
    "10-variantes": "اثنا عشر نمطًا",
}
ARABIC = False


def shaped(text):
    """Le texte tel qu'il se DESSINE : en arabe, lettres liées (reshape) puis ordre visuel (bidi) — Pillow sans libraqm
    ne sait faire ni l'un ni l'autre."""
    if not ARABIC:
        return text
    import arabic_reshaper
    from bidi.algorithm import get_display
    return get_display(arabic_reshaper.reshape(text))


TOP, BOTTOM = (14, 18, 34), (30, 40, 74)   # le fond sombre de l'app, légèrement bleuté


def font(size):
    if ARABIC:
        # Geeza Pro n'a PAS les chiffres occidentaux (carrés « □□ » dans les titres « 78 نهاية », constatés le 08/12/2026) : les chiffres et
        # le latin sont dessinés avec Avenir Next, sur la même ligne de base. D'où un couple (arabe, latin).
        return (ImageFont.truetype("/System/Library/Fonts/GeezaPro.ttc", size, index=1),  # Geeza Pro Bold
                ImageFont.truetype("/System/Library/Fonts/Avenir Next.ttc", size, index=2))
    return ImageFont.truetype("/System/Library/Fonts/Avenir Next.ttc", size, index=2)  # Demi Bold


def _runs(visual):
    """Découpe en tronçons (latin?, texte) : latin = ASCII non blanc (chiffres, lettres), le reste va à la police arabe."""
    out = []
    for ch in visual:
        lat = ch.isascii() and not ch.isspace()
        if out and out[-1][0] == lat:
            out[-1][1] += ch
        else:
            out.append([lat, ch])
    return out


def tlen(draw, visual, fnt):
    if not isinstance(fnt, tuple):
        return draw.textlength(visual, font=fnt)
    return sum(draw.textlength(t, font=fnt[1 if lat else 0]) for lat, t in _runs(visual))


def put(draw, cx, top, visual, fnt, fill):
    """Une ligne centrée en cx, dont le haut est `top` (comme l'ancre « ma »)."""
    if not isinstance(fnt, tuple):
        draw.text((cx, top), visual, font=fnt, fill=fill, anchor="ma")
        return
    base = top + fnt[0].getmetrics()[0]
    x = cx - tlen(draw, visual, fnt) / 2
    for lat, t in _runs(visual):
        f = fnt[1 if lat else 0]
        draw.text((x, base), t, font=f, fill=fill, anchor="ls")
        x += draw.textlength(t, font=f)


def wrap(draw, text, fnt, width):
    lines, line = [], ""
    for word in text.split():
        trial = (line + " " + word).strip()
        if tlen(draw, shaped(trial), fnt) <= width or not line:
            line = trial
        else:
            lines.append(line)
            line = word
    lines.append(line)
    return lines


def compose(src, dst, caption, W, H):
    shot = Image.open(src).convert("RGB")
    canvas = Image.new("RGB", (W, H))
    px = canvas.load()
    for y in range(H):
        t = y / (H - 1)
        row = tuple(int(TOP[i] + (BOTTOM[i] - TOP[i]) * t) for i in range(3))
        for x in range(W):
            px[x, y] = row
    d = ImageDraw.Draw(canvas)
    margin = int(W * 0.07)
    size = int(W * 0.074)
    fnt = font(size)
    lines = wrap(d, caption, fnt, W - 2 * margin)
    while len(lines) > 3 or max(tlen(d, shaped(l), fnt) for l in lines) > W - 2 * margin:
        size = int(size * 0.92); fnt = font(size); lines = wrap(d, caption, fnt, W - 2 * margin)
    lead = int(size * 1.18)
    band = int(H * 0.035) + lead * 3                      # hauteur réservée, 3 lignes au plus
    y = int(H * 0.035) + (3 - len(lines)) * lead // 2     # centré dans la bande
    for l in lines:
        put(d, W / 2, y, shaped(l), fnt, (255, 255, 255))
        y += lead
    # L'écran, à 86 % de la largeur, sous le titre, rogné par le bas du cadre.
    sw = int(W * 0.86)
    sh = int(shot.height * sw / shot.width)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    top = band + int(H * 0.025)
    visible = H - top
    shot = shot.crop((0, 0, sw, min(sh, visible)))
    mask = Image.new("L", shot.size, 0)
    r = int(sw * 0.055)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, shot.width - 1, shot.height + r), radius=r, fill=255)
    x = (W - sw) // 2
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((x, top, x + sw, H + r), radius=r, fill=(0, 0, 0, 150))
    canvas = Image.alpha_composite(canvas.convert("RGBA"), shadow.filter(ImageFilter.GaussianBlur(18))).convert("RGB")
    canvas.paste(shot, (x, top), mask)
    canvas.save(dst, "PNG")


if __name__ == "__main__":
    raw, out, lang, W, H = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3], int(sys.argv[4]), int(sys.argv[5])
    ARABIC = lang == "ar"
    out.mkdir(parents=True, exist_ok=True)
    for f in sorted(raw.glob("*.png")):
        caption = CAPTIONS[lang].get(f.stem)
        if caption:
            compose(f, out / f.name, caption, W, H)
            print("  ", f.name)
