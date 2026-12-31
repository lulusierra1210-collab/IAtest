"""Fabrique les textures originales du jeu dans assets/textures/.

    python3 tools/generate_textures.py

Attention : écrase les PNG du même nom, y compris ceux remplacés à la main.
Nécessite Pillow et numpy. Le résultat est identique d'une exécution à l'autre.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets" / "textures"
INK = (14, 18, 20, 255)


def noise(width, height, scale, seed):
    """Bruit lissé qui se raccorde bord à bord, valeurs dans [-1, 1]."""
    white = np.random.default_rng(seed).standard_normal((height, width))
    fy = np.fft.fftfreq(height)[:, None]
    fx = np.fft.fftfreq(width)[None, :]
    smooth = np.real(np.fft.ifft2(np.fft.fft2(white) * np.exp(-(fx**2 + fy**2) * (scale**2) * 8)))
    return smooth / (np.abs(smooth).max() + 1e-9)


def grain(image, seed, strength, scale=2.0):
    pixels = np.asarray(image.convert("RGB"), dtype=float)
    pixels += noise(image.width, image.height, scale, seed)[..., None] * strength
    return Image.fromarray(pixels.clip(0, 255).astype(np.uint8), "RGB")


def ground():
    size = 512
    base = np.zeros((size, size, 3)) + (46, 55, 52)
    patches = noise(size, size, 40, 1)
    base += patches[..., None] * np.array((13, 9, 3))
    base += noise(size, size, 9, 2)[..., None] * 8
    base += noise(size, size, 1.5, 3)[..., None] * 9
    image = Image.fromarray(base.clip(0, 255).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(image)
    rng = np.random.default_rng(4)
    for _ in range(420):
        x, y = rng.integers(0, size, 2)
        r = int(rng.integers(1, 4))
        tone = int(rng.integers(-10, 16))
        for dx in (-size, 0, size):
            for dy in (-size, 0, size):
                draw.ellipse((x + dx - r, y + dy - r + 1, x + dx + r, y + dy + r + 1), fill=(31, 38, 37))
                draw.ellipse((x + dx - r, y + dy - r, x + dx + r, y + dy + r), fill=(64 + tone, 71 + tone, 65 + tone))
    return image


def sandbags(width, height, rows, seed):
    image = Image.new("RGB", (width, height), (66, 58, 40))
    draw = ImageDraw.Draw(image)
    bag_w, bag_h = width // 2, height // rows
    for row in range(rows):
        offset = (row % 2) * bag_w // 2
        for col in range(-1, 3):
            x, y = col * bag_w + offset, row * bag_h
            tone = ((col % 2) * 2 + row % 2) * 4
            draw.rounded_rectangle((x + 2, y + 2, x + bag_w - 2, y + bag_h - 2), bag_h // 2 - 2, fill=(142 + tone, 127 + tone, 88 + tone))
            draw.rounded_rectangle((x + 7, y + 4, x + bag_w - 9, y + bag_h // 2), bag_h // 4, fill=(162 + tone, 147 + tone, 104 + tone))
            draw.line((x + bag_w // 2, y + 5, x + bag_w // 2, y + bag_h - 5), fill=(106, 94, 64), width=2)
    return grain(image, seed, 14)


def crate(width, height, seed, planks):
    image = Image.new("RGB", (width, height), (128, 94, 56))
    draw = ImageDraw.Draw(image)
    step = height // planks
    for i in range(planks):
        draw.rectangle((0, i * step, width, i * step + step - 1), fill=(126 + (i % 2) * 12, 92 + (i % 2) * 9, 54 + (i % 2) * 6))
        draw.line((0, i * step, width, i * step), fill=(70, 49, 30), width=3)
    # Une caisse par demi-largeur : cadre métallique et croisillon.
    half = width // 2
    for x in (0, half):
        draw.line((x + 8, 8, x + half - 8, height - 8), fill=(96, 68, 40), width=7)
        draw.rectangle((x + 2, 2, x + half - 3, height - 3), outline=(74, 82, 80), width=6)
        for cx in (x + 6, x + half - 7):
            for cy in (6, height - 7):
                draw.ellipse((cx - 2, cy - 2, cx + 2, cy + 2), fill=(178, 186, 180))
    return grain(image, seed, 13)


def concrete(width, height, seed, rows):
    image = Image.new("RGB", (width, height), (108, 118, 112))
    draw = ImageDraw.Draw(image)
    step = height // rows
    block = width // 2
    for row in range(rows):
        y = row * step
        draw.line((0, y + 1, width, y + 1), fill=(70, 79, 76), width=3)
        draw.line((0, y + 4, width, y + 4), fill=(134, 144, 136), width=1)
        for col in range(3):
            x = col * block + (row % 2) * block // 2
            draw.line((x % width, y, x % width, y + step), fill=(70, 79, 76), width=3)
    pixels = np.asarray(image, dtype=float) + noise(width, height, 10, seed)[..., None] * 16
    return grain(Image.fromarray(pixels.clip(0, 255).astype(np.uint8)), seed + 1, 15)


def metal(width, height, seed, slit):
    image = Image.new("RGB", (width, height), (78, 96, 101))
    draw = ImageDraw.Draw(image)
    half = width // 2
    for x in (0, half):
        draw.rectangle((x + 1, 1, x + half - 2, height - 2), outline=(48, 62, 68), width=3)
        draw.line((x + 4, 4, x + half - 5, 4), fill=(118, 138, 140), width=2)
        for cx in (x + 9, x + half - 10):
            for cy in (10, height - 11):
                draw.ellipse((cx - 3, cy - 3, cx + 3, cy + 3), fill=(134, 150, 150), outline=(44, 56, 60))
        if slit:
            draw.rounded_rectangle((x + 14, height // 3, x + half - 15, height // 3 + 11), 5, fill=(12, 16, 18))
    return grain(image, seed, 9, 4)


# --- Personnages : dessinés en 192x256 puis réduits en 48x64. Pieds en y=240. ---

def shape(draw, kind, points, fill, width=6, **extra):
    getattr(draw, kind)(points, fill=fill, outline=INK, width=width, **extra)


def soldier(role):
    image = Image.new("RGBA", (192, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(image)
    jacket, vest = (52, 118, 134, 255), (112, 196, 214, 255)
    trousers, boots = (62, 76, 82, 255), (38, 46, 50, 255)
    skin, helmet = (214, 164, 124, 255), (124, 146, 134, 255)
    bulk = 12 if role == "heavy" else 0

    for x in (66, 100):
        shape(d, "rounded_rectangle", (x, 164, x + 28, 228), trousers, radius=10)
        shape(d, "rounded_rectangle", (x - 2, 214, x + 36, 242), boots, radius=10)
    shape(d, "rounded_rectangle", (44 - bulk, 98, 78, 166), (84, 94, 70, 255), radius=12)  # sac
    shape(d, "rounded_rectangle", (60 - bulk, 90, 134 + bulk, 178), jacket, radius=24)
    shape(d, "rounded_rectangle", (76 - bulk // 2, 100, 126 + bulk // 2, 152), vest, radius=10)
    d.rectangle((68 - bulk, 154, 126 + bulk, 164), fill=INK)

    shape(d, "ellipse", (68, 34, 130, 100), skin)
    d.ellipse((108, 62, 116, 72), fill=INK)
    if role == "scout":
        shape(d, "pieslice", (60, 24, 136, 100), (96, 122, 82, 255), start=165, end=355)
        d.line((124, 62, 148, 64), fill=(96, 122, 82, 255), width=12)
    elif role == "leader":
        shape(d, "pieslice", (60, 24, 136, 96), (70, 86, 92, 255), start=180, end=360)
        d.rectangle((66, 48, 132, 60), fill=(242, 138, 59, 255))
        d.line((124, 62, 150, 66), fill=INK, width=10)
    else:
        shape(d, "pieslice", (56, 18, 142, 104), helmet, start=178, end=358)
        d.line((62, 54, 138, 54), fill=(52, 60, 58, 255), width=10)  # sangle
        shape(d, "ellipse", (112, 42, 134, 64), (240, 196, 95, 255), width=4)  # lunettes relevées
        d.line((76, 66, 90, 96), fill=INK, width=5)

    gun, metal_tone = (44, 52, 56, 255), (132, 146, 148, 255)
    if role == "medic":
        shape(d, "rounded_rectangle", (40, 130, 86, 186), (232, 236, 226, 255), radius=10)
        d.rectangle((58, 140, 68, 176), fill=(58, 160, 92, 255))
        d.rectangle((45, 153, 81, 163), fill=(58, 160, 92, 255))
    elif role == "long":
        shape(d, "rectangle", (78, 126, 184, 140), gun, width=4)
        shape(d, "rounded_rectangle", (96, 108, 134, 124), metal_tone, width=4, radius=6)
        shape(d, "polygon", [(56, 130), (94, 126), (94, 148), (60, 160)], gun, width=4)
    elif role == "short":
        shape(d, "rectangle", (96, 128, 152, 146), gun, width=4)
        shape(d, "rectangle", (108, 144, 122, 170), metal_tone, width=4)
    elif role == "heavy":
        shape(d, "rounded_rectangle", (80, 122, 170, 156), gun, width=5, radius=8)
        shape(d, "rectangle", (166, 130, 188, 148), metal_tone, width=4)
        shape(d, "ellipse", (98, 140, 138, 180), metal_tone, width=5)
    else:
        shape(d, "rectangle", (82, 128, 164, 142), gun, width=4)
        shape(d, "polygon", [(62, 132), (92, 128), (92, 150), (66, 158)], gun, width=4)
        shape(d, "rectangle", (112, 140, 124, 164), metal_tone, width=4)
    if role != "medic":
        shape(d, "ellipse", (100, 134, 120, 154), skin, width=4)  # main
    if role in ("leader", "heavy"):
        shoulder = (242, 138, 59, 255) if role == "leader" else (238, 210, 123, 255)
        shape(d, "ellipse", (54 - bulk, 88, 92, 118), shoulder, width=5)
    return image.resize((48, 64), Image.LANCZOS)


def robot(heavy):
    """Automate trapu à capteur unique."""
    image = Image.new("RGBA", (192, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(image)
    body, light, dark = (184, 100, 62, 255), (226, 140, 92, 255), (86, 68, 62, 255)
    grow = 14 if heavy else 0
    for x in (58 - grow, 108 + grow):
        d.line((x + 14, 162, x, 196), fill=INK, width=24)
        d.line((x, 196, x + 16, 230), fill=INK, width=24)
        d.line((x + 14, 162, x, 196), fill=dark, width=14)
        d.line((x, 196, x + 16, 230), fill=dark, width=14)
        shape(d, "polygon", [(x - 8, 242), (x + 2, 224), (x + 34, 224), (x + 46, 242)], dark, width=5)
    chassis = [(62 - grow, 78), (122 + grow, 78), (142 + grow, 102), (136 + grow, 166), (54 - grow, 166), (46 - grow, 100)]
    shape(d, "polygon", chassis, body)
    shape(d, "polygon", [(66 - grow, 86), (118 + grow, 86), (132 + grow, 104), (58 - grow, 104)], light, width=3)
    shape(d, "rounded_rectangle", (80, 108, 150 + grow, 134), (36, 40, 42, 255), radius=8)  # visière
    d.ellipse((120, 113, 138 + grow // 2, 129), fill=(255, 214, 96, 255))
    for y in (144, 154):
        d.line((70, y, 118, y), fill=INK, width=4)
    d.line((76, 78, 66, 40), fill=INK, width=7)
    shape(d, "ellipse", (56, 28, 76, 48), (255, 214, 96, 255), width=4)
    shape(d, "rounded_rectangle", (102, 138, 172, 160), dark, width=5, radius=8)
    shape(d, "rectangle", (168, 142, 188, 156), (132, 146, 148, 255), width=4)
    if heavy:
        shape(d, "rounded_rectangle", (110, 160, 180, 178), dark, width=5, radius=6)
        shape(d, "rectangle", (44 - grow, 92, 66 - grow, 140), (238, 190, 110, 255), width=5)
    return image.resize((48, 64), Image.LANCZOS)


def relay():
    image = Image.new("RGBA", (256, 384), (0, 0, 0, 0))
    d = ImageDraw.Draw(image)
    steel, shade = (150, 164, 166, 255), (84, 98, 104, 255)
    shape(d, "polygon", [(48, 340), (128, 300), (208, 340), (128, 372)], shade, width=8)
    for x in (80, 176):
        d.line((x, 334, 128, 110), fill=INK, width=20)
        d.line((x, 334, 128, 110), fill=steel, width=10)
    for y, half in ((270, 36), (210, 24)):
        d.line((128 - half, y, 128 + half, y), fill=steel, width=10)
    d.line((128, 120, 128, 40), fill=INK, width=20)
    d.line((128, 120, 128, 40), fill=steel, width=10)
    shape(d, "chord", (50, 56, 180, 176), steel, width=8, start=20, end=200)
    shape(d, "ellipse", (112, 22, 144, 54), (240, 196, 95, 255), width=7)
    return image.resize((64, 96), Image.LANCZOS)


def main():
    (OUT / "units").mkdir(parents=True, exist_ok=True)
    textures = {
        "ground": ground(),
        "sandbag_top": sandbags(128, 128, 4, 10), "sandbag_side": sandbags(128, 64, 2, 11),
        "crate_top": crate(128, 128, 12, 8), "crate_side": crate(128, 64, 13, 4),
        "wall_top": concrete(128, 128, 14, 2), "wall_side": concrete(128, 64, 16, 2),
        "bunker_top": metal(128, 128, 18, False), "bunker_side": metal(128, 64, 19, True),
        "relay": relay(),
        "units/republic": soldier("rifle"),
        "units/droid": robot(False), "units/droid_heavy": robot(True),
    }
    for role in ("leader", "medic", "long", "short", "heavy", "scout"):
        textures["units/republic_" + role] = soldier(role)
    for name, image in textures.items():
        image.save(OUT / f"{name}.png")
    print(f"{len(textures)} textures écrites dans {OUT}")


if __name__ == "__main__":
    main()
