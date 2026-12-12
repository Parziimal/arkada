#!/usr/bin/env python3
"""Ekran görüntüsünde harita gerçekten çizilmiş mi? (piksel analizi)

Ekranın orta bandına (üst/alt düğmelerden uzak) bakar: yalnızca krem zemin
rengi varsa karolar gelmemiştir; yollar (beyaz), binalar (lavanta), su (mavi),
park (yeşil) gibi renkler belirgin bir alan kaplıyorsa harita çizilmiştir.

Kullanım: map_check.py <ekran.png> [--theme pastel|night]
  → JSON yazar; çizilmişse 0, değilse 1 döner. ImageMagick (convert) gerekir.
Renkler lib/core/map_style/map_theme.dart ile aynı olmalı (D87).
"""
import json
import subprocess
import sys

THEMES = {
    'pastel': ((0xFB, 0xF6, 0xEF), {
        'water': (0xBF, 0xE3, 0xF2),
        'park': (0xCF, 0xEF, 0xC9),
        'building': (0xEA, 0xDF, 0xF2),
        'road': (0xFF, 0xFF, 0xFF),
        'primary': (0xFF, 0xE3, 0xB8),
        'residential': (0xF6, 0xEE, 0xE6),
    }),
    'night': ((0x1E, 0x1B, 0x2E), {
        'water': (0x22, 0x38, 0x5A),
        'park': (0x1F, 0x3B, 0x33),
        'building': (0x2E, 0x2A, 0x45),
        'road': (0x3A, 0x34, 0x52),
        'primary': (0x5B, 0x4B, 0x6E),
        'residential': (0x23, 0x1F, 0x35),
    }),
}
BACKGROUND, PALETTE = THEMES['pastel']


def near(a, b, tol):
    return all(abs(x - y) <= tol for x, y in zip(a, b))


def main(path):
    ppm = subprocess.run(
        ['convert', path, '-gravity', 'center', '-crop', '100%x40%+0+0', '+repage',
         '-resize', '25%', '-depth', '8', 'ppm:-'],
        capture_output=True, check=True,
    ).stdout
    # P6\n<w> <h>\n255\n<data>
    parts = ppm.split(maxsplit=4)
    w, h = int(parts[1]), int(parts[2])
    data = parts[4]
    n = w * h
    bg = 0
    hits = {k: 0 for k in PALETTE}
    colors = set()
    for i in range(n):
        px = tuple(data[i * 3:i * 3 + 3])
        colors.add((px[0] // 8, px[1] // 8, px[2] // 8))
        if near(px, BACKGROUND, 6):
            bg += 1
            continue
        for k, c in PALETTE.items():
            if near(px, c, 10):
                hits[k] += 1
                break
    non_bg = 1 - bg / n
    found = {k: round(v / n, 4) for k, v in hits.items() if v / n >= 0.003}
    rendered = non_bg >= 0.15 and len(found) >= 2
    print(json.dumps({
        'file': path,
        'non_background': round(non_bg, 3),
        'palette_coverage': found,
        'distinct_colors': len(colors),
        'map_rendered': rendered,
    }, ensure_ascii=False))
    return 0 if rendered else 1


if __name__ == '__main__':
    args = sys.argv[1:]
    if '--theme' in args:
        i = args.index('--theme')
        BACKGROUND, PALETTE = THEMES[args[i + 1]]
        del args[i:i + 2]
    sys.exit(main(args[0]))
