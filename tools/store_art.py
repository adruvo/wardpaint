"""Lays the Wardpaint logo over the raw store pictures rendered by tools/store_art.gd.

Reads out/store/raw/<composition>_<w>x<h>.png and writes the Steamworks store and library
art to store/ (docs/store.md has the list and the rules each size follows). The logo is the
game's own sun motif from the ornament atlas and the word mark set in Grenze Gotisch (OFL,
assets/fonts). Also writes store/checks/small_capsule_120.png: the small capsule shrunk to
120 px wide, the size at which Steam shows it in lists, to judge whether the name still reads.

Run: python tools/store_art.py   (after the Godot half of tools\\store_art.cmd)
"""

from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "out" / "store" / "raw"
OUT = ROOT / "store"
FONT = ROOT / "assets" / "fonts" / "GrenzeGotisch-Variable.ttf"
ATLAS = ROOT / "assets" / "textures" / "ornament" / "ornament_atlas.png"
ATLAS_GRID = 8
SUN_CELL = 0
NAME = "Wardpaint"
LIMEWASH = (242, 238, 227)
NIGHT = (11, 15, 26)
FOLK_RED = (179, 38, 46)

# (output name, composition, raw size, layout). Layouts: "logo_left", "logo_fill" (the
# logo as large as the height allows), "logo_bottom", "background", "plain" (no text, the
# library hero), "logo_only" (transparent, the library logo).
ASSETS = [
    ("header_capsule_920x430.png", "key", (920, 430), "logo_left"),
    ("small_capsule_462x174.png", "key", (462, 174), "logo_fill"),
    ("main_capsule_1232x706.png", "key", (1232, 706), "logo_left"),
    ("vertical_capsule_748x896.png", "key", (748, 896), "logo_bottom"),
    ("library_capsule_600x900.png", "key", (600, 900), "logo_bottom"),
    ("page_background_1438x810.png", "key", (1438, 810), "background"),
    ("library_hero_3840x1240.png", "key", (3840, 1240), "plain"),
    ("library_logo_1280x720.png", None, (1280, 720), "logo_only"),
]


