#!/usr/bin/env python3
"""Yeni buluşma iğnesi ekran görüntüsünde GERÇEKTEN çizili mi? (piksel analizi)

Harita sorgusu (queryRenderedFeatures) iğneyi bulsa da ekrandaki görüntü
donmuş olabilir (bkz. DECISIONS D36): bu betik, testin bildirdiği noktanın
hemen üstünde, iğnenin pembe damlası (#FF8FAB) kadar pembe piksel arar.

İğne görseli 128 px, haritada 0,7 ölçekle ve alt ortası noktaya gelecek
şekilde çizilir; görsel pikseli Android'de fiziksel piksele eşittir. Pembe
damla noktanın ~4-80 px üstünde, ~53 px genişliğindedir (≈1000 piksel).

Kullanım:
  pin_check.py <ekran.png> <x> <y> [--avoid x0,y0,x1,y1 ...] [--scale k]
x, y: iğnenin dayandığı nokta (fiziksel piksel). --avoid: başka pembe şeylerin
(kendi avatarım, eski iğneler) ve iğneyi örtebilecek avatarların kutuları;
sayıma katılmaz. --scale: görüntü küçültülmüşse (örn. 0.5).
JSON yazar; iğne görünüyorsa 0, görünmüyorsa 1, karar verilemiyorsa 2 döner.
ImageMagick (convert) gerekir.
"""
import argparse
import json
import subprocess
import sys

PINK = (0xFF, 0x8F, 0xAB)
TOL = 28  # kanal başına; JPEG/ölçekleme ve kenar yumuşatması için
# Kutu: noktanın etrafı (fiziksel piksel, ölçeklemeden önce)
HALF_W, ABOVE, BELOW = 40, 95, 3
MIN_PINK = 150  # beklenen ≈1000; kısmen örtülse bile bu kadarı görünmeli
MIN_FREE = 0.4  # kutunun en az bu kadarı "avoid" dışında kalmalı


def is_pink(px):
    return all(abs(a - b) <= TOL for a, b in zip(px, PINK))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('png')
    ap.add_argument('x', type=float)
    ap.add_argument('y', type=float)
    ap.add_argument('--avoid', action='append', default=[])
    ap.add_argument('--scale', type=float, default=1.0)
    a = ap.parse_args()
    s = a.scale
    x0, y0 = round((a.x - HALF_W) * s), round((a.y - ABOVE) * s)
    x1, y1 = round((a.x + HALF_W) * s), round((a.y + BELOW) * s)
    x0, y0 = max(x0, 0), max(y0, 0)
    w, h = x1 - x0, y1 - y0
    avoid = []
    for spec in a.avoid:
        try:
            ax0, ay0, ax1, ay1 = (float(v) * s for v in spec.split(','))
            avoid.append((ax0, ay0, ax1, ay1))
        except ValueError:
            pass
    result = {'file': a.png, 'point': [a.x, a.y], 'box': [x0, y0, x1, y1]}
    if w <= 0 or h <= 0:
        result['error'] = 'kutu ekran dışında'
        print(json.dumps(result, ensure_ascii=False))
        return 2
    ppm = subprocess.run(
        ['convert', a.png, '-crop', f'{w}x{h}+{x0}+{y0}', '+repage',
         '-depth', '8', 'ppm:-'],
        capture_output=True, check=True,
    ).stdout
    parts = ppm.split(maxsplit=4)
    cw, ch = int(parts[1]), int(parts[2])
    data = parts[4]
    free = pink = 0
    for j in range(ch):
        for i in range(cw):
            gx, gy = x0 + i, y0 + j
            if any(ax0 <= gx <= ax1 and ay0 <= gy <= ay1
                   for ax0, ay0, ax1, ay1 in avoid):
                continue
            free += 1
            k = (j * cw + i) * 3
            if is_pink(tuple(data[k:k + 3])):
                pink += 1
    # Eşik görüntü ölçeğine göre (alan ölçeğin karesiyle küçülür)
    need = max(1, round(MIN_PINK * s * s))
    free_ratio = free / (cw * ch)
    result.update({
        'pink_pixels': pink,
        'needed': need,
        'free_ratio': round(free_ratio, 2),
        'avoid_boxes': len(avoid),
    })
    if pink >= need:
        result['pin_visible'] = True
        code = 0
    elif free_ratio < MIN_FREE:
        result['pin_visible'] = None
        result['error'] = 'iğnenin yeri büyük ölçüde başka simgelerle örtülü'
        code = 2
    else:
        result['pin_visible'] = False
        code = 1
    print(json.dumps(result, ensure_ascii=False))
    return code


if __name__ == '__main__':
    sys.exit(main())
