#!/usr/bin/env python3
"""Render the PhoneBox app icon as an iOS AppIcon set.

The artwork mirrors tools/make-icon.ps1 in the upstream repo (the Android launcher
icon'), so the iOS home-screen icon looks like the rest of the project. iOS masks the
corners itself, so the background is drawn full-bleed and the PNGs stay opaque.
"""
import json
import os
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "AppIcon.appiconset")
OUT = os.path.abspath(OUT)

BG = (15, 19, 24, 255)          # #0F1318
FG = (232, 236, 241, 255)       # #E8ECF1
TEAL = (45, 212, 191, 255)      # #2DD4BF
GREEN = (118, 185, 0, 255)      # #76B900
PURPLE = (167, 139, 250, 255)   # #A78BFA
AMBER = (245, 158, 11, 255)     # #F59E0B

S = 8  # supersampling factor


def render(size: int) -> Image.Image:
    k = size / 256.0 * S
    W = size * S
    img = Image.new("RGBA", (W, W), BG)
    d = ImageDraw.Draw(img)

    def rect(x, y, w, h, color, radius=0, width=0):
        box = [x * k, y * k, (x + w) * k, (y + h) * k]
        if width:
            d.rounded_rectangle(box, radius=radius * k, outline=color, width=int(width * k))
        else:
            d.rounded_rectangle(box, radius=radius * k, fill=color)

    # screen frame with the three bars and the clock dot inside
    rect(44, 62, 168, 116, FG, radius=16, width=11)
    rect(70, 136, 20, 24, TEAL)
    rect(100, 108, 20, 52, GREEN)
    rect(130, 124, 20, 36, PURPLE)
    d.ellipse([164 * k, 92 * k, (164 + 28) * k, (92 + 28) * k], fill=AMBER)
    # stand
    rect(118, 178, 20, 18, FG)
    rect(88, 196, 80, 12, FG)

    return img.resize((size, size), Image.LANCZOS)


# (idiom, size in points, scale, filename)
SPECS = [
    ("iphone", 20, 2, "icon-20@2x.png"),
    ("iphone", 20, 3, "icon-20@3x.png"),
    ("iphone", 29, 2, "icon-29@2x.png"),
    ("iphone", 29, 3, "icon-29@3x.png"),
    ("iphone", 40, 2, "icon-40@2x.png"),
    ("iphone", 40, 3, "icon-40@3x.png"),
    ("iphone", 60, 2, "icon-60@2x.png"),
    ("iphone", 60, 3, "icon-60@3x.png"),
    ("ipad", 20, 1, "icon-20.png"),
    ("ipad", 20, 2, "icon-20@2x-ipad.png"),
    ("ipad", 29, 1, "icon-29.png"),
    ("ipad", 29, 2, "icon-29@2x-ipad.png"),
    ("ipad", 40, 1, "icon-40.png"),
    ("ipad", 40, 2, "icon-40@2x-ipad.png"),
    ("ipad", 76, 1, "icon-76.png"),
    ("ipad", 76, 2, "icon-76@2x.png"),
    ("ipad", 83.5, 2, "icon-83.5@2x.png"),
    ("ios-marketing", 1024, 1, "icon-1024.png"),
]

os.makedirs(OUT, exist_ok=True)
cache = {}
images = []
for idiom, pt, scale, name in SPECS:
    px = int(round(pt * scale))
    if px not in cache:
        cache[px] = render(px)
    cache[px].save(os.path.join(OUT, name), "PNG")
    images.append({
        "filename": name,
        "idiom": idiom,
        "scale": f"{scale}x" if scale != 1 else "1x",
        "size": (f"{pt:g}x{pt:g}"),
    })

with open(os.path.join(OUT, "Contents.json"), "w") as fh:
    json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, fh, indent=2)
    fh.write("\n")

with open(os.path.join(os.path.dirname(OUT), "Contents.json"), "w") as fh:
    json.dump({"info": {"author": "xcode", "version": 1}}, fh, indent=2)
    fh.write("\n")

print("wrote", len(SPECS), "icons to", OUT)
