#!/usr/bin/env python3
"""Arkada'nın simge ve açılış görsellerini üretir (DECISIONS D74).

Tek kaynak bu betik: çizim kodla tanımlı, çıktılar repoda durur. Simgeyi
değiştirmek için buradaki renk/biçimi düzenleyip yeniden çalıştırın:

    python3 scripts/brand/make_icons.py

Gerekenler: Python 3, Pillow, numpy. Yazı için Flutter SDK'daki Roboto
kullanılır (FLUTTER_ROOT ya da PATH'teki flutter'dan bulunur).

Üretilenler:
  Android  mipmap-*/ic_launcher*.png (eski simge + uyarlanır katmanlar +
           Android 13 tek renk katmanı), drawable-*/splash_logo.png
           (Android 7-11 açılışı), drawable-*/ic_stat_arkada.png (bildirim)
  Demo     android/app/src/demo/res: "DEMO" şeritli simge (yalnız
           ARKADA_DEMO_APP=true derlemesine girer)
  iOS      AppIcon.appiconset (saydamlıksız), LaunchImage.imageset
  Play     fastlane/metadata/android/<dil>/images/icon.png ve featureGraphic.png
"""

from __future__ import annotations

import json
import math
import os
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
RES = ROOT / "android/app/src/main/res"
DEMO_RES = ROOT / "android/app/src/demo/res"
IOS_ASSETS = ROOT / "ios/Runner/Assets.xcassets"
PLAY = ROOT / "fastlane/metadata/android"

# Uygulamanın pastel paleti (lib/app.dart AppColors) + simgeye özel tonlar.
PINK = (0xFF, 0x8F, 0xAB)
LAVENDER = (0xCD, 0xB4, 0xDB)
MINT = (0xB9, 0xFB, 0xC0)
CREAM = (0xFB, 0xF6, 0xEF)
INK = (0x4A, 0x3F, 0x55)
ROSE = (0xF2, 0x5C, 0x86)  # kalbin koyu pembesi: beyaz iğne üstünde seçilsin
WHITE = (0xFF, 0xFF, 0xFF)

SS = 4  # kenar yumuşatma için büyük çizip küçültme katsayısı

DENSITIES = {"mdpi": 1.0, "hdpi": 1.5, "xhdpi": 2.0, "xxhdpi": 3.0, "xxxhdpi": 4.0}


# --------------------------------------------------------------------------
# Yerleşim: çizimler birim karede ([0,1]x[0,1], görünen simge alanı) tarif
# edilir. Map, birim kareyi piksele çevirir; uyarlanır katmanlarda (108dp)
# görünen alan ortadaki 72dp'dir, birim kare oraya oturur.


class Map:
    def __init__(self, px: int, unit_px: float, offset_px: float):
        self.px = px
        self.s = unit_px
        self.o = offset_px

    @staticmethod
    def full(px: int) -> "Map":
        return Map(px, px, 0.0)

    @staticmethod
    def adaptive(px: int) -> "Map":
        return Map(px, px * 72 / 108, px * 18 / 108)

    def p(self, x: float, y: float) -> tuple[float, float]:
        return (self.o + x * self.s, self.o + y * self.s)

    def d(self, v: float) -> float:
        return v * self.s


def _canvas(px: int) -> Image.Image:
    return Image.new("RGBA", (px * SS, px * SS), (0, 0, 0, 0))


def _scaled(m: Map) -> Map:
    return Map(m.px * SS, m.s * SS, m.o * SS)


def _finish(img: Image.Image, px: int) -> Image.Image:
    return img.resize((px, px), Image.LANCZOS)


# --------------------------------------------------------------------------
# Parçalar


def gradient(size: tuple[int, int], m: Map) -> Image.Image:
    """Sol üstten (pembe) sağ alta (lavanta) çapraz geçiş."""
    w, h = size
    xs = (np.arange(w) + 0.5 - m.o) / m.s
    ys = (np.arange(h) + 0.5 - m.o) / m.s
    t = np.clip((xs[None, :] * 0.55 + ys[:, None] * 0.45), 0.0, 1.0)
    t = t * t * (3 - 2 * t)  # yumuşak geçiş
    a = np.array(PINK, dtype=np.float64)
    b = np.array(LAVENDER, dtype=np.float64)
    rgb = a[None, None, :] * (1 - t[..., None]) + b[None, None, :] * t[..., None]
    alpha = np.full((h, w, 1), 255.0)
    return Image.fromarray(np.concatenate([rgb, alpha], axis=2).astype(np.uint8), "RGBA")


