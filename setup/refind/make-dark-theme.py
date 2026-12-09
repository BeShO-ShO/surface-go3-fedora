#!/usr/bin/env python3
"""Build the minimal-taichi-dark rEFInd theme from upstream minimal-taichi
(github.com/astra-sparkle/minimal-taichi, itself based on rEFInd-minimal).

  make-dark-theme.py <upstream-dir> <out-dir> [bgrt.bmp]

- background: black, screen-sized, with the firmware's own boot logo (ACPI BGRT)
  at the firmware's offsets, so the menu matches the splash and the Windows handoff.
- OS icons: colours inverted (white on black), scaled to 208 px, on a 540 px canvas near the
  bottom so the glyph sits below the firmware logo.
- tool icons: inverted, plus a generated func_hidden: two circular arrows (upstream has none;
  rEFInd would show its stock orange icon).  selection_big: white triangle under the chosen icon
  (26x14 px, twice the area of the original).  font: rEFInd's Liberation Mono 28 for the
  "Boot <OS>" label and the countdown (the built-in 12 pt font is tiny at 1920x1280; the bundled
  ubuntu-mono-28.png is broken: its glyphs don't line up with rEFInd's 17 px cells).
The upstream theme has no licence file, so this repo ships only this generator.
"""
import sys, shutil
from pathlib import Path
from PIL import Image, ImageDraw, ImageOps

SCREEN = (1920, 1280)
BIG, GLYPH, GLYPH_POS = 540, 208, (166, 357)   # 128 px upstream icon scaled 1.625x

def invert(im):
    im = im.convert("RGBA")
    r, g, b, a = im.split()
    rgb = ImageOps.invert(Image.merge("RGB", (r, g, b)))
    return Image.merge("RGBA", (*rgb.split(), a))

def hidden_icon():
    """func_hidden (the 'hidden tags' tool): two curved arrows chasing each other round a circle,
    like rEFInd's stock icon but as thin black line art at the size of upstream's tool icons
    (9..39 on 48 px). Upstream has no func_hidden, so without it rEFInd falls back to its stock
    orange recycle icon. Drawn 8x and downsampled; inverted to white like the rest."""
    import math
    S, c, r = 8, 24 * 8, 12 * 8
    im = Image.new("RGBA", (48 * S, 48 * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    k, w = (0, 0, 0, 255), round(1.6 * S)
    for start in (200, 20):                      # upper and lower arc, clockwise (PIL angles, y down)
        end = start + 130
        d.arc([c - r, c - r, c + r, c + r], start, end - 6, fill=k, width=w)
        t = math.radians(end)
        px, py = c + r * math.cos(t), c + r * math.sin(t)          # arrow tip region on the circle
        tx, ty = -math.sin(t), math.cos(t)                          # clockwise tangent
        rx, ry = math.cos(t), math.sin(t)                           # outward radial
        L, H = 6.5 * S, 4.5 * S                                     # head length, half-width
        tip = (px + tx * L * 0.55, py + ty * L * 0.55)
        base = (px - tx * L * 0.45, py - ty * L * 0.45)
        d.polygon([tip, (base[0] + rx * H, base[1] + ry * H), (base[0] - rx * H, base[1] - ry * H)], fill=k)
    return im.resize((48, 48), Image.LANCZOS)

def main(src, out, bgrt=None):
    src, out = Path(src), Path(out)
    if out.exists():
        shutil.rmtree(out)
    (out / "icons").mkdir(parents=True)

    bg = Image.new("L", SCREEN, 0)
    sysfs = Path("/sys/firmware/acpi/bgrt")
    if bgrt and Path(bgrt).exists():
        logo = Image.open(bgrt).convert("L")
        x = int((sysfs / "xoffset").read_text()); y = int((sysfs / "yoffset").read_text())
        bg.paste(logo, (x, y))
    bg.save(out / "background.png", optimize=True)

    for p in sorted((src / "icons").glob("*.png")):
        im = invert(Image.open(p))
        if p.name.startswith("os_"):
            canvas = Image.new("RGBA", (BIG, BIG), (0, 0, 0, 0))
            canvas.paste(im.resize((GLYPH, GLYPH), Image.LANCZOS), GLYPH_POS)
            im = canvas
        im.save(out / "icons" / p.name, optimize=True)
    if not (src / "icons" / "func_hidden.png").exists():
        invert(hidden_icon()).save(out / "icons" / "func_hidden.png", optimize=True)

    sel = Image.new("RGBA", (BIG, BIG), (0, 0, 0, 0))
    ImageDraw.Draw(sel).polygon([(257, 538), (270, 524), (283, 538)], fill=(255, 255, 255, 230))
    sel.save(out / "selection_big.png", optimize=True)
    shutil.copy(src / "selection_small.png", out / "selection_small.png")
    font = Path("/usr/share/rEFInd/fonts/liberation-mono-regular-28.png")
    if font.exists():
        shutil.copy(font, out / "font.png")

    (out / "theme.conf").write_text(
        "# minimal-taichi-dark: black background matching the firmware (BGRT) boot logo\n"
        "hideui singleuser,safemode,hwtest,arrows,editor,badges\n"
        "icons_dir themes/minimal-taichi-dark/icons\n"
        "banner themes/minimal-taichi-dark/background.png\n"
        "banner_scale fillscreen\n"
        "big_icon_size 540\n"
        "selection_big   themes/minimal-taichi-dark/selection_big.png\n"
        "selection_small themes/minimal-taichi-dark/selection_small.png\n"
        + ("font themes/minimal-taichi-dark/font.png\n" if (out / "font.png").exists() else ""))

if __name__ == "__main__":
    main(*sys.argv[1:4])
