#!/usr/bin/env bash
# Android emülatöründe her şeyi dener (CI: .github/workflows/ci.yml → "e2e" işi).
#
#  A) Kurulum teşhisi: telefondaki eski APK (CI #3) yüklüyken CI #5 APK'sı neden
#     "Uygulama yüklenmedi" dedi? Yeni demo APK'sı yanına sorunsuz kuruluyor mu?
#  B) Duman testi: kullanıcının indireceği RELEASE APK'sını kurar; gerçek GPS
#     (geo fix) ve gerçek izinlerle açar, demo hesabıyla girer, haritanın piksel
#     olarak çizildiğini, çökme olmadığını, arka plan servisinin çalıştığını kontrol eder.
#  C) Entegrasyon testi (integration_test/app_test.dart): bütün akışlar.
#
# Çıktı: $OUT (ekran görüntüleri, loglar, report.md). Çıkış kodu: hata varsa 1.
set -uo pipefail

OUT="${E2E_OUT:-e2e-out}"
NEW_APK="${NEW_APK:-$(ls apk/new/*.apk 2>/dev/null | head -1)}"
PKG="com.arkadatakip.app.demo"
ACT="com.arkadatakip.app.MainActivity"
BT="$(ls -d "$ANDROID_HOME"/build-tools/*/ | sort -V | tail -1)"
REPORT="$OUT/report.md"
FAIL=0

mkdir -p "$OUT/shots"
: > "$REPORT"

say()  { echo "### $*"; echo "- $*" >> "$REPORT"; }
pass() { echo "E2E_PASS: $*"; echo "- ✅ $*" >> "$REPORT"; }
fail() { echo "E2E_FAIL: $*"; echo "- ❌ $*" >> "$REPORT"; FAIL=1; }
section() { echo; echo "======== $*"; printf '\n## %s\n\n' "$*" >> "$REPORT"; }
shot() { adb exec-out screencap -p > "$OUT/shots/$1.png" 2>/dev/null || true; }
crashed() { adb logcat -d -b crash 2>/dev/null | grep -E "FATAL EXCEPTION|$1" | head -20; }

adb wait-for-device
adb shell settings put system screen_off_timeout 1800000 || true
adb shell svc power stayon true || true
adb shell input keyevent KEYCODE_WAKEUP || true
adb shell wm dismiss-keyguard 2>/dev/null || true
# Konum servisini aç ve emülatöre Kadıköy konumunu ver (boylam enlem).
adb shell cmd location set-location-enabled true 2>/dev/null || true
adb shell settings put secure location_mode 3 2>/dev/null || true
adb emu geo fix 29.0287 40.9876 || true
say "Emülatör: Android $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r')), $(adb shell wm size | tr -d '\r')"

