"""Render the original StillCraft sample library.

No image-generation model was available (account balance empty), so the sample
library is rendered procedurally with Pillow as a coherent series of
high-contrast editorial posters: warm paper, graphite ink and one muted amber
accent. Every image is original demonstration artwork, never user content.

Run: ``python scripts/build_sample_art.py``.
"""

from __future__ import annotations

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "samples"
W, H = 1536, 864
S = 2

PAPER = (238, 236, 229)
PAPER_LOW = (222, 219, 210)
INK = (24, 24, 27)
INK_SOFT = (58, 58, 62)
AMBER = (188, 137, 78)


def paper(w: int = W, h: int = H, seed: int = 0) -> Image.Image:
    grad = np.linspace(0, 1, h * S, dtype=np.float32)[:, None, None]
    top = np.array(PAPER, dtype=np.float32)
    bottom = np.array(PAPER_LOW, dtype=np.float32)
    rgb = top * (1 - grad) + bottom * grad
    arr = np.repeat(rgb, w * S, axis=1)
    rng = np.random.default_rng(seed + 7)
    arr = arr + rng.normal(0, 2.2, arr.shape)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")


def grain(img: Image.Image, seed: int, w: int = W, h: int = H) -> Image.Image:
    small = img.resize((w, h), Image.LANCZOS)
    arr = np.asarray(small).astype(np.float32)
    rng = np.random.default_rng(seed)
    arr = np.clip(arr + rng.normal(0, 1.6, (h, w, 1)), 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGB")


def soft_shadow(img: Image.Image, shape_fn, offset=(6, 10), blur=26, alpha=48):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    shape_fn(d, (*INK, alpha))
    layer = layer.filter(ImageFilter.GaussianBlur(blur * S))
    shift = Image.new("RGBA", img.size, (0, 0, 0, 0))
    shift.paste(layer, (offset[0] * S, offset[1] * S))
    base = img.convert("RGBA")
    base.alpha_composite(shift)
    return base.convert("RGB")


def ridge(d, base_y, amp, colour, seed, step=(90, 160)):
    rng = random.Random(seed)
    pts = [(0, H * S)]
    x = 0
    while x <= W * S:
        pts.append((x, H * base_y * S + rng.uniform(-amp, amp) * S))
        x += rng.randint(*step) * S
    pts.append((W * S, H * S))
    d.polygon(pts, fill=colour)


def documentary() -> Image.Image:
    img = paper(seed=1)
    d = ImageDraw.Draw(img)
    # pale sun
    d.ellipse([W * 0.13 * S, H * 0.16 * S, W * 0.33 * S, H * 0.60 * S], fill=(226, 219, 205))
    # sea
    d.rectangle([0, H * 0.70 * S, W * S, H * S], fill=INK)
    for i in range(6):
        y = H * (0.735 + i * 0.045) * S
        d.line([0, y, W * 0.55 * S, y], fill=(96, 96, 100), width=2 * S)
    # cliff
    d.polygon(
        [
            (W * 0.58 * S, H * S),
            (W * 0.62 * S, H * 0.76 * S),
            (W * 0.70 * S, H * 0.68 * S),
            (W * 0.78 * S, H * 0.66 * S),
            (W * 0.86 * S, H * 0.70 * S),
            (W * S, H * 0.72 * S),
            (W * S, H * S),
        ],
        fill=INK,
    )
    # lighthouse
    bx, by = W * 0.80 * S, H * 0.675 * S
    d.polygon(
        [(bx - 20 * S, by), (bx - 15 * S, by - 170 * S), (bx + 15 * S, by - 170 * S), (bx + 20 * S, by)],
        fill=PAPER,
    )
    d.rectangle([bx - 24 * S, by - 196 * S, bx + 24 * S, by - 168 * S], fill=INK)
    d.rectangle([bx - 18 * S, by - 190 * S, bx + 18 * S, by - 176 * S], fill=AMBER)
    d.line([bx, by - 196 * S, bx, by - 240 * S], fill=INK, width=4 * S)
    return grain(img, 1)


def technology() -> Image.Image:
    img = paper(seed=2)

    def keys(d, colour):
        kw, kh, gap = 128 * S, 128 * S, 20 * S
        ox, oy = W * 0.13 * S, H * 0.40 * S
        for r in range(3):
            for c in range(6):
                x = ox + c * (kw + gap)
                y = oy + r * (kh + gap)
                rounded = (r, c) == (1, 3)
                d.rounded_rectangle(
                    [x, y, x + kw, y + kh],
                    radius=22 * S,
                    fill=AMBER if rounded else colour,
                )
                if not rounded:
                    d.rounded_rectangle(
                        [x + 14 * S, y + 14 * S, x + kw - 14 * S, y + kh - 14 * S],
                        radius=14 * S,
                        outline=(240, 238, 231, 220),
                        width=2 * S,
                    )

    img = soft_shadow(img, keys, offset=(8, 12), blur=22, alpha=40)
    d = ImageDraw.Draw(img)
    keys(d, INK)
    # cable
    d.arc([W * 0.55 * S, H * 0.30 * S, W * 1.25 * S, H * 1.10 * S], 190, 300, fill=INK_SOFT, width=3 * S)
    return grain(img, 2)


def fantasy() -> Image.Image:
    img = paper(seed=3)
    d = ImageDraw.Draw(img)
    d.ellipse([W * 0.50 * S, H * 0.12 * S, W * 0.84 * S, H * 0.74 * S], fill=(226, 219, 205))
    # distant arch
    d.rounded_rectangle(
        [W * 0.32 * S, H * 0.36 * S, W * 0.46 * S, H * 0.86 * S],
        radius=90 * S,
        outline=(150, 147, 140),
        width=18 * S,
    )
    # near arch
    d.rounded_rectangle(
        [W * 0.54 * S, H * 0.16 * S, W * 0.82 * S, H * 0.88 * S],
        radius=190 * S,
        outline=INK,
        width=40 * S,
    )
    ridge(d, 0.855, 0.018, INK, 5, (120, 200))
    # lone traveller before the arch
    x, y = W * 0.30 * S, H * 0.852 * S
    d.ellipse([x - 10 * S, y - 108 * S, x + 10 * S, y - 86 * S], fill=INK)
    d.polygon(
        [(x - 12 * S, y - 88 * S), (x + 12 * S, y - 88 * S), (x + 34 * S, y), (x - 34 * S, y)],
        fill=INK,
    )
    d.line([x + 26 * S, y - 116 * S, x + 26 * S, y + 2 * S], fill=INK, width=5 * S)
    d.line([x + 18 * S, y - 116 * S, x + 34 * S, y - 116 * S], fill=INK, width=5 * S)
    return grain(img, 3)


def adventure() -> Image.Image:
    img = paper(seed=4)
    d = ImageDraw.Draw(img)
    d.ellipse([W * 0.63 * S, H * 0.12 * S, W * 0.83 * S, H * 0.52 * S], fill=AMBER)
    ridge(d, 0.62, 0.04, (150, 146, 138), 7)
    ridge(d, 0.70, 0.035, (104, 102, 98), 9)
    ridge(d, 0.78, 0.028, (58, 57, 56), 11)
    ridge(d, 0.86, 0.02, INK, 13)
    x, y = W * 0.28 * S, H * 0.845 * S
    d.ellipse([x - 7 * S, y - 40 * S, x + 7 * S, y - 26 * S], fill=INK)
    d.rounded_rectangle([x - 10 * S, y - 30 * S, x + 10 * S, y - 2 * S], radius=6 * S, fill=INK)
    d.line([x - 6 * S, y - 2 * S, x - 9 * S, y + 14 * S], fill=INK, width=6 * S)
    d.line([x + 6 * S, y - 2 * S, x + 8 * S, y + 14 * S], fill=INK, width=6 * S)
    d.line([x + 14 * S, y + 6 * S, x + 14 * S, y + 16 * S], fill=INK, width=3 * S)
    return grain(img, 4)


def automotive() -> Image.Image:
    img = paper(seed=5)
    d = ImageDraw.Draw(img)
    d.rectangle([0, H * 0.80 * S, W * S, H * S], fill=INK)
    d.line([0, H * 0.80 * S, W * S, H * 0.80 * S], fill=AMBER, width=4 * S)
    cx, cy, cw, ch = W * 0.46 * S, H * 0.78 * S, 700 * S, 220 * S
    body = [
        (cx - cw / 2, cy),
        (cx - cw * 0.45, cy - ch * 0.34),
        (cx - cw * 0.28, cy - ch * 0.50),
        (cx - cw * 0.12, cy - ch * 0.92),
        (cx + cw * 0.14, cy - ch * 0.94),
        (cx + cw * 0.30, cy - ch * 0.56),
        (cx + cw * 0.46, cy - ch * 0.42),
        (cx + cw / 2, cy - ch * 0.08),
        (cx + cw / 2, cy),
    ]
    d.polygon(body, fill=INK)
    # negative windows
    d.polygon(
        [
            (cx - cw * 0.10, cy - ch * 0.50),
            (cx - cw * 0.06, cy - ch * 0.82),
            (cx + cw * 0.10, cy - ch * 0.84),
            (cx + cw * 0.20, cy - ch * 0.50),
        ],
        fill=PAPER,
    )
    # wheels
    for wx in (cx - cw * 0.26, cx + cw * 0.26):
        d.ellipse([wx - 62 * S, cy - 36 * S, wx + 62 * S, cy + 34 * S], fill=INK)
        d.ellipse([wx - 26 * S, cy - 12 * S, wx + 26 * S, cy + 12 * S], fill=PAPER)
    d.ellipse([cx + cw * 0.44, cy - ch * 0.30, cx + cw * 0.50, cy - ch * 0.20], fill=AMBER)
    return grain(img, 5)


def food() -> Image.Image:
    img = paper(seed=6)
    d = ImageDraw.Draw(img)
    cx, cy, r = W * 0.54 * S, H * 0.55 * S, 285 * S
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=INK)
    d.ellipse([cx - r * 0.84, cy - r * 0.84, cx + r * 0.84, cy + r * 0.84], fill=PAPER)
    d.ellipse([cx - r * 0.70, cy - r * 0.70, cx + r * 0.70, cy + r * 0.70], fill=AMBER)
    d.ellipse([cx - r * 0.62, cy - r * 0.62, cx + r * 0.62, cy + r * 0.62], fill=PAPER)
    # loaf
    d.ellipse([cx - r * 0.42, cy - r * 0.24, cx + r * 0.42, cy + r * 0.44], fill=AMBER)
    d.ellipse([cx - r * 0.38, cy - r * 0.34, cx + r * 0.38, cy + r * 0.14], fill=(204, 158, 99))
    for i in (-1, 0, 1):
        d.line(
            [cx + i * 42 * S - 10 * S, cy - r * 0.28, cx + i * 42 * S + 18 * S, cy + r * 0.06],
            fill=(126, 88, 50),
            width=7 * S,
        )
    # fork
    fx = W * 0.10 * S
    d.rounded_rectangle([fx - 8 * S, H * 0.40 * S, fx + 8 * S, H * 0.74 * S], radius=8 * S, fill=INK)
    for tx in (-18, 0, 18):
        d.rounded_rectangle([fx + tx * S - 4 * S, H * 0.30 * S, fx + tx * S + 4 * S, H * 0.42 * S], radius=4 * S, fill=INK)
    # knife
    kx = W * 0.90 * S
    d.rounded_rectangle([kx - 8 * S, H * 0.42 * S, kx + 8 * S, H * 0.74 * S], radius=8 * S, fill=INK)
    d.polygon([(kx - 4 * S, H * 0.28 * S), (kx + 6 * S, H * 0.30 * S), (kx + 14 * S, H * 0.42 * S), (kx - 4 * S, H * 0.42 * S)], fill=INK)
    return grain(img, 6)


