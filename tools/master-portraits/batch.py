"""Portraits dessinés des maîtres de « Devinez le coup » (28/11/2026).

    python -I batch.py <dossier> [--only nom1,nom2]

<dossier>/src/<nom>.jpg : les photos (voir fetch.py et sources.json). Écrit <dossier>/out/<nom>.png (256 px, rond,
style « crayon sur papier doré ») et <dossier>/out/planche.png. Le visage est trouvé par OpenCV (de face, sinon de
profil) ; CROPS impose un cadrage à la main quand la détection se trompe (fractions de l'image : x, y, côté).
"""
import json, os, sys
import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps

GOLD = np.array([232, 168, 90], float)
INK = np.array([38, 30, 24], float)
S = 256
# Cadrages imposés : (centre x, centre y, côté), en fractions de la largeur / hauteur / plus petit côté.
CROPS = {
    "carlsen": (0.55, 0.38, 0.85),
    "kasparov": (0.50, 0.36, 0.66),
    "flohr": (0.68, 0.27, 0.60),
    "gligoric": (0.57, 0.28, 0.50),
    "polugaevsky": (0.48, 0.33, 0.45),
    "stein": (0.47, 0.31, 0.34),
    "szabo": (0.52, 0.37, 0.50),
    "tarrasch": (0.50, 0.30, 0.60),
    "timman": (0.66, 0.40, 0.58),
    "vachier-lagrave": (0.50, 0.40, 0.80),
}


def find_face(gray):
    """Le plus grand visage, de face puis de profil (dans les deux sens). None si rien."""
    h, w = gray.shape
    min_size = (max(24, w // 10), max(24, h // 10))
    faces = []
    for cascade_name in ["haarcascade_frontalface_default.xml", "haarcascade_frontalface_alt2.xml", "haarcascade_profileface.xml"]:
        cascade = cv2.CascadeClassifier(os.path.join(cv2.data.haarcascades, cascade_name))
        for flipped in (False, True):
            img = cv2.flip(gray, 1) if flipped else gray
            for (x, y, fw, fh) in cascade.detectMultiScale(img, scaleFactor=1.08, minNeighbors=5, minSize=min_size):
                if flipped:
                    x = w - x - fw
                faces.append((fw * fh, x, y, fw, fh))
            if faces and "profile" not in cascade_name:
                break
        if faces:
            break
    if not faces:
        return None
    _, x, y, fw, fh = max(faces)
    return x, y, fw, fh


def crop_box(name, image):
    w, h = image.size
    if name in CROPS:
        cx, cy, side = CROPS[name]
        side = side * min(w, h)
        cx, cy = cx * w, cy * h
    else:
        gray = np.asarray(image.convert("L"))
        face = find_face(gray)
        if face:
            x, y, fw, fh = face
            side = 2.1 * max(fw, fh)
            cx, cy = x + fw / 2, y + fh * 0.62
        else:
            side = min(w, h) * 0.8
            cx, cy = w / 2, side / 2 + h * 0.04
    side = min(side, w, h)
    left = min(max(0, cx - side / 2), w - side)
    top = min(max(0, cy - side / 2), h - side)
    return (int(left), int(top), int(left + side), int(top + side))


def pencil(gray):
    """Croquis au crayon : trait sombre sur papier doré, ombres en léger lavis."""
    inv = ImageOps.invert(gray).filter(ImageFilter.GaussianBlur(7))
    a, b = np.asarray(gray, float), np.asarray(inv, float)
    sketch = np.clip(a * 255 / np.maximum(1, 255 - b), 0, 255) / 255
    sketch = sketch ** 2.2
    wash = np.asarray(gray.filter(ImageFilter.GaussianBlur(3)), float) / 255
    paper = np.clip(sketch * (0.55 + 0.45 * wash), 0, 1)[..., None]
    return Image.fromarray((INK * (1 - paper) + GOLD * paper).clip(0, 255).astype("uint8"))


def medallion(img):
    big = img.resize((S * 2, S * 2), Image.LANCZOS)
    mask = Image.new("L", big.size, 0)
    ImageDraw.Draw(mask).ellipse((0, 0, big.width - 1, big.height - 1), fill=255)
    out = Image.new("RGBA", big.size, (0, 0, 0, 0))
    out.paste(big, (0, 0), mask)
    return out.resize((S, S), Image.LANCZOS)


def main(folder, only=None):
    os.makedirs(os.path.join(folder, "out"), exist_ok=True)
    names = sorted(f[:-4] for f in os.listdir(os.path.join(folder, "src")) if f.endswith(".jpg"))
    if only:
        names = [n for n in names if n in only]
    tiles = []
    for name in names:
        image = Image.open(os.path.join(folder, "src", name + ".jpg"))
        image = ImageOps.exif_transpose(image).convert("RGB")
        box = crop_box(name, image)
        gray = ImageOps.autocontrast(image.convert("L").crop(box).resize((S, S), Image.LANCZOS), cutoff=1)
        drawn = pencil(gray)
        # Pour l'app : un JPEG CARRÉ léger (~20 Ko) — l'app le découpe en rond.
        drawn.save(os.path.join(folder, "out", name + ".jpg"), quality=86, optimize=True)
        portrait = medallion(drawn)
        tiles.append((name, portrait))
    cols = 8
    rows = (len(tiles) + cols - 1) // cols
    cell = 150
    sheet = Image.new("RGB", (cols * cell, rows * (cell + 22)), (14, 16, 20))
    draw = ImageDraw.Draw(sheet)
    for i, (name, portrait) in enumerate(tiles):
        x, y = (i % cols) * cell, (i // cols) * (cell + 22)
        small = portrait.resize((cell - 14, cell - 14), Image.LANCZOS)
        sheet.paste(small, (x + 7, y + 7), small)
        draw.text((x + 8, y + cell - 4), name, fill=(200, 200, 200))
    sheet.save(os.path.join(folder, "out", "planche.png"))
    print(len(tiles), "portraits")


if __name__ == "__main__":
    only = None
    if "--only" in sys.argv:
        only = set(sys.argv[sys.argv.index("--only") + 1].split(","))
    main(sys.argv[1], only)
