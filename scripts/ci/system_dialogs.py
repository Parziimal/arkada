#!/usr/bin/env python3
"""Android'in kendi izin pencerelerine dokunur (gerçek izin akışı testi için).

Kullanım: system_dialogs.py <çıktı klasörü>      (öldürülene kadar çalışır)

integration_test/permissions_test.dart uygulamanın açıklama diyaloglarına
kendisi dokunur; sistem pencerelerini ise test kodu göremez. Bu betik
uiautomator ile ekrana bakar ve yalnızca izin denetleyicisinin
(permissioncontroller) pencerelerinde şunlara dokunur:
  - konum diyaloğu        → "While using the app"
  - arka plan ayar sayfası → "Allow all the time", sonra GERİ
  - bildirim diyaloğu     → "Allow"
  - "... isn't responding" (yavaş emülatörde sistem ANR penceresi) → "Wait"
Her dokunuştan önce ekran görüntüsü alır, ne yaptığını system_dialogs.txt'ye yazar.
"""
import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

OUT = sys.argv[1] if len(sys.argv) > 1 else 'e2e-out'
SHOTS = os.path.join(OUT, 'shots')
os.makedirs(SHOTS, exist_ok=True)
LOG = open(os.path.join(OUT, 'system_dialogs.txt'), 'a', encoding='utf-8')

SYSTEM_PACKAGES = ('permissioncontroller', 'packageinstaller', 'com.android.settings')
# (ad, birebir metinler, kaynak kimliği sonekleri, sonra GERİ tuşu)
RULES = [
    ('location_while_in_use', {'while using the app'},
     ('permission_allow_foreground_only_button',), False),
    ('location_allow_all_the_time', {'allow all the time'},
     ('allow_always_radio_button',), True),
    ('allow_in_settings', {'allow in settings'},
     ('permission_allow_always_button',), False),
    ('notifications_allow', {'allow'}, ('permission_allow_button',), False),
]


def log(msg):
    line = f'{time.strftime("%H:%M:%S")} {msg}'
    print(line, flush=True)
    LOG.write(line + '\n')
    LOG.flush()


def adb(*args, timeout=60):
    return subprocess.run(['adb', *args], capture_output=True, timeout=timeout)


def dump():
    adb('shell', 'uiautomator', 'dump', '/sdcard/sys_ui.xml')
    return adb('exec-out', 'cat', '/sdcard/sys_ui.xml').stdout.decode('utf-8', 'replace')


def bounds_center(n):
    m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds', ''))
    if not m:
        return None
    x1, y1, x2, y2 = map(int, m.groups())
    if x2 <= x1 or y2 <= y1:
        return None
    return (x1 + x2) // 2, (y1 + y2) // 2


def find(xml):
    try:
        root = ET.fromstring(xml)
    except ET.ParseError:
        return None
    # Aşırı yüklü emülatörde "System UI isn't responding" penceresi izin
    # penceresinin önüne geçip akışı kilitleyebiliyor: "Wait" ile kapat.
    for n in root.iter('node'):
        if (n.get('resource-id') or '').endswith('aerr_wait'):
            c = bounds_center(n)
            if c:
                return 'anr_wait', c[0], c[1], False, False, n.get('package') or ''
    for name, texts, ids, back in RULES:
        for n in root.iter('node'):
            pkg = n.get('package') or ''
            if not any(p in pkg for p in SYSTEM_PACKAGES):
                continue
            text = (n.get('text') or '').strip().lower()
            rid = n.get('resource-id') or ''
            if text in texts or any(rid.endswith(i) for i in ids):
                if n.get('enabled') == 'false':
                    continue
                m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds', ''))
                if not m:
                    continue
                x1, y1, x2, y2 = map(int, m.groups())
                if x2 <= x1 or y2 <= y1:
                    continue
                return name, (x1 + x2) // 2, (y1 + y2) // 2, back, n.get('checked') == 'true', pkg
    return None


counts = {}
last_back = 0.0
while True:
    try:
        hit = find(dump())
    except Exception as e:  # noqa: BLE001
        log(f'dump hatası: {e}')
        time.sleep(2)
        continue
    if not hit:
        time.sleep(1)
        continue
    name, x, y, back, checked, pkg = hit
    if back and checked:
        # Seçim zaten yapılmış: sayfa hâlâ açıksa (GERİ işlenmediyse) bir kez daha
        # geri dön. Sayfa kapanırken yakalanmış olabilir → uygulamada GERİ'ye
        # basmamak için son GERİ'den sonra biraz bekle.
        if time.time() - last_back > 6:
            log(f'{name} zaten seçili, sayfa açık → GERİ')
            adb('shell', 'input', 'keyevent', 'KEYCODE_BACK')
            last_back = time.time()
        time.sleep(2)
        continue
    counts[name] = counts.get(name, 0) + 1
    n = sum(counts.values())
    with open(os.path.join(SHOTS, f'perm_sys_{n:02d}_{name}.png'), 'wb') as f:
        f.write(adb('exec-out', 'screencap', '-p', timeout=30).stdout)
    log(f'SYSTEM_TAP {name} ({pkg}) @ {x},{y}')
    adb('shell', 'input', 'tap', str(x), str(y))
    if back:
        time.sleep(1.5)
        with open(os.path.join(SHOTS, f'perm_sys_{n:02d}_{name}_selected.png'), 'wb') as f:
            f.write(adb('exec-out', 'screencap', '-p', timeout=30).stdout)
        log('GERİ (uygulamaya dön)')
        adb('shell', 'input', 'keyevent', 'KEYCODE_BACK')
        last_back = time.time()
    time.sleep(3)
