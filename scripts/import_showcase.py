"""Import the eight supplied showcase thumbnails into bundled assets.

Source: ``thumbnails/`` (originals kept untouched).
Output: ``assets/samples/showcase/*.jpg`` at 1280x720, quality 84.

Mapping is by actual content, not filename order:

| Source | Slug | Style shown |
| --- | --- | --- |
| 1.jpeg | comparison | $1 vs $100,000 comparison |
| Gemini_...6ldvbg... | mystery | "He never came back" mystery |
| Gemini_...8dl1i1... | growth | "More clicks instantly" growth |
| Gemini_...8ojw4o... | gaming-reaction | "Too loud?!" reaction |
| Gemini_...d1autq... | science | "Impossible?" explainer |
| Gemini_...d7hjox... | gaming-comparison | "Same result?!" comparison |
| Gemini_...evj8rs... | tech-review | "Don't buy it yet" review |
| Gemini_...r2v6e5... | finance | "$40B lie" finance exposé |

Run: ``python scripts/import_showcase.py``.
"""

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "thumbnails"
DST = ROOT / "assets" / "samples" / "showcase"
TARGET = (1280, 720)

MAPPING = {
    "1.jpeg": "comparison",
    "Gemini_Generated_Image_6ldvbg6ldvbg6ldv.jpeg": "mystery",
    "Gemini_Generated_Image_8dl1i18dl1i18dl1.jpeg": "growth",
    "Gemini_Generated_Image_8ojw4o8ojw4o8ojw.jpeg": "gaming-reaction",
    "Gemini_Generated_Image_d1autqd1autqd1au.jpeg": "science",
    "Gemini_Generated_Image_d7hjoxd7hjoxd7hj.jpeg": "gaming-comparison",
    "Gemini_Generated_Image_evj8rsevj8rsevj8.jpeg": "tech-review",
    "Gemini_Generated_Image_r2v6e5r2v6e5r2v6.jpeg": "finance",
}


def main() -> None:
    DST.mkdir(parents=True, exist_ok=True)
    for old in DST.glob("*.jpg"):
        old.unlink()
    for name, slug in MAPPING.items():
        source = SRC / name
        if not source.exists():
            raise SystemExit(f"missing supplied thumbnail: {source}")
        image = Image.open(source).convert("RGB")
        width, height = image.size
        scale = max(TARGET[0] / width, TARGET[1] / height)
        resized = image.resize(
            (round(width * scale), round(height * scale)), Image.LANCZOS
        )
        left = (resized.width - TARGET[0]) // 2
        top = (resized.height - TARGET[1]) // 2
        resized.crop(
            (left, top, left + TARGET[0], top + TARGET[1])
        ).save(DST / f"{slug}.jpg", quality=84, optimize=True, progressive=True)
        print(f"{slug}: {image.size} -> {TARGET}")


if __name__ == "__main__":
    main()
