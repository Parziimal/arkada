#!/usr/bin/env python3
"""Ekrandaki (uiautomator) bir öğeyi metnine/etiketine göre bulup ortasına dokunur.

Kullanım: ui_tap.py <metin> [dump.xml] [--exact] [--check]
  --exact : satırlardan biri metne birebir eşit olmalı (varsayılan: içerir)
  --check : dokunma, sadece var mı bak (çıkış kodu 0/1)

Flutter, erişilebilirlik ağacını uiautomator'a açar; düğmelerin etiketleri
`content-desc` ya da `text` olarak görünür.
"""
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

args = [a for a in sys.argv[1:] if not a.startswith('--')]
flags = {a for a in sys.argv[1:] if a.startswith('--')}
needle = args[0].lower()
dump_path = args[1] if len(args) > 1 else None
exact = '--exact' in flags
check_only = '--check' in flags


def dump():
    subprocess.run(['adb', 'shell', 'uiautomator', 'dump', '/sdcard/ui.xml'],
                   capture_output=True, timeout=60)
    out = subprocess.run(['adb', 'exec-out', 'cat', '/sdcard/ui.xml'],
                         capture_output=True, timeout=60).stdout
    return out.decode('utf-8', 'replace')


def matches(label):
    lines = [l.strip().lower() for l in label.split('\n') if l.strip()]
    if exact:
        return needle in lines
    return any(needle in l for l in lines)


for attempt in range(2 if check_only else 8):
    try:
        xml = dump()
    except Exception as e:  # noqa: BLE001
        print(f'dump failed: {e}')
        time.sleep(2)
        continue
    if dump_path:
        with open(dump_path, 'w', encoding='utf-8') as f:
            f.write(xml)
    try:
        root = ET.fromstring(xml)
    except ET.ParseError:
        time.sleep(2)
        continue
    best = None
    for n in root.iter('node'):
        label = (n.get('text') or '') + '\n' + (n.get('content-desc') or '')
        if not matches(label):
            continue
        m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds', ''))
        if not m:
            continue
        x1, y1, x2, y2 = map(int, m.groups())
        area = (x2 - x1) * (y2 - y1)
        if area <= 0:
            continue
        if best is None or area < best[0]:
            best = (area, (x1 + x2) // 2, (y1 + y2) // 2, label.strip().replace('\n', ' | '))
    if best:
        if check_only:
            print(f'found {best[3]!r}')
            sys.exit(0)
        print(f'tap {best[3]!r} at {best[1]},{best[2]}')
        subprocess.run(['adb', 'shell', 'input', 'tap', str(best[1]), str(best[2])])
        sys.exit(0)
    time.sleep(2)

print(f'not found: {args[0]}')
sys.exit(1)