def _bezier(p0, p1, p2, p3, n=96):
    pts = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        x = u**3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t**3 * p3[0]
        y = u**3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t**3 * p3[1]
        pts.append((x, y))
    return pts


def roads(img: Image.Image, m: Map) -> None:
    """Arka plandaki iki yumuşak 'harita yolu'."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for (p0, p1, p2, p3), width in (
        (((-0.3, 0.78), (0.25, 0.58), (0.65, 1.02), (1.3, 0.70)), 0.085),
        (((0.22, -0.3), (0.10, 0.35), (0.62, 0.55), (0.70, 1.3)), 0.06),
    ):
        pts = [m.p(*q) for q in _bezier(p0, p1, p2, p3)]
        d.line(pts, fill=(255, 255, 255, 70), width=max(1, round(m.d(width))), joint="curve")
    img.alpha_composite(layer)


PIN_CX, PIN_CY, PIN_R, PIN_TIP = 0.5, 0.41, 0.205, 0.80


def pin_polygon(m: Map, cx=PIN_CX, cy=PIN_CY, r=PIN_R, tip=PIN_TIP, n=180):
    """Konum iğnesi: üstte daire, altta sivri uç (iki teğet doğru)."""
    dist = tip - cy
    phi = math.acos(r / dist)  # aşağı yönden ölçülen teğet açısı
    pts = []
    # Sağ teğet noktasından başlayıp üstten dolaşarak sol teğet noktasına.
    start = math.pi / 2 - phi  # aşağı = +y = pi/2 (ekran koordinatı)
    sweep = 2 * math.pi - 2 * phi
    for i in range(n + 1):
        a = start - sweep * i / n
        pts.append(m.p(cx + r * math.cos(a), cy + r * math.sin(a)))
    pts.append(m.p(cx, tip))
    return pts


def heart_polygon(m: Map, cx: float, cy: float, size: float, n=200):
    pts = []
    for i in range(n):
        t = 2 * math.pi * i / n
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append(m.p(cx + x / 34 * size, cy - (y + 2.5) / 34 * size))
    return pts


def pin(img: Image.Image, m: Map, *, shadow=True) -> None:
    if shadow:
        sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(sh).polygon(
            [(x, y + m.d(0.018)) for x, y in pin_polygon(m)], fill=INK + (70,)
        )
        sh = sh.filter(ImageFilter.GaussianBlur(m.d(0.022)))
        img.alpha_composite(sh)
    d = ImageDraw.Draw(img)
    d.polygon(pin_polygon(m), fill=WHITE + (255,))
    d.polygon(heart_polygon(m, PIN_CX, PIN_CY, 0.25), fill=ROSE + (255,))


def friend_dot(img: Image.Image, m: Map) -> None:
    """Sağ altta ikinci bir arkadaş: beyaz halkalı nane rengi nokta."""
    d = ImageDraw.Draw(img)
    cx, cy = 0.76, 0.735
    for r, color in ((0.072, WHITE), (0.05, MINT)):
        x0, y0 = m.p(cx - r, cy - r)
        x1, y1 = m.p(cx + r, cy + r)
        d.ellipse((x0, y0, x1, y1), fill=color + (255,))


def font_path() -> str | None:
    roots = []
    if os.environ.get("FLUTTER_ROOT"):
        roots.append(Path(os.environ["FLUTTER_ROOT"]))
    exe = shutil.which("flutter")
    if exe:
        roots.append(Path(exe).resolve().parents[1])
    for r in roots:
        f = r / "bin/cache/artifacts/material_fonts/Roboto-Black.ttf"
        if f.exists():
            return str(f)
    return None


def _font(size_px: float, weight: str = "Black") -> ImageFont.ImageFont:
    fp = font_path()
    if fp:
        fp = fp.replace("Roboto-Black.ttf", f"Roboto-{weight}.ttf")
    if not fp:
        sys.exit("Roboto bulunamadı: FLUTTER_ROOT ayarlayın ya da flutter'ı PATH'e ekleyin.")
    return ImageFont.truetype(fp, max(1, round(size_px)))


def demo_pill(img: Image.Image, m: Map) -> None:
    """Demo derlemesini ayırt eden koyu 'DEMO' şeridi (güvenli alanın içinde)."""
    d = ImageDraw.Draw(img)
    x0, y0 = m.p(0.27, 0.715)
    x1, y1 = m.p(0.73, 0.865)
    d.rounded_rectangle((x0, y0, x1, y1), radius=(y1 - y0) / 2, fill=INK + (255,),
                        outline=WHITE + (255,), width=max(1, round(m.d(0.014))))
    f = _font(m.d(0.105))
    d.text(((x0 + x1) / 2, (y0 + y1) / 2), "DEMO", font=f, fill=WHITE + (255,), anchor="mm")


# --------------------------------------------------------------------------
# Bileşik görseller


def full_icon(px: int, *, demo=False, rounded=False, inset=0.0, alpha=True) -> Image.Image:
    """Tam dolu simge (iOS, Play, eski Android). rounded: köşeleri saydam."""
    big = px * SS
    m = Map(big, big * (1 - 2 * inset), big * inset)
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    bg = gradient((big, big), m)
    roads(bg, m)
    if rounded:
        mask = Image.new("L", (big, big), 0)
        x0, y0 = m.p(0, 0)
        x1, y1 = m.p(1, 1)
        ImageDraw.Draw(mask).rounded_rectangle((x0, y0, x1, y1), radius=m.d(0.22), fill=255)
        img.paste(bg, (0, 0), mask)
    else:
        img = bg
    if not demo:  # demoda şerit noktanın yerini alır
        friend_dot(img, m)
    pin(img, m)
    if demo:
        demo_pill(img, m)
    out = _finish(img, px)
    if not alpha:
        out = out.convert("RGB")
    return out


def adaptive_background(px: int) -> Image.Image:
    m = _scaled(Map.adaptive(px))
    img = gradient((m.px, m.px), m)
    roads(img, m)
    return _finish(img, px)


def adaptive_foreground(px: int, *, demo=False) -> Image.Image:
    m = _scaled(Map.adaptive(px))
    img = _canvas(px)
    if not demo:
        friend_dot(img, m)
    pin(img, m)
    if demo:
        demo_pill(img, m)
    return _finish(img, px)


def silhouette(px: int, m: Map) -> Image.Image:
    """Tek renk iğne, kalp oyuk (Android 13 temalı simge ve bildirim)."""
    big = _scaled(m)
    mask = Image.new("L", (big.px, big.px), 0)
    d = ImageDraw.Draw(mask)
    d.polygon(pin_polygon(big), fill=255)
    d.polygon(heart_polygon(big, PIN_CX, PIN_CY, 0.25), fill=0)
    img = Image.new("RGBA", (big.px, big.px), WHITE + (0,))
    img.putalpha(mask)
    return _finish(img, px)


def notification_icon(px: int) -> Image.Image:
    # Durum çubuğu simgesi 24dp: iğne 2dp kenar payıyla 20dp yüksekliğe oturur.
    top, bottom = PIN_CY - PIN_R, PIN_TIP
    s = px * (20 / 24) / (bottom - top)
    return silhouette(px, Map(px, s, px / 2 - (top + bottom) / 2 * s))


def feature_graphic(locale: str) -> Image.Image:
    w, h = 1024, 500
    big_w, big_h = w * SS, h * SS
    bg = gradient((big_w, big_h), Map(big_w, big_w, 0.0))
    roads(bg, Map(big_w, big_w * 0.75, big_w * 0.05))
    icon = full_icon(300, rounded=True).resize((300 * SS, 300 * SS), Image.LANCZOS)
    shadow = Image.new("RGBA", bg.size, (0, 0, 0, 0))
    sx, sy = 110 * SS, 100 * SS
    ImageDraw.Draw(shadow).rounded_rectangle(
        (sx, sy + 14 * SS, sx + 300 * SS, sy + 300 * SS + 14 * SS), radius=66 * SS,
        fill=INK + (90,))
    shadow = shadow.filter(ImageFilter.GaussianBlur(18 * SS))
    bg.alpha_composite(shadow)
    bg.alpha_composite(icon, (sx, sy))
    d = ImageDraw.Draw(bg)
    title = _font(118 * SS)
    tag = _font(44 * SS, "Medium")
    tagline = {"tr-TR": "Arkadaşların haritada", "en-US": "Your friends on the map"}[locale]
    tx = 470 * SS
    d.text((tx, 205 * SS), "Arkada", font=title, fill=INK + (255,), anchor="ls")
    d.text((tx, 290 * SS), tagline, font=tag, fill=INK + (255,), anchor="ls")
    return bg.resize((w, h), Image.LANCZOS).convert("RGB")


# --------------------------------------------------------------------------
# Yazma


def save(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, "PNG", optimize=True)
    print(f"  {path.relative_to(ROOT)} {img.size[0]}x{img.size[1]}")


ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<!-- scripts/brand/make_icons.py üretir (DECISIONS D74). -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/{fg}" />
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />
</adaptive-icon>
"""


