"""Holt das Logo von howeverto.me und erzeugt daraus die Android-App-Icons."""
import io
import json
import os
import sys
import urllib.request

from PIL import Image

SITE = "https://howeverto.me"
CANDIDATES = [
    f"{SITE}/wp-content/uploads/2026/11/unterwegs-icon-512.png",
    f"{SITE}/wp-content/uploads/2026/11/unterwegs-icon-512-300x300.png",
]
SIZES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}


def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": "unterwegs-build"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.read()


def site_icon_url():
    try:
        data = json.loads(fetch(f"{SITE}/wp-json/"))
        return data.get("site_icon_url") or None
    except Exception as e:  # noqa: BLE001
        print("wp-json nicht lesbar:", e)
        return None


def main():
    urls = CANDIDATES[:1] + [u for u in [site_icon_url()] if u] + CANDIDATES[1:]
    img = None
    for u in urls:
        try:
            img = Image.open(io.BytesIO(fetch(u))).convert("RGBA")
            print("Logo:", u, img.size)
            break
        except Exception as e:  # noqa: BLE001
            print("nicht geladen:", u, e)
    if img is None:
        print("::warning::Logo nicht gefunden – Standard-Icon bleibt")
        return 0

    # quadratisch zuschneiden
    w, h = img.size
    s = min(w, h)
    img = img.crop(((w - s) // 2, (h - s) // 2, (w - s) // 2 + s, (h - s) // 2 + s))

    res = "android/app/src/main/res"
    for density, px in SIZES.items():
        d = f"{res}/mipmap-{density}"
        os.makedirs(d, exist_ok=True)
        img.resize((px, px), Image.LANCZOS).save(f"{d}/ic_launcher.png")
    # vom Template evtl. erzeugte Adaptive-Icon-Definition entfernen, damit unser Bild gilt
    for root, _, files in os.walk(res):
        for f in files:
            if root.endswith("mipmap-anydpi-v26") and f.startswith("ic_launcher"):
                os.remove(os.path.join(root, f))
    print("App-Icons erzeugt")
    return 0


if __name__ == "__main__":
    sys.exit(main())
