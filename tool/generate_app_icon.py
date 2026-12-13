#!/usr/bin/env python3
"""Generate Faiz-ul-Kitab launcher / web / iOS icons.

Design: a gold calligraphic Arabic letter "feh" (ف, for Faiz) rising above
an open book with cream pages, on deep green (#0B5D3B) with a fine gold
inner border. Drawn programmatically with Pillow at 4x and downscaled.

The ف glyph is rendered from the bundled Amiri-Bold.ttf (SIL OFL 1.1,
assets/fonts/Amiri-OFL.txt) so the script is reproducible from the repo:
    python3 tool/generate_app_icon.py
Requires: Pillow (pip install pillow).
"""

import math
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT_PATH = os.path.join(ROOT, "assets", "fonts", "Amiri-Bold.ttf")

GREEN = (11, 93, 59)        # #0B5D3B
GREEN_DARK = (7, 66, 41)    # #074229
GREEN_LIGHT = (18, 122, 78)  # #127A4E
GOLD = (201, 162, 39)       # #C9A227
GOLD_LIGHT = (232, 197, 106)
CREAM = (250, 243, 222)
CREAM_SHADE = (238, 226, 196)

S = 4096  # master canvas, downscaled to each target size


def _lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def _background(size):
    """Deep green with a soft radial glow behind the motif."""
    img = Image.new("RGB", (size, size), GREEN_DARK)
    px = img.load()
    cx = cy = size / 2
    max_d = math.hypot(cx, cy)
    step = 8
    small = Image.new("RGB", (size // step, size // step))
    sp = small.load()
    for y in range(size // step):
        for x in range(size // step):
            d = math.hypot(x * step - cx, y * step - cy * 0.92) / max_d
            t = max(0.0, 1.0 - d * 1.55)
            sp[x, y] = _lerp(GREEN_DARK, GREEN_LIGHT, t * t)
    img = small.resize((size, size), Image.BICUBIC)
    return img


def _bezier(p0, p1, p2, p3, n=60):
    pts = []
    for i in range(n + 1):
        t = i / n
        mt = 1 - t
        x = mt**3 * p0[0] + 3 * mt**2 * t * p1[0] + 3 * mt * t**2 * p2[0] + t**3 * p3[0]
        y = mt**3 * p0[1] + 3 * mt**2 * t * p1[1] + 3 * mt * t**2 * p2[1] + t**3 * p3[1]
        pts.append((x, y))
    return pts


def _draw_book(draw, cx, top, width, height):
    """Open book: gold cover slightly larger than the cream pages."""
    hw = width / 2
    # Cover (gold) peeking out below/behind the pages.
    for sign in (-1, 1):
        outer_top = (cx + sign * hw, top + height * 0.10)
        outer_bot = (cx + sign * hw, top + height * 0.86)
        spine_bot = (cx, top + height)
        spine_top = (cx, top + height * 0.20)
        pts = (
            _bezier(spine_top, (cx + sign * hw * 0.45, top - height * 0.06),
                    (cx + sign * hw * 0.85, top + height * 0.02), outer_top)
            + _bezier(outer_top, (cx + sign * hw * 1.0, top + height * 0.5),
                      (cx + sign * hw * 1.0, top + height * 0.7), outer_bot)
            + _bezier(outer_bot, (cx + sign * hw * 0.55, top + height * 0.80),
                      (cx + sign * hw * 0.25, top + height * 0.92), spine_bot)
            + _bezier(spine_bot, (cx, top + height * 0.7),
                      (cx, top + height * 0.45), spine_top)
        )
        draw.polygon(pts, fill=GOLD)
    # Pages (cream), inset from the cover.
    inset = width * 0.045
    for sign in (-1, 1):
        pw_ = hw - inset
        p_top = top + height * 0.045
        outer_top = (cx + sign * pw_, p_top + height * 0.10)
        outer_bot = (cx + sign * pw_, p_top + height * 0.80)
        spine_bot = (cx, p_top + height * 0.93)
        spine_top = (cx, p_top + height * 0.19)
        pts = (
            _bezier(spine_top, (cx + sign * pw_ * 0.45, p_top - height * 0.05),
                    (cx + sign * pw_ * 0.85, p_top + height * 0.02), outer_top)
            + _bezier(outer_top, (cx + sign * pw_, p_top + height * 0.5),
                      (cx + sign * pw_, p_top + height * 0.65), outer_bot)
            + _bezier(outer_bot, (cx + sign * pw_ * 0.55, p_top + height * 0.74),
                      (cx + sign * pw_ * 0.25, p_top + height * 0.86), spine_bot)
            + _bezier(spine_bot, (cx, p_top + height * 0.65),
                      (cx, p_top + height * 0.42), spine_top)
        )
        draw.polygon(pts, fill=CREAM)
        # Faint text lines following the page curve.
        for i, frac in enumerate((0.34, 0.50, 0.66)):
            y0 = p_top + height * frac
            line = _bezier(
                (cx + sign * pw_ * 0.16, y0 + height * 0.035),
                (cx + sign * pw_ * 0.45, y0 - height * 0.045),
                (cx + sign * pw_ * 0.70, y0 - height * 0.02),
                (cx + sign * pw_ * 0.86, y0 + height * 0.045),
                n=40,
            )
            draw.line(line, fill=CREAM_SHADE, width=int(S * 0.011))
    # Spine shadow line.
    draw.line(
        [(cx, top + height * 0.24), (cx, top + height * 0.95)],
        fill=CREAM_SHADE, width=int(S * 0.008),
    )


def _draw_feh(img, cx, cy, font_size):
    """Gold ف with a soft darker offset for depth."""
    font = ImageFont.truetype(FONT_PATH, font_size)
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.text((cx, cy + font_size * 0.012), "ف", font=font, anchor="mm",
           fill=GREEN_DARK + (160,))
    d.text((cx, cy), "ف", font=font, anchor="mm", fill=GOLD_LIGHT + (255,))
    img.alpha_composite(layer)


def _diamond(draw, cx, cy, r, fill):
    draw.polygon([(cx, cy - r), (cx + r * 0.62, cy), (cx, cy + r),
                  (cx - r * 0.62, cy)], fill=fill)


def render_master(with_background=True, with_border=True, motif_scale=1.0):
    """1024-space design scaled to the S master canvas."""
    u = S / 1024.0
    if with_background:
        img = _background(S).convert("RGBA")
    else:
        img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    if with_border:
        inset = 46 * u
        draw.rounded_rectangle(
            [inset, inset, S - inset, S - inset], radius=92 * u,
            outline=GOLD + (255,), width=int(7 * u))
        inset2 = 66 * u
        draw.rounded_rectangle(
            [inset2, inset2, S - inset2, S - inset2], radius=76 * u,
            outline=GOLD + (110,), width=int(3 * u))

    # Motif centred; motif_scale < 1 keeps it inside the adaptive-icon
    # safe zone / maskable crop.
    cx = S / 2
    feh_cy = S * (0.5 + (0.335 - 0.5) * motif_scale)
    book_top = S * (0.5 + (0.545 - 0.5) * motif_scale)
    book_w = S * 0.60 * motif_scale
    book_h = S * 0.30 * motif_scale
    _draw_book(draw, cx, book_top, book_w, book_h)
    _draw_feh(img, cx, feh_cy, int(S * 0.52 * motif_scale))
    draw = ImageDraw.Draw(img)
    # Small gold diamonds flanking the book.
    for sign in (-1, 1):
        _diamond(draw, cx + sign * S * 0.375 * motif_scale,
                 S * (0.5 + (0.665 - 0.5) * motif_scale),
                 S * 0.020 * motif_scale, GOLD + (255,))
    return img


def save(img, path, size, flatten=False):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    out = img.resize((size, size), Image.LANCZOS)
    if flatten:
        bg = Image.new("RGB", (size, size), GREEN)
        bg.paste(out, mask=out.split()[3])
        out = bg
    out.save(path, "PNG")
    print(f"{os.path.relpath(path, ROOT)}  {size}x{size}")


def main():
    full = render_master(with_background=True, with_border=True)
    # Adaptive foreground: transparent, motif inside the ~66% safe zone.
    foreground = render_master(with_background=False, with_border=False,
                               motif_scale=0.72)
    # Maskable web icon: full bleed, motif kept away from the crop edge.
    maskable = render_master(with_background=True, with_border=False,
                             motif_scale=0.78)

    # Android legacy mipmaps.
    for density, size in [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
                          ("xxhdpi", 144), ("xxxhdpi", 192)]:
        save(full, os.path.join(
            ROOT, "android/app/src/main/res", f"mipmap-{density}",
            "ic_launcher.png"), size)
    # Android adaptive icon foreground (432 = 108dp @ xxxhdpi).
    save(foreground, os.path.join(
        ROOT, "android/app/src/main/res/drawable-xxxhdpi",
        "ic_launcher_foreground.png"), 432)
    # 512 master for future use (store listing, etc.).
    save(full, os.path.join(ROOT, "assets/icon/app_icon_512.png"), 512)
    # Web.
    save(full, os.path.join(ROOT, "web/icons/Icon-192.png"), 192)
    save(full, os.path.join(ROOT, "web/icons/Icon-512.png"), 512)
    save(maskable, os.path.join(ROOT, "web/icons/Icon-maskable-192.png"), 192)
    save(maskable, os.path.join(ROOT, "web/icons/Icon-maskable-512.png"), 512)
    save(full, os.path.join(ROOT, "web/favicon.png"), 32)
    # iOS (no alpha allowed in the app icon set).
    ios = os.path.join(ROOT, "ios/Runner/Assets.xcassets/AppIcon.appiconset")
    for name, size in [
        ("Icon-App-20x20@1x.png", 20), ("Icon-App-20x20@2x.png", 40),
        ("Icon-App-20x20@3x.png", 60), ("Icon-App-29x29@1x.png", 29),
        ("Icon-App-29x29@2x.png", 58), ("Icon-App-29x29@3x.png", 87),
        ("Icon-App-40x40@1x.png", 40), ("Icon-App-40x40@2x.png", 80),
        ("Icon-App-40x40@3x.png", 120), ("Icon-App-60x60@2x.png", 120),
        ("Icon-App-60x60@3x.png", 180), ("Icon-App-76x76@1x.png", 76),
        ("Icon-App-76x76@2x.png", 152), ("Icon-App-83.5x83.5@2x.png", 167),
        ("Icon-App-1024x1024@1x.png", 1024),
    ]:
        save(full, os.path.join(ios, name), size, flatten=True)


if __name__ == "__main__":
    main()
