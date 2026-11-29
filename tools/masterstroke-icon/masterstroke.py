"""L'icône de « Coup de maître » : le cavalier cburnett (pièces de l'app) entre deux branches de laurier.

Lancer : `python masterstroke.py` (shapely requis : `pip install shapely`, dans un venv à part).
Sortie : un seul tracé (contours extérieurs dans un sens, trous dans l'autre : remplissage nonzero) dans une grille
24 × 24, y vers le bas. Le même tracé sert à Android (ImageVector) et au symbole personnalisé d'iOS.
"""
import math
import os
import re
import sys

from shapely import affinity
from shapely.geometry import LineString, Point, Polygon
from shapely.geometry.polygon import orient
from shapely.ops import unary_union

# --- Le cavalier cburnett (grille 45), tracés de piece_bN.imageset/bN.svg -------------------------------------------
BODY = "M 22,10 C 32.5,11 38.5,18 38,39 L 15,39 C 15,30 25,32.5 23,18"
HEAD = ("M 24,18 C 24.38,20.91 18.45,25.37 16,27 C 13,29 13.18,31.34 11,31 C 9.958,30.06 12.41,27.96 11,28 "
        "C 10,28 11.19,29.23 10,30 C 9,30 5.997,31 6,26 C 6,24 12,14 12,14 C 12,14 13.89,12.1 14,10.5 "
        "C 13.27,9.506 13.5,8.5 13.5,7.5 C 14.5,6.5 16.5,10 16.5,10 L 18.5,10 C 18.5,10 19.28,8.008 21,7 C 22,7 22,10 22,10")
MANE = ("M 24.55,10.4 L 24.1,11.85 L 24.6,12 C 27.75,13 30.25,14.49 32.5,18.75 C 34.75,23.01 35.75,29.06 35.25,39 "
        "L 35.2,39.5 L 37.45,39.5 L 37.5,39 C 38,28.94 36.62,22.15 34.25,17.66 C 31.88,13.17 28.46,11.02 25.06,10.5 L 24.55,10.4 z")


def flatten(d, steps=24):
    tokens = re.findall(r"[MLCz]|-?\d*\.?\d+", d)
    points, i, cmd, cur = [], 0, None, (0.0, 0.0)
    while i < len(tokens):
        if tokens[i] in "MLCz":
            cmd = tokens[i]
            i += 1
            if cmd == "z":
                continue
        if cmd in "ML":
            cur = (float(tokens[i]), float(tokens[i + 1]))
            points.append(cur)
            i += 2
        elif cmd == "C":
            c1 = (float(tokens[i]), float(tokens[i + 1]))
            c2 = (float(tokens[i + 2]), float(tokens[i + 3]))
            end = (float(tokens[i + 4]), float(tokens[i + 5]))
            for k in range(1, steps + 1):
                t = k / steps
                a, b, c, e = (1 - t) ** 3, 3 * (1 - t) ** 2 * t, 3 * (1 - t) * t * t, t ** 3
                points.append((a * cur[0] + b * c1[0] + c * c2[0] + e * end[0],
                               a * cur[1] + b * c1[1] + c * c2[1] + e * end[1]))
            cur = end
            i += 6
    return Polygon(points).buffer(0)


def knight():
    silhouette = unary_union([flatten(BODY), flatten(HEAD)]).buffer(0.75)  # le trait de 1,5 du dessin d'origine
    nostril = Point(9, 25.5).buffer(1.25)
    eye = affinity.rotate(affinity.scale(Point(14.5, 15.5).buffer(1), 1.25, 2.25), 30, origin=(14.5, 15.5))
    return silhouette.difference(unary_union([nostril, eye, flatten(MANE)]))


# --- Le laurier ------------------------------------------------------------------------------------------------------
CENTER, RADIUS = (12.0, 12.4), 9.4


def on_arc(theta):
    return (CENTER[0] + RADIUS * math.cos(math.radians(theta)), CENTER[1] + RADIUS * math.sin(math.radians(theta)))