def android() -> None:
    print("Android")
    for name, k in DENSITIES.items():
        mip = RES / f"mipmap-{name}"
        save(full_icon(round(48 * k), rounded=True, inset=2 / 48), mip / "ic_launcher.png")
        a = round(108 * k)
        save(adaptive_background(a), mip / "ic_launcher_background.png")
        save(adaptive_foreground(a), mip / "ic_launcher_foreground.png")
        save(silhouette(a, Map.adaptive(a)), mip / "ic_launcher_monochrome.png")
        save(full_icon(round(96 * k), rounded=True), RES / f"drawable-{name}/splash_logo.png")
        save(notification_icon(round(24 * k)), RES / f"drawable-{name}/ic_stat_arkada.png")
        dmip = DEMO_RES / f"mipmap-{name}"
        save(full_icon(round(48 * k), rounded=True, inset=2 / 48, demo=True),
             dmip / "ic_launcher_demo.png")
        save(adaptive_foreground(a, demo=True), dmip / "ic_launcher_demo_foreground.png")
    xml = RES / "mipmap-anydpi-v26/ic_launcher.xml"
    xml.parent.mkdir(parents=True, exist_ok=True)
    xml.write_text(ADAPTIVE_XML.replace("{fg}", "ic_launcher_foreground"))
    dxml = DEMO_RES / "mipmap-anydpi-v26/ic_launcher_demo.xml"
    dxml.parent.mkdir(parents=True, exist_ok=True)
    dxml.write_text(ADAPTIVE_XML.replace("{fg}", "ic_launcher_demo_foreground"))


def ios() -> None:
    print("iOS")
    icon_dir = IOS_ASSETS / "AppIcon.appiconset"
    contents = json.loads((icon_dir / "Contents.json").read_text())
    done = set()
    for entry in contents["images"]:
        fn = entry["filename"]
        if fn in done:
            continue
        done.add(fn)
        pt = float(entry["size"].split("x")[0])
        scale = int(entry["scale"].rstrip("x"))
        # App Store saydamlık kabul etmez: hepsi RGB.
        save(full_icon(round(pt * scale), alpha=False), icon_dir / fn)
    launch = IOS_ASSETS / "LaunchImage.imageset"
    for suffix, scale in (("", 1), ("@2x", 2), ("@3x", 3)):
        save(full_icon(96 * scale, rounded=True), launch / f"LaunchImage{suffix}.png")


def play() -> None:
    print("Play")
    icon = full_icon(512)
    for locale in ("tr-TR", "en-US"):
        images = PLAY / locale / "images"
        save(icon, images / "icon.png")
        save(feature_graphic(locale), images / "featureGraphic.png")


def main() -> None:
    android()
    ios()
    play()


if __name__ == "__main__":
    main()
