#!/usr/bin/env python3
"""Arabe : les compteurs s'écrivent « libellé : nombre » (décision du 07/12/2026).

En arabe le nom compté change avec le nombre (1 مباراة واحدة, 2 مباراتان, 3-10 مباريات, 11+ مباراة) : « %lld مباراة »
donnait « 5 مباراة ». Android évite déjà l'accord dans ses `plurals` (« المباريات الجارية: %d »). Le catalogue iOS n'a pas de
variations de pluriel ; on met donc le nombre APRÈS le nom, comme Android. Idempotent ; clé = texte français du catalogue.
    python3 tools/i18n/nombres_ar.py        puis    python3 tools/i18n/android_strings.py write ar
"""
import json
from pathlib import Path
R = Path(__file__).resolve().parents[2]
NEW = {
 "des points sur vos %lld dernières parties": "من النقاط في مبارياتك الأخيرة (%lld)",
 "%lld/%lld pts": "النقاط: %1$lld/%2$lld",
 "+%lld pts": "النقاط: %lld+",
 "Votre meilleur : %lld %% · %lld essais": "أفضل ما حققته: %1$lld %% · المحاولات: %2$lld",
 "%lld parties de maîtres": "مباريات الأساتذة: %lld",
 "%lld parties": "المباريات: %lld",
 "%lld / %lld parties jouées": "المباريات الملعوبة: %1$lld من %2$lld",
 "%lld déjà présents": "الموجودة مسبقًا: %lld",
 "%lld en double dans le fichier": "المكرَّرة في الملف: %lld",
 "%lld coups": "النقلات: %lld",
 "%lld demi-coups": "أنصاف النقلات: %lld",
 "%lld lignes": "الخطوط: %lld",
 "%lld positions": "الوضعيات: %lld",
 "%lld puzzle": "الألغاز: %lld",
 "%lld puzzles": "الألغاز: %lld",
 "%lld ratés": "الفائتة: %lld",
 "%lld sur %lld tentatives": "المحاولات الناجحة: %1$lld من %2$lld",
 "%lld variantes": "التفريعات: %lld",
 "Import : %lld/%lld parties…": "استيراد المباريات: %1$lld/%2$lld…",
 "Position après %lld demi-coup d'un PGN": "الوضعية بعد نصف النقلة رقم %lld من PGN",
 "Position après %lld demi-coups d'un PGN": "الوضعية بعد نصف النقلة رقم %lld من PGN",
 "Un jeton tous les %lld coups": "عدد النقلات لكل رمز: %lld",
 "%lld / %lld coups": "النقلات: %lld من %lld",
 "Précision sur vos %lld dernières parties": "الدقة في مبارياتك الأخيرة (%lld)",
 "%@ points perdus par coup · %lld parties": "%@ نقطة مفقودة لكل نقلة · المباريات: %lld",
 "Sur %lld coups devinés depuis la version 2.5.": "على أساس النقلات المخمَّنة منذ الإصدار 2.5 (%lld).",
 "Devinez au moins %lld coups dans les parties d'un même maître pour le voir ici.": "لتراه هنا، خمّن النقلات في مباريات أستاذ واحد (الحد الأدنى: %lld).",
 "Coup %lld · %lld/%lld pts": "النقلة %1$lld · النقاط: %2$lld/%3$lld",
 "Bilan à voir · %lld/%lld pts": "الحصيلة جاهزة · النقاط: %1$lld/%2$lld",
}
p = R / "ChessLab/Localizable.xcstrings"
d = json.loads(p.read_text(encoding="utf-8")); n = 0
for k, v in NEW.items():
    u = d["strings"][k]["localizations"]["ar"]["stringUnit"]
    if u["value"] != v: u["value"] = v; n += 1
p.write_text(json.dumps(d, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
print(n, "textes changés sur", len(NEW))