def education() -> Image.Image:
    img = paper(seed=7)
    d = ImageDraw.Draw(img)
    # lamp glow
    glow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse(
        [W * 0.52 * S, H * 0.30 * S, W * 0.94 * S, H * 0.86 * S],
        fill=(*AMBER, 60),
    )
    glow = glow.filter(ImageFilter.GaussianBlur(70 * S))
    img = Image.alpha_composite(img.convert("RGBA"), glow).convert("RGB")
    d = ImageDraw.Draw(img)
    # desk
    d.rectangle([0, H * 0.76 * S, W * S, H * S], fill=INK)
    # lamp
    d.line([W * 0.74 * S, H * 0.76 * S, W * 0.74 * S, H * 0.40 * S], fill=INK, width=10 * S)
    d.polygon(
        [(W * 0.66 * S, H * 0.40 * S), (W * 0.82 * S, H * 0.40 * S), (W * 0.78 * S, H * 0.30 * S), (W * 0.70 * S, H * 0.30 * S)],
        fill=INK,
    )
    d.ellipse([W * 0.732 * S, H * 0.395 * S, W * 0.748 * S, H * 0.415 * S], fill=AMBER)
    # books
    bx, by = W * 0.14 * S, H * 0.76 * S
    for i, (bw, bh, c) in enumerate([(300, 34, INK), (268, 28, (74, 73, 72)), (230, 44, INK)]):
        d.rounded_rectangle([bx, by - i * 38 * S - bh * S, bx + bw * S, by - i * 38 * S], radius=5 * S, fill=c)
        d.line([bx + 18 * S, by - i * 38 * S - bh * 0.5 * S, bx + bw * 0.55 * S, by - i * 38 * S - bh * 0.5 * S], fill=PAPER, width=2 * S)
    # open notebook
    d.polygon(
        [(W * 0.38 * S, H * 0.76 * S), (W * 0.38 * S, H * 0.55 * S), (W * 0.55 * S, H * 0.62 * S), (W * 0.55 * S, H * 0.76 * S)],
        fill=PAPER,
    )
    d.line([W * 0.465 * S, H * 0.585 * S, W * 0.465 * S, H * 0.75 * S], fill=INK_SOFT, width=2 * S)
    return grain(img, 7)


