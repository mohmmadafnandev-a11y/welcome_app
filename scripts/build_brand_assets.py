"""Build StillCraft brand assets from the supplied master icon.

Source of truth: ``icon.png`` (1024x1024, white mark on graphite).
Outputs:
  assets/brand/mark_white_1024.png   transparent white mark
  assets/brand/mark_dark_1024.png    transparent graphite mark
  assets/brand/wordmark_white.png    transparent wordmark
  assets/brand/wordmark_dark.png     transparent wordmark
  assets/brand/icon_1024.png         final launcher source (copy)
  android/app/src/main/res/mipmap-*/ic_launcher.png
  android/app/src/main/res/mipmap-*/ic_launcher_foreground.png
  android/app/src/main/res/drawable-nodpi/ic_launcher_monochrome.png
  android/app/src/main/res/drawable-nodpi/splash_mark.png

Run from the project root: ``python scripts/build_brand_assets.py``.
"""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android" / "app" / "src" / "main" / "res"
BRAND = ROOT / "assets" / "brand"
GRAPHITE = (17, 17, 17)

LEGACY_SIZES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
FOREGROUND_SIZES = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}


def master_icon() -> Image.Image:
    return Image.open(ROOT / "brand" / "source" / "icon_master.png").convert("RGB")


def mark_mask(size: int = 1024) -> Image.Image:
    """Transparent white mark derived from the master artwork."""
    rgb = master_icon().resize((size, size), Image.LANCZOS)
    arr = np.asarray(rgb).astype(np.float32)
    lum = arr.mean(axis=2)
    alpha = np.clip((lum - 12.0) / (255.0 - 12.0), 0.0, 1.0)
    out = np.zeros((size, size, 4), dtype=np.uint8)
    out[..., :3] = 255
    out[..., 3] = (alpha * 255).round().astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def recolour(mark: Image.Image, colour: tuple[int, int, int]) -> Image.Image:
    arr = np.asarray(mark).copy()
    arr[..., 0], arr[..., 1], arr[..., 2] = colour
    return Image.fromarray(arr, "RGBA")


def wordmark(colour: tuple[int, int, int]) -> Image.Image:
    width, height = 1024, 256
    canvas = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    font = ImageFont.truetype(str(ROOT / "assets/fonts/Inter-SemiBold.ttf"), 172)
    text = "StillCraft"
    tracking = -4
    total = sum(font.getlength(ch) for ch in text) + tracking * (len(text) - 1)
    x = (width - total) / 2
    draw = ImageDraw.Draw(canvas)
    for ch in text:
        draw.text((x, 22), ch, font=font, fill=(*colour, 255))
        x += font.getlength(ch) + tracking
    return canvas.crop(canvas.getbbox())


def main() -> None:
    BRAND.mkdir(parents=True, exist_ok=True)
    icon = master_icon()
    icon.save(BRAND / "icon_1024.png")

    white = mark_mask()
    white.save(BRAND / "mark_white_1024.png")
    recolour(white, GRAPHITE).save(BRAND / "mark_dark_1024.png")
    wordmark((255, 255, 255)).save(BRAND / "wordmark_white.png")
    wordmark(GRAPHITE).save(BRAND / "wordmark_dark.png")

    for bucket, px in LEGACY_SIZES.items():
        folder = RES / f"mipmap-{bucket}"
        folder.mkdir(parents=True, exist_ok=True)
        icon.resize((px, px), Image.LANCZOS).save(folder / "ic_launcher.png")

        canvas_px = FOREGROUND_SIZES[bucket]
        canvas = Image.new("RGBA", (canvas_px, canvas_px), (0, 0, 0, 0))
        glyph = white.resize((int(canvas_px * 0.56),) * 2, Image.LANCZOS)
        offset = (canvas_px - glyph.width) // 2
        canvas.alpha_composite(glyph, (offset, offset))
        canvas.save(folder / "ic_launcher_foreground.png")

    drawable = RES / "drawable-nodpi"
    drawable.mkdir(parents=True, exist_ok=True)
    monochrome = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    glyph = white.resize((242, 242), Image.LANCZOS)
    monochrome.alpha_composite(glyph, ((432 - 242) // 2,) * 2)
    monochrome.save(drawable / "ic_launcher_monochrome.png")

    splash = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    glyph = white.resize((384, 384), Image.LANCZOS)
    splash.alpha_composite(glyph, ((512 - 384) // 2,) * 2)
    splash.save(drawable / "splash_mark.png")

    print("brand assets built")


if __name__ == "__main__":
    main()
