#!/usr/bin/env python3
"""Ekran görüntüsünde harita gerçekten çizilmiş mi? (piksel analizi)

Ekranın orta bandına (üst/alt düğmelerden uzak) bakar: yalnızca krem zemin
rengi varsa karolar gelmemiştir; yollar (beyaz), binalar (lavanta), su (mavi),
park (yeşil) gibi renkler belirgin bir alan kaplıyorsa harita çizilmiştir.

Kullanım: map_check.py <ekran.png>  → JSON yazar; çizilmişse 0, değilse 1 döner.
ImageMagick (convert) gerekir.
"""
import json
import subprocess
import sys

BACKGROUND = (0xFB, 0xF6, 0xEF)
PALETTE = {
    'water': (0xBF, 0xE3, 0xF2),
    'park': (0xCF, 0xEF, 0xC9),
    'building': (0xEA, 0xDF, 0xF2),
    'road': (0xFF, 0xFF, 0xFF),
    'primary': (0xFF, 0xE3, 0xB8),
    'residential': (0xF6, 0xEE, 0xE6),
}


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
    sys.exit(main(sys.argv[1]))