def gaming() -> Image.Image:
    img = paper(seed=8)
    d = ImageDraw.Draw(img)
    d.ellipse([W * 0.60 * S, H * 0.12 * S, W * 0.84 * S, H * 0.52 * S], fill=(226, 219, 205))
    # skyline with battlements
    for x, w, top in [(0.62, 60, 0.50), (0.72, 86, 0.44), (0.86, 54, 0.52), (0.94, 70, 0.47)]:
        left = W * x * S
        d.rectangle([left, H * top * S, left + w * S, H * 0.72 * S], fill=(120, 118, 113))
        for i in range(0, w, 18):
            d.rectangle([left + i * S, H * (top - 0.03) * S, left + (i + 10) * S, H * top * S], fill=(120, 118, 113))
    ridge(d, 0.78, 0.01, INK, 23, (170, 260))
    # helmet bust facing right
    cx, cy, r = W * 0.26 * S, H * 0.58 * S, 165 * S
    d.ellipse([cx - r, cy - r, cx + r * 1.05, cy + r * 0.95], fill=INK)
    d.polygon(
        [
            (cx - r * 0.30, cy + r * 0.55),
            (cx + r * 0.65, cy + r * 0.30),
            (cx + r * 0.80, cy + r * 0.95),
            (cx - r * 0.55, cy + r * 1.05),
        ],
        fill=INK,
    )
    # visor
    d.rounded_rectangle(
        [cx - r * 0.52, cy - r * 0.34, cx + r * 0.86, cy + r * 0.10],
        radius=36 * S,
        fill=PAPER,
    )
    d.line([cx - r * 0.36, cy - r * 0.12, cx + r * 0.70, cy - r * 0.12], fill=AMBER, width=9 * S)
    # shoulders
    d.polygon(
        [
            (cx - r * 1.35, H * S),
            (cx - r * 0.95, cy + r * 1.12),
            (cx + r * 1.05, cy + r * 1.12),
            (cx + r * 1.45, H * S),
        ],
        fill=INK,
    )
    return grain(img, 8)