def leaf(base, angle, length, width):
    """Une feuille en amande, de sa base vers `angle` (degrés, y vers le bas)."""
    a = Point(0, 0).buffer(1, 64)
    shape = affinity.scale(a, length / 2, width / 2)
    # Pointue aux deux bouts : intersection de deux disques décalés.
    r = (length ** 2 / 4 + width ** 2 / 4) / width
    lens = Point(0, width / 2 - r).buffer(r, 128).intersection(Point(0, -(width / 2 - r)).buffer(r, 128))
    lens = affinity.rotate(lens, 90, origin=(0, 0))
    shape = lens
    shape = affinity.translate(shape, length / 2, 0)
    shape = affinity.rotate(shape, angle, origin=(0, 0))
    return affinity.translate(shape, *base)


def branch(start, end):
    """Une branche du bas (start) vers le haut (end), angles sur l'arc ; le côté extérieur s'éloigne du centre."""
    sign = 1 if end > start else -1
    stem = LineString([on_arc(start + (end - start) * k / 60) for k in range(61)]).buffer(0.42, cap_style=1)
    parts = [stem]
    nodes = 5
    for n in range(nodes):
        t = 0.10 + 0.80 * n / (nodes - 1)
        theta = start + (end - start) * t
        base = on_arc(theta)
        tangent = theta + 90 * sign  # direction de la pointe
        size = 1.0 - 0.30 * t
        # Feuille extérieure, et feuille intérieure décalée.
        parts.append(leaf(base, tangent - 30 * sign, 4.6 * size, 2.5 * size))
        inner = on_arc(theta + (end - start) * 0.09)
        parts.append(leaf(inner, tangent + 34 * sign, 3.9 * size, 2.15 * size))
    tip = on_arc(end)
    parts.append(leaf(tip, end + 90 * sign, 3.2, 1.8))
    return unary_union(parts)


def build():
    k = knight()
    minx, miny, maxx, maxy = k.bounds
    height = 13.2
    scale = height / (maxy - miny)
    k = affinity.scale(k, scale, scale, origin=(0, 0))
    minx, miny, maxx, maxy = k.bounds
    k = affinity.translate(k, 12.3 - (minx + maxx) / 2, 4.6 - miny)
    left = branch(104, 226)
    right = affinity.scale(left, -1, 1, origin=(12, 0))
    laurel = unary_union([left, right]).difference(k.buffer(0.75))
    shape = unary_union([k, laurel]).simplify(0.015)
    return shape


def path_data(shape, fmt="{:.2f}"):
    polygons = [shape] if shape.geom_type == "Polygon" else list(shape.geoms)
    out = []
    for poly in polygons:
        poly = orient(poly, 1.0)  # extérieur et trous en sens opposés : nonzero suffit
        for ring in [poly.exterior, *poly.interiors]:
            coords = list(ring.coords)[:-1]
            out.append("M" + " L".join(f"{fmt.format(x)} {fmt.format(y)}" for x, y in coords) + " Z")
    return " ".join(out)


# --- Les sorties -------------------------------------------------------------------------------------------------------
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SYMBOLSET = os.path.join(ROOT, "ChessLab", "Assets.xcassets", "masterstroke.symbolset")
KOTLIN = os.path.join(ROOT, "android", "app", "src", "main", "java", "com", "chesslab", "ui", "MasterstrokeIcon.kt")

# Symbole personnalisé d'iOS (gabarit v3, variante Regular-M seule) : 24 unités → 149 (à 92, il paraissait deux fois
# plus petit que les symboles SF voisins sur la tuile ; 124, puis deux fois +20 % à la demande de l'utilisateur), centré sur la
# mi-hauteur de capitale.
SYMBOL_SCALE, SYMBOL_WIDTH, BASELINE, LEFT = 179 / 24, 179, 1126, 1391.3