# --------------------------------------------------------------------------- A
section "A) Kurulum teşhisi (Uygulama yüklenmedi hatası)"
for f in apk/run3/*.apk apk/run5/*.apk "$NEW_APK"; do
  [ -f "$f" ] || continue
  badge=$("$BT/aapt" dump badging "$f" 2>/dev/null | head -1)
  cert=$("$BT/apksigner" verify --print-certs "$f" 2>/dev/null | grep -m1 "SHA-256 digest" | awk '{print $NF}')
  say "\`$f\` → $badge — imza SHA-256: \`${cert:-?}\`"
done
OLD3=$(ls apk/run3/*.apk 2>/dev/null | head -1)
OLD5=$(ls apk/run5/*.apk 2>/dev/null | head -1)
if [ -n "$OLD3" ] && [ -n "$OLD5" ]; then
  r=$(adb install "$OLD3" 2>&1 | tail -1); say "Telefondaki durum: eski APK (CI #3) kuruldu → $r"
  r=$(adb install -r "$OLD5" 2>&1 | tail -1); say "Üstüne CI #5 APK'sı kurulmaya çalışıldı → $r"
  if echo "$r" | grep -q "INSTALL_FAILED_UPDATE_INCOMPATIBLE"; then
    say "TEŞHİS: CI #5, CI #3'ten FARKLI bir anahtarla imzalanmış (her CI makinesi rastgele debug anahtarı üretiyordu) → Android güncellemeyi reddediyor = 'Uygulama yüklenmedi'."
  fi
  r=$(adb install -r "$NEW_APK" 2>&1 | tail -1)
  if echo "$r" | grep -q Success; then
    pass "Yeni demo APK, eski 'Arkada' telefonda yüklüyken sorunsuz kuruldu ($r)"
  else
    fail "Yeni demo APK eski uygulamanın yanına kurulamadı: $r"
  fi
  adb uninstall com.arkadatakip.app >/dev/null 2>&1 || true
else
  say "Eski APK'lar indirilemedi (süresi dolmuş olabilir); senaryo atlandı."
fi

PREV_APK=$(ls apk/prev/*.apk 2>/dev/null | head -1)
if [ -n "$PREV_APK" ]; then
  pc=$("$BT/apksigner" verify --print-certs "$PREV_APK" 2>/dev/null | grep -m1 "SHA-256 digest" | awk '{print $NF}')
  nc=$("$BT/apksigner" verify --print-certs "$NEW_APK" 2>/dev/null | grep -m1 "SHA-256 digest" | awk '{print $NF}')
  adb uninstall "$PKG" >/dev/null 2>&1 || true
  r=$(adb install "$PREV_APK" 2>&1 | tail -1); say "Önceki CI demo APK'sı ($(basename "$PREV_APK")) kuruldu → $r"
  r=$(adb install -r "$NEW_APK" 2>&1 | tail -1)
  if echo "$r" | grep -q Success; then
    pass "Yeni demo APK, bir öncekinin ÜSTÜNE güncelleme olarak kuruldu (imza aynı)"
  elif [ "$pc" != "$nc" ]; then
    say "⚠️ Önceki demo APK farklı anahtarla imzalı (anahtar geçişi): $r"
  else
    fail "Aynı imzaya rağmen güncelleme kurulamadı: $r"
  fi
  adb uninstall "$PKG" >/dev/null 2>&1 || true
fi

# --------------------------------------------------------------------------- B
section "B) Release APK duman testi (kullanıcının indireceği dosya)"
r=$(adb install -r "$NEW_APK" 2>&1 | tail -1)
if echo "$r" | grep -q Success; then pass "Release APK kuruldu ($r)"; else fail "Release APK kurulamadı: $r"; fi
# Üstüne yeniden kurulum (güncelleme) de çalışmalı.
r=$(adb install -r "$NEW_APK" 2>&1 | tail -1)
if echo "$r" | grep -q Success; then pass "Aynı APK üstüne güncelleme olarak kuruldu"; else fail "Güncelleme kurulumu başarısız: $r"; fi

for p in ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION ACCESS_BACKGROUND_LOCATION POST_NOTIFICATIONS; do
  adb shell pm grant "$PKG" "android.permission.$p" 2>/dev/null || true
done
adb logcat -c; adb logcat -b crash -c 2>/dev/null || true
# Konumu sürekli besle (gerçek GPS gibi): küçük adımlarla hareket.
( i=0; while true; do
    lat=$(python3 -c "print(40.9876 + 0.00003*$i)"); adb emu geo fix 29.0287 "$lat" >/dev/null 2>&1
    i=$((i+1)); sleep 2; done ) &
GEO=$!

adb shell am start -W -n "$PKG/$ACT" | tr -d '\r'
sleep 12
shot smoke_01_launch
if python3 scripts/ci/ui_tap.py "Startup failed" "$OUT/ui_launch.xml" --check >/dev/null; then
  fail "Release APK açılışta 'Startup failed' gösterdi"
else
  pass "Release APK açıldı, başlatma hatası yok"
fi
if python3 scripts/ci/ui_tap.py "Demo" "$OUT/ui_login.xml" --exact; then
  pass "Giriş ekranında demo hesabına dokunuldu"
else
  fail "Giriş ekranında demo hesabı bulunamadı"
fi
sleep 25
shot smoke_02_map
if python3 scripts/ci/map_check.py "$OUT/shots/smoke_02_map.png" | tee "$OUT/map_check_normal.json"; then
  pass "Release APK: harita piksel olarak çizildi ($(cat "$OUT/map_check_normal.json"))"
else
  fail "Release APK: harita çizilmemiş görünüyor ($(cat "$OUT/map_check_normal.json"))"
fi
python3 scripts/ci/ui_tap.py "Walking" "$OUT/ui_map.xml" --exact || say "Yürüyüş düğmesi bulunamadı"
sleep 12
shot smoke_03_walking_3d
python3 scripts/ci/map_check.py "$OUT/shots/smoke_03_walking_3d.png" > "$OUT/map_check_walking.json" || true
say "Yürüyüş/3B piksel analizi: $(cat "$OUT/map_check_walking.json")"
python3 scripts/ci/ui_tap.py "Normal" "$OUT/ui_map2.xml" --exact || true
sleep 4

svc=$(adb shell dumpsys activity services "$PKG" | tr -d '\r' | grep -m1 -o "GeolocatorLocationService" || true)
if [ -n "$svc" ]; then pass "Arka plan konum paylaşımı servisi (bildirimli) çalışıyor"; else fail "Arka plan konum servisi çalışmıyor"; fi
adb shell input keyevent KEYCODE_HOME
sleep 8
svc=$(adb shell dumpsys activity services "$PKG" | tr -d '\r' | grep -m1 -o "GeolocatorLocationService" || true)
if [ -n "$svc" ]; then pass "Uygulama arka plandayken konum paylaşımı sürüyor"; else fail "Arka planda konum servisi durdu"; fi
adb shell cmd statusbar expand-notifications 2>/dev/null || true
sleep 3
shot smoke_04_notification
adb shell cmd statusbar collapse 2>/dev/null || true
adb shell am start -W -n "$PKG/$ACT" >/dev/null
sleep 6
shot smoke_05_resume
kill $GEO 2>/dev/null || true

adb logcat -d > "$OUT/logcat_release.txt" 2>/dev/null || true
adb logcat -d -b crash > "$OUT/crash_release.txt" 2>/dev/null || true
# Sadece BİZİM sürecimizin çökmeleri (Java: "Process: <paket>", yerel: ">>> <paket> <<<").
if grep -hA3 "FATAL EXCEPTION" "$OUT/crash_release.txt" "$OUT/logcat_release.txt" | grep -q "Process: $PKG" \
   || grep -q ">>> $PKG <<<" "$OUT/crash_release.txt" "$OUT/logcat_release.txt"; then
  fail "Release APK çöktü — ayrıntı crash_release.txt"
  head -80 "$OUT/crash_release.txt"
else
  pass "Release APK'da çökme yok (logcat temiz)"
fi
grep -E "flutter|MapLibre|maplibre|E/|Exception" "$OUT/logcat_release.txt" | grep -iE "error|exception|fail" | head -40 > "$OUT/release_errors.txt" || true
adb shell am force-stop "$PKG" || true

# --------------------------------------------------------------------------- C
# Entegrasyon testi `E2E_CHECKPOINT:<ad>` yazınca ekran görüntüsü al.
start_watcher() {
  adb logcat -c
  ( adb logcat -v raw -s flutter:I | while IFS= read -r line; do
      case "$line" in
        *E2E_CHECKPOINT:*)
          n="${line##*E2E_CHECKPOINT:}"; n="$(printf '%s' "$n" | tr -cd 'A-Za-z0-9_-')"
          adb exec-out screencap -p > "$OUT/shots/$1$n.png" 2>/dev/null ;;
      esac
    done ) &
  WATCH=$!
}

# Entegrasyon testi sonuç satırlarını rapora ekle. $1: log, $2: etiket
report_it() {
  while IFS= read -r l; do
    case "$l" in
      E2E_PASS:*) echo "- ✅ $2${l#E2E_PASS: }" >> "$REPORT" ;;
      E2E_FAIL:*) echo "- ❌ $2${l#E2E_FAIL: }" >> "$REPORT" ;;
      E2E_LAYERS:*) echo "- 🗺️ $2Ekranda çizili öğe sayıları: ${l#E2E_LAYERS: }" >> "$REPORT" ;;
    esac
  done < <(grep -E "E2E_(PASS|FAIL):" "$1" | sed 's/^.*\(E2E_\)/\1/' | awk '!seen[$0]++'; grep -E "E2E_LAYERS:" "$1" | sed 's/^.*\(E2E_\)/\1/' | tail -1)
}

APP_PKG="com.arkadatakip.app"
DEVICE=$(adb devices | awk 'NR>1 && $2=="device" {print $1; exit}')

section "C) Entegrasyon testi — mock mod (bütün akışlar, debug derleme)"
adb shell pm clear "$APP_PKG" >/dev/null 2>&1 || true
start_watcher "it_"
flutter test integration_test/app_test.dart -d "$DEVICE" --no-pub 2>&1 | tee "$OUT/integration.log"
IT=${PIPESTATUS[0]}
kill $WATCH 2>/dev/null || true
report_it "$OUT/integration.log" ""
if [ "$IT" -eq 0 ]; then pass "Entegrasyon testi (mock) geçti"; else fail "Entegrasyon testi (mock) başarısız (çıkış $IT)"; fi
adb logcat -d > "$OUT/logcat_integration.txt" 2>/dev/null || true

# --------------------------------------------------------------------------- D
section "D) Firebase Emulator Suite modu (gerçek Firebase SDK'ları + güvenlik kuralları)"
if [ -d firebase/node_modules ]; then
  ( cd firebase && exec npx firebase emulators:start --only auth,firestore \
      --project demo-arkada --config ../firebase.json ) > "$OUT/firebase_emulators.txt" 2>&1 &
  FBE=$!
  up=0
  for i in $(seq 1 120); do
    if curl -s -o /dev/null http://127.0.0.1:8080 && curl -s -o /dev/null http://127.0.0.1:9099; then up=1; break; fi
    sleep 2
  done
  if [ "$up" -eq 1 ]; then
    pass "Firebase Auth + Firestore emulator'ü çalışıyor"
    if (cd firebase && node scripts/seed.mjs) > "$OUT/seed.txt" 2>&1; then
      pass "Emulator'e seed verisi yüklendi"
    else
      fail "Seed yüklenemedi (seed.txt)"
    fi
    ( cd firebase && exec node scripts/simulate.mjs ) > "$OUT/simulate.txt" 2>&1 &
    SIM=$!
    adb shell pm clear "$APP_PKG" >/dev/null 2>&1 || true
    start_watcher "fb_"
    flutter test integration_test/app_test.dart -d "$DEVICE" --no-pub \
      --dart-define=BACKEND=emulator --dart-define=EMULATOR_HOST=10.0.2.2 2>&1 \
      | tee "$OUT/integration_emulator.log"
    IT2=${PIPESTATUS[0]}
    kill $WATCH $SIM 2>/dev/null || true
    report_it "$OUT/integration_emulator.log" "[Firebase emulator] "
    if [ "$IT2" -eq 0 ]; then
      pass "Entegrasyon testi (Firebase emulator modu) geçti"
    else
      fail "Entegrasyon testi (Firebase emulator modu) başarısız (çıkış $IT2)"
    fi
    adb logcat -d > "$OUT/logcat_emulator_mode.txt" 2>/dev/null || true
  else
    fail "Firebase emulator'ü açılamadı (firebase_emulators.txt)"
  fi
  kill $FBE 2>/dev/null || true
  pkill -f "cloud-firestore-emulator" 2>/dev/null || true
else
  say "firebase/node_modules yok; emulator modu atlandı"
fi

section "Sonuç"
if [ "$FAIL" -eq 0 ]; then say "HEPSİ GEÇTİ"; else say "HATALAR VAR"; fi
exit "$FAIL"