def portrait(seed: int, square: bool = True) -> Image.Image:
    size = 1024
    img = paper(size, size, seed)
    d = ImageDraw.Draw(img)
    cx, cy = size * 0.5 * S, size * 0.68 * S
    d.ellipse([cx - 190 * S, cy - 380 * S, cx + 190 * S, cy - 30 * S], fill=INK)
    d.polygon(
        [
            (cx - 360 * S, size * S),
            (cx - 270 * S, cy + 10 * S),
            (cx - 90 * S, cy + 60 * S),
            (cx + 90 * S, cy + 60 * S),
            (cx + 270 * S, cy + 10 * S),
            (cx + 360 * S, size * S),
        ],
        fill=INK,
    )
    return grain(img, seed, size, size)


def object_study() -> Image.Image:
    size = 1024
    img = paper(size, size, 12)
    d = ImageDraw.Draw(img)
    cx, cy, r = size * 0.5 * S, size * 0.5 * S, 300 * S
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=INK)
    d.ellipse([cx - r * 0.86, cy - r * 0.86, cx + r * 0.86, cy + r * 0.86], fill=PAPER)
    d.ellipse([cx - r * 0.80, cy - r * 0.80, cx + r * 0.80, cy + r * 0.80], outline=INK, width=8 * S)
    for a in range(0, 360, 30):
        rad = math.radians(a)
        x1 = cx + math.cos(rad) * r * 0.66
        y1 = cy + math.sin(rad) * r * 0.66
        x2 = cx + math.cos(rad) * r * 0.74
        y2 = cy + math.sin(rad) * r * 0.74
        d.line([x1, y1, x2, y2], fill=INK, width=4 * S)
    d.polygon([(cx, cy - r * 0.62), (cx - 30 * S, cy), (cx + 16 * S, cy - 20 * S)], fill=AMBER)
    d.polygon([(cx, cy + r * 0.62), (cx + 30 * S, cy), (cx - 16 * S, cy + 20 * S)], fill=INK)
    d.ellipse([cx - 18 * S, cy - 18 * S, cx + 18 * S, cy + 18 * S], fill=PAPER, outline=INK, width=4 * S)
    return grain(img, 12, size, size)