def symbol_svg(shape):
    minx, miny, maxx, maxy = shape.bounds
    dy = -35.2 - (miny + maxy) / 2 * SYMBOL_SCALE
    moved = affinity.affine_transform(shape, [SYMBOL_SCALE, 0, 0, SYMBOL_SCALE, 0, dy])
    d = path_data(moved, "{:.3f}")
    line = 'style="fill:none;stroke:#27AAE1;opacity:1;stroke-width:0.5;" x1="263" x2="3036"'
    margin = 'style="fill:none;stroke:#00AEEF;stroke-width:0.5;opacity:1.0;" y1="1030.79" y2="1150.12"'
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">
<!-- Généré par tools/masterstroke-icon/masterstroke.py : le cavalier cburnett (CC BY-SA 3.0) entre deux lauriers. -->
<svg version="1.1" xmlns="http://www.w3.org/2000/svg" width="3300" height="2200">
 <g id="Notes">
  <rect height="2200" id="artboard" style="fill:white;opacity:1" width="3300" x="0" y="0"/>
  <text id="template-version" style="stroke:none;fill:black;font-family:sans-serif;font-size:13;" transform="matrix(1 0 0 1 3036 1933)">Template v.3.0</text>
 </g>
 <g id="Guides">
  <line id="Baseline-S" {line} y1="696" y2="696"/>
  <line id="Capline-S" {line} y1="625.541" y2="625.541"/>
  <line id="Baseline-M" {line} y1="1126" y2="1126"/>
  <line id="Capline-M" {line} y1="1055.54" y2="1055.54"/>
  <line id="Baseline-L" {line} y1="1556" y2="1556"/>
  <line id="Capline-L" {line} y1="1485.54" y2="1485.54"/>
  <line id="left-margin-Regular-M" {margin} x1="{LEFT}" x2="{LEFT}"/>
  <line id="right-margin-Regular-M" {margin} x1="{LEFT + SYMBOL_WIDTH}" x2="{LEFT + SYMBOL_WIDTH}"/>
 </g>
 <g id="Symbols">
  <g id="Regular-M" transform="matrix(1 0 0 1 {LEFT} {BASELINE})">
   <path d="{d}"/>
  </g>
 </g>
</svg>
"""


def kotlin(shape):
    d = path_data(shape)
    chunks = [d[i:i + 110] for i in range(0, len(d), 110)]
    body = " +\n".join(f'        "{c}"' for c in chunks)
    return f"""package com.chesslab.ui

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.unit.dp

/**
 * L'icône de « Coup de maître » (29/11/2026) : le cavalier cburnett des pièces de l'app (CC BY-SA 3.0, crédité dans
 * Licences) entre deux branches de laurier. GÉNÉRÉE par `tools/masterstroke-icon/masterstroke.py`, qui écrit le MÊME
 * tracé dans le symbole personnalisé d'iOS (`Assets.xcassets/masterstroke.symbolset`) : ne pas la retoucher à la main.
 * Teintée comme n'importe quelle icône (`Icon(tint = …)`).
 */
val MasterstrokeIcon: ImageVector by lazy {{
    ImageVector.Builder(
        name = "Masterstroke", defaultWidth = 24.dp, defaultHeight = 24.dp, viewportWidth = 24f, viewportHeight = 24f,
    ).addPath(pathData = addPathNodes(MASTERSTROKE_PATH), fill = SolidColor(Color.Black)).build()
}}

/**
 * Sur iOS, le symbole est dessiné 44 % plus grand que les symboles SF voisins (deux fois +20 %, demandes de
 * l'utilisateur du 29/11/2026).
 * Le tracé remplit déjà sa grille de 24 : l'agrandissement se fait à l'affichage, partout où l'icône se dessine
 * ([IconBadge], la rangée de l'accueil, le menu de la bibliothèque), par [iconScale].
 */
const val MASTERSTROKE_SCALE = 1.44f

/** L'agrandissement d'une icône à l'affichage : [MASTERSTROKE_SCALE] pour celle de « Coup de maître », 1 sinon. */
fun iconScale(icon: ImageVector): Float = if (icon === MasterstrokeIcon) MASTERSTROKE_SCALE else 1f

private const val MASTERSTROKE_PATH =
{body}
"""


if __name__ == "__main__":
    shape = build()
    os.makedirs(SYMBOLSET, exist_ok=True)
    with open(os.path.join(SYMBOLSET, "masterstroke.svg"), "w", encoding="utf-8") as out:
        out.write(symbol_svg(shape))
    with open(os.path.join(SYMBOLSET, "Contents.json"), "w", encoding="utf-8") as out:
        out.write('{\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  },\n  "symbols" : [\n    {\n'
                  '      "filename" : "masterstroke.svg",\n      "idiom" : "universal"\n    }\n  ]\n}\n')
    with open(KOTLIN, "w", encoding="utf-8") as out:
        out.write(kotlin(shape))
    if len(sys.argv) > 1:  # aperçu : le tracé 24 × 24 seul
        open(sys.argv[1], "w").write(path_data(shape) + "\n")
    print(shape.bounds, file=sys.stderr)
