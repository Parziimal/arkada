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
  - Google Play hizmetlerinin "Location Accuracy" penceresi → "Turn on"
    (Android 16 emülatöründe konum doğruluğu kapalı geliyor; pencere izin
    akışının önüne geçip her şeyi durduruyordu, CI #43 main-api36)
Her dokunuştan önce ekran görüntüsü alır, ne yaptığını system_dialogs.txt'ye yazar.

Yavaş emülatörde iki tuzak var, ikisi de önlenir:
  - `uiautomator dump` başarısız olunca eski /sdcard dosyası okunur ve çoktan
    kapanmış bir pencereye tekrar dokunulur → her dökümden önce dosya silinir,
    başarısız döküm kullanılmaz.
  - Pencere döküm ile dokunuş arasında kapanmış olabilir; o zaman GERİ tuşu
    uygulamaya gider ve uygulamayı kapatır → dokunmadan / GERİ'ye basmadan hemen
    önce o pencerenin hâlâ odakta olduğu `dumpsys window` ile doğrulanır.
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


_dump_errors = {'last': '', 'at': 0.0, 'count': 0}


def dump():
    """Ekranın arayüz ağacı; döküm başarısızsa None (eski dosya ASLA okunmaz)."""
    adb('shell', 'rm', '-f', '/sdcard/sys_ui.xml')
    r = adb('shell', 'uiautomator', 'dump', '/sdcard/sys_ui.xml')
    msg = (r.stdout + r.stderr).decode('utf-8', 'replace').strip()
    if 'dumped to' not in msg:
        e = _dump_errors
        e['count'] += 1
        # Aynı hatayı en fazla 30 sn'de bir yaz (log taşmasın).
        if msg != e['last'] or time.time() - e['at'] > 30:
            log(f'döküm başarısız ({e["count"]}. kez): {msg[:200]}')
            e['last'], e['at'] = msg, time.time()
        return None
    return adb('exec-out', 'cat', '/sdcard/sys_ui.xml').stdout.decode('utf-8', 'replace')


FOCUS = re.compile(r'mCurrentFocus=Window\{(\S+ \S+ [^}\s]+)\}')


def focused():
    """Odaktaki pencere(ler): 'hash u0 paket/Aktivite'. Hızlıdır (dumpsys)."""
    out = adb('shell', 'dumpsys', 'window', 'displays', timeout=30).stdout.decode('utf-8', 'replace')
    found = FOCUS.findall(out)
    if not found:
        out = adb('shell', 'dumpsys', 'window', timeout=30).stdout.decode('utf-8', 'replace')
        found = FOCUS.findall(out)
    return found


def focus_of(pkg):
    """[pkg] paketinin odaktaki penceresi (yoksa None)."""
    for w in focused():
        if pkg and pkg in w:
            return w
    return None


def wait_focus_leaves(window, timeout=10.0):
    """Dokunulan pencere odaktan çıkana (kapanana) kadar bekler."""
    end = time.time() + timeout
    while time.time() < end:
        if window not in focused():
            return True
        time.sleep(0.5)
    return False


def bounds_center(n):
    m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds', ''))
    if not m:
        return None
    x1, y1, x2, y2 = map(int, m.groups())
    if x2 <= x1 or y2 <= y1:
        return None
    return (x1 + x2) // 2, (y1 + y2) // 2


def rule_checked(xml, name):
    """[name] kuralının düğmesi (radyo düğmesi ya da yazısı) seçili mi?"""
    try:
        root = ET.fromstring(xml)
    except ET.ParseError:
        return False
    for rname, texts, ids, _ in RULES:
        if rname != name:
            continue
        for n in root.iter('node'):
            text = (n.get('text') or '').strip().lower()
            rid = n.get('resource-id') or ''
            if (text in texts or any(rid.endswith(i) for i in ids)) and n.get('checked') == 'true':
                return True
    return False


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
    # Yalnız konum doğruluğu penceresi: başka Play hizmetleri pencerelerine
    # dokunulmaz.
    if 'location accuracy' in xml.lower():
        for n in root.iter('node'):
            pkg = n.get('package') or ''
            if 'com.google.android.gms' in pkg and (n.get('text') or '').strip().lower() == 'turn on':
                c = bounds_center(n)
                if c:
                    return 'location_accuracy_on', c[0], c[1], False, False, pkg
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


_unknown_seen = set()


def note_unknown(xml):
    """Kural eşleşmeyen bir sistem penceresi: yazılarını ve ekranı bir kez kaydet.

    CI #44 main-api36: Android 16'da arka plan konum sayfası açıldı ama hiçbir
    kural eşleşmedi; ne gösterdiği bilinmiyordu. Bir sonraki çalıştırmada
    görünsün diye.
    """
    try:
        root = ET.fromstring(xml)
    except ET.ParseError:
        return
    texts, pkgs = [], set()
    for n in root.iter('node'):
        pkg = n.get('package') or ''
        if not any(p in pkg for p in SYSTEM_PACKAGES):
            continue
        pkgs.add(pkg)
        t = (n.get('text') or n.get('content-desc') or '').strip()
        if t and t not in texts:
            texts.append(t)
    if not pkgs:
        return
    key = (tuple(sorted(pkgs)), tuple(texts[:12]))
    if key in _unknown_seen:
        return
    _unknown_seen.add(key)
    n = len(_unknown_seen)
    log(f'tanınmayan sistem penceresi {n}: {",".join(sorted(pkgs))}: {" | ".join(texts[:25])[:600]}')
    with open(os.path.join(SHOTS, f'perm_sys_unknown_{n:02d}.png'), 'wb') as f:
        f.write(adb('exec-out', 'screencap', '-p', timeout=30).stdout)


counts = {}
last_focus = None
while True:
    try:
        now_focus = focused()
        if now_focus != last_focus:
            log(f'odak: {" | ".join(now_focus) or "-"}')
            last_focus = now_focus
        xml = dump()
        hit = find(xml) if xml else None
    except Exception as e:  # noqa: BLE001
        log(f'döküm hatası: {e}')
        time.sleep(2)
        continue
    if not hit:
        if xml:
            note_unknown(xml)
        time.sleep(1)
        continue
    name, x, y, back, checked, pkg = hit
    try:
        window = None
        if name != 'anr_wait':
            window = focus_of(pkg)
            if window is None:
                log(f'{name}: pencere artık odakta değil (kapanmış) → dokunulmadı')
                time.sleep(1)
                continue
        if back and checked:
            # Seçim zaten yapılmış ve sayfa hâlâ odakta (önceki GERİ işlenmedi).
            log(f'{name} zaten seçili, sayfa hâlâ açık → GERİ')
            adb('shell', 'input', 'keyevent', 'KEYCODE_BACK')
            wait_focus_leaves(window)
            continue
        counts[name] = counts.get(name, 0) + 1
        n = sum(counts.values())
        with open(os.path.join(SHOTS, f'perm_sys_{n:02d}_{name}.png'), 'wb') as f:
            f.write(adb('exec-out', 'screencap', '-p', timeout=30).stdout)
        log(f'SYSTEM_TAP {name} ({pkg}) @ {x},{y}')
        adb('shell', 'input', 'tap', str(x), str(y))
        if back:
            # Seçim gerçekten yapıldı mı? Yavaş emülatörde sayfa daha
            # yüklenirken yapılan dokunuş kaybolabiliyor (run 18: radyo düğmesi
            # değişmeden GERİ'ye basılmıştı). Seçili görünene kadar yeniden dokun.
            selected = False
            for attempt in range(6):
                time.sleep(1.5)
                again = dump()
                if again and rule_checked(again, name):
                    selected = True
                    break
                h = find(again) if again else None
                if window not in focused():
                    break
                if h and h[0] == name:
                    log(f'{name}: seçim görünmüyor → tekrar dokun ({attempt + 2}. kez)')
                    adb('shell', 'input', 'tap', str(h[1]), str(h[2]))
            log(f'{name}: seçili={selected}')
            with open(os.path.join(SHOTS, f'perm_sys_{n:02d}_{name}_selected.png'), 'wb') as f:
                f.write(adb('exec-out', 'screencap', '-p', timeout=30).stdout)
            if window in focused():
                log('GERİ (uygulamaya dön)')
                adb('shell', 'input', 'keyevent', 'KEYCODE_BACK')
            else:
                log('ayar sayfası kendiliğinden kapandı (GERİ gerekmedi)')
        if window is not None and not wait_focus_leaves(window):
            log(f'{name}: pencere 10 sn sonra hâlâ açık')
        time.sleep(1)
    except Exception as e:  # noqa: BLE001
        log(f'dokunuş hatası: {e}')
        time.sleep(2)