def sun_mask(size: int) -> Image.Image:
    """The sun ward motif as a smooth alpha mask of size x size."""
    atlas = Image.open(ATLAS).convert("RGB")
    cell = atlas.width // ATLAS_GRID
    x = (SUN_CELL % ATLAS_GRID) * cell
    y = (SUN_CELL // ATLAS_GRID) * cell
    distance = atlas.crop((x, y, x + cell, y + cell)).getchannel("R")
    distance = distance.resize((size, size), Image.Resampling.BICUBIC)
    # The distance field is 0.5 on the edge; a narrow ramp round it keeps the edge smooth.
    return distance.point(lambda v: max(0, min(255, (v - 118) * 255 // 20)))


def word_mask(height: int) -> Image.Image:
    """The name set in Grenze Gotisch, as an alpha mask whose letters are height px tall."""
    font = ImageFont.truetype(str(FONT), height)
    try:
        font.set_variation_by_axes([800])
    except OSError:
        pass
    left, top, right, bottom = font.getbbox(NAME)
    mask = Image.new("L", (right - left + 8, bottom - top + 8), 0)
    ImageDraw.Draw(mask).text((4 - left, 4 - top), NAME, font=font, fill=255)
    return mask


def logo(width: int) -> Image.Image:
    """The logo (sun over the word mark) as RGBA, width px wide, with a soft dark halo so it
    reads on snow and on night sky alike."""
    word = word_mask(200)
    sun_size = int(word.height * 1.05)
    gap = int(word.height * 0.04)
    canvas_w = word.width
    canvas_h = sun_size + gap + word.height
    alpha = Image.new("L", (canvas_w, canvas_h), 0)
    alpha.paste(sun_mask(sun_size), ((canvas_w - sun_size) // 2, 0))
    alpha.paste(word, (0, sun_size + gap), word)
    scale = width / canvas_w
    alpha = alpha.resize((width, max(1, int(canvas_h * scale))), Image.Resampling.LANCZOS)
    pad = max(4, width // 14)
    padded = Image.new("L", (alpha.width + pad * 2, alpha.height + pad * 2), 0)
    padded.paste(alpha, (pad, pad))
    halo = padded.filter(ImageFilter.GaussianBlur(pad * 0.45)).point(lambda v: min(255, v * 2))
    halo = halo.point(lambda v: v * 200 // 255)
    out = Image.new("RGBA", padded.size, NIGHT + (0,))
    shadow = Image.new("RGBA", padded.size, NIGHT + (255,))
    shadow.putalpha(halo)
    out = Image.alpha_composite(out, shadow)
    paint = Image.new("RGBA", padded.size, LIMEWASH + (255,))
    paint.putalpha(padded)
    return Image.alpha_composite(out, paint)


def shade(image: Image.Image, side: str, strength: float) -> Image.Image:
    """Darkens one side of the picture with a smooth ramp, so the logo has calm ground."""
    w, h = image.size
    # linear_gradient runs black at the top to white at the bottom.
    if side == "left":
        line = Image.linear_gradient("L").rotate(-90).resize((w, h))
    elif side == "bottom":
        line = Image.linear_gradient("L").resize((w, h))
    else:
        raise ValueError(f"unknown side {side}")
    ramp = line.point(lambda v: int(((v / 255.0) ** 1.8) * 255 * strength))
    dark = Image.new("RGB", (w, h), NIGHT)
    return Image.composite(dark, image.convert("RGB"), ramp)


def place(image: Image.Image, mark: Image.Image, x: int, y: int) -> Image.Image:
    base = image.convert("RGBA")
    base.alpha_composite(mark, (max(0, x), max(0, y)))
    return base.convert("RGB")


def compose(raw: Image.Image | None, size: tuple[int, int], layout: str) -> Image.Image:
    w, h = size
    if layout == "logo_only":
        mark = logo(int(w * 0.62))
        canvas = Image.new("RGBA", size, NIGHT + (0,))
        canvas.alpha_composite(mark, ((w - mark.width) // 2, (h - mark.height) // 2))
        return canvas
    assert raw is not None
    if layout == "plain":
        return raw.convert("RGB")
    if layout == "background":
        # Valve: a background is ambience behind the page, low in contrast and detail.
        calm = raw.convert("RGB").filter(ImageFilter.GaussianBlur(6))
        return Image.blend(Image.new("RGB", size, NIGHT), calm, 0.45)
    if layout == "logo_left":
        image = shade(raw, "left", 0.85)
        mark = logo(int(w * 0.40))
        return place(image, mark, int(w * 0.03), (h - mark.height) // 2)
    if layout == "logo_fill":
        image = shade(raw, "left", 0.9)
        mark = logo(int(w * 0.50))
        if mark.height > h:
            mark = mark.resize((int(mark.width * h / mark.height), h), Image.Resampling.LANCZOS)
        return place(image, mark, int(w * 0.02), (h - mark.height) // 2)
    if layout == "logo_bottom":
        image = shade(raw, "bottom", 0.9)
        mark = logo(int(w * 0.82))
        return place(image, mark, (w - mark.width) // 2, h - mark.height - int(h * 0.03))
    raise ValueError(f"unknown layout {layout}")


def main() -> int:
    OUT.mkdir(exist_ok=True)
    (OUT / "checks").mkdir(exist_ok=True)
    failed = False
    for name, composition, size, layout in ASSETS:
        raw = None
        if composition is not None:
            path = RAW / f"{composition}_{size[0]}x{size[1]}.png"
            if not path.exists():
                print(f"store_art: missing {path}", file=sys.stderr)
                failed = True
                continue
            raw = Image.open(path)
            if raw.size != size:
                print(f"store_art: {path} is {raw.size}, expected {size}", file=sys.stderr)
                failed = True
                continue
        image = compose(raw, size, layout)
        if image.size != size:
            print(f"store_art: {name} came out {image.size}", file=sys.stderr)
            failed = True
            continue
        image.save(OUT / name, optimize=True)
        print(f"store_art: store/{name}")
    small = OUT / "small_capsule_462x174.png"
    if small.exists():
        check = Image.open(small).resize((120, 45), Image.Resampling.LANCZOS)
        check.save(OUT / "checks" / "small_capsule_120.png")
        check.resize((480, 180), Image.Resampling.NEAREST).save(
            OUT / "checks" / "small_capsule_120_x4.png"
        )
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