def environment() -> Image.Image:
    img = paper(seed=13)
    d = ImageDraw.Draw(img)
    d.ellipse([W * 0.40 * S, H * 0.12 * S, W * 0.60 * S, H * 0.48 * S], fill=AMBER)
    cx, cy = W * 0.5 * S, H * 1.05 * S
    for i, r in enumerate([H * 0.90 * S, H * 0.72 * S, H * 0.54 * S]):
        d.arc([cx - r, cy - r, cx + r, cy + r], 180, 360, fill=INK, width=10 * S)
    for x in (0.24, 0.5, 0.76):
        d.line([W * x * S, 0, W * x * S, H * 0.58 * S], fill=INK_SOFT, width=3 * S)
    d.rectangle([0, H * 0.88 * S, W * S, H * S], fill=INK)
    return grain(img, 13)


def main() -> None:
    showcase = OUT / "showcase"
    refs = OUT / "references"
    showcase.mkdir(parents=True, exist_ok=True)
    refs.mkdir(parents=True, exist_ok=True)

    scenes = {
        "documentary": documentary,
        "technology": technology,
        "fantasy": fantasy,
        "adventure": adventure,
        "automotive": automotive,
        "food": food,
        "education": education,
        "gaming": gaming,
    }
    # The showcase set shipped from the supplied `thumbnails/` folder and is
    # imported by `scripts/import_showcase.py`. Only the reference plates are
    # rendered here so running this script can never overwrite supplied art.
    _ = scenes

    refs_out = {
        "character": portrait(31),
        "background": environment_background(),
        "object": object_study(),
        "environment": environment(),
    }
    for name, image in refs_out.items():
        image.convert("RGB").save(
            refs / f"{name}.jpg", quality=88, optimize=True, progressive=True
        )
    print("sample art built")


def environment_background() -> Image.Image:
    img = paper(seed=15)
    d = ImageDraw.Draw(img)
    d.ellipse([W * 0.66 * S, H * 0.16 * S, W * 0.84 * S, H * 0.48 * S], fill=(230, 223, 209))
    ridge(d, 0.60, 0.04, (168, 164, 156), 41)
    ridge(d, 0.70, 0.035, (116, 113, 108), 43)
    ridge(d, 0.80, 0.028, (60, 59, 58), 45)
    ridge(d, 0.88, 0.02, INK, 47)
    return grain(img, 15)


if __name__ == "__main__":
    main()
