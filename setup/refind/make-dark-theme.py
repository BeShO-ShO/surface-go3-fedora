#!/usr/bin/env python3
"""Build the minimal-taichi-dark rEFInd theme from upstream minimal-taichi
(github.com/astra-sparkle/minimal-taichi, itself based on rEFInd-minimal).

  make-dark-theme.py <upstream-dir> <out-dir> [bgrt.bmp]

- background: black, screen-sized, with the firmware's own boot logo (ACPI BGRT)
  at the firmware's offsets, so the menu matches the splash and the Windows handoff.
- OS icons: colours inverted (white on black), scaled to 208 px, on a 540 px canvas near the
  bottom so the glyph sits below the firmware logo.
- tool icons: inverted, plus a generated func_hidden (upstream has none; rEFInd would show its
  stock orange icon).  selection_big: small white triangle under the chosen icon.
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
    """func_hidden (the 'hidden tags' tool) in upstream's style: black line art, 30 px circle at
    9..39 on 48 px, ~1.3 px stroke. Upstream has no func_hidden, so without it rEFInd falls
    back to its stock orange recycle icon. Drawn 8x and downsampled; inverted like the rest."""
    S = 8
    im = Image.new("RGBA", (48 * S, 48 * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    k, w = (0, 0, 0, 255), round(1.3 * S)
    d.ellipse([9 * S, 9 * S, 39 * S - 1, 39 * S - 1], outline=k, width=w)          # outer ring
    # eye: two r=11 arcs centred 6 px above/below the middle, meeting at (24 +- 9.2, 24)
    d.arc([13 * S, 19 * S, 35 * S, 41 * S], 213, 327, fill=k, width=w)              # top lid
    d.arc([13 * S, 7 * S, 35 * S, 29 * S], 33, 147, fill=k, width=w)                # bottom lid
    d.ellipse([21 * S, 21 * S, 27 * S, 27 * S], fill=k)                             # pupil
    d.line([16 * S, 32 * S, 32 * S, 16 * S], fill=(0, 0, 0, 0), width=w * 3)         # gap round the slash
    d.line([16 * S, 32 * S, 32 * S, 16 * S], fill=k, width=w)                        # slash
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
    ImageDraw.Draw(sel).polygon([(261, 534), (270, 524), (279, 534)], fill=(255, 255, 255, 220))
    sel.save(out / "selection_big.png", optimize=True)
    shutil.copy(src / "selection_small.png", out / "selection_small.png")

    (out / "theme.conf").write_text(
        "# minimal-taichi-dark: black background matching the firmware (BGRT) boot logo\n"
        "hideui singleuser,safemode,hwtest,arrows,editor,badges\n"
        "icons_dir themes/minimal-taichi-dark/icons\n"
        "banner themes/minimal-taichi-dark/background.png\n"
        "banner_scale fillscreen\n"
        "big_icon_size 540\n"
        "selection_big   themes/minimal-taichi-dark/selection_big.png\n"
        "selection_small themes/minimal-taichi-dark/selection_small.png\n")

if __name__ == "__main__":
    main(*sys.argv[1:4])
