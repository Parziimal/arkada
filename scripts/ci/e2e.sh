#!/usr/bin/env bash
# Android emülatöründe her şeyi dener (CI: .github/workflows/ci.yml → "e2e" işi).
#
#  A) Kurulum: telefondaki eski APK (CI #3) yüklüyken CI #5 APK'sı neden
#     "Uygulama yüklenmedi" dedi? Yeni demo APK'sı yanına kuruluyor mu? Bir önceki
#     CI'ın demo APK'sının ÜSTÜNE güncelleme olarak kuruluyor mu?
#  B) Gerçek ilk açılış izin akışı (integration_test/permissions_test.dart):
#     açıklama diyalogları, sistem izin pencereleri (system_dialogs.py dokunur),
#     ön plan servisi + bildirim, arka planda paylaşım, hayalet mod.
#  C) Bütün akışlar, mock mod (integration_test/app_test.dart): haritanın
#     çizildiğini MapLibre'ye sorarak doğrular; ekran görüntüleri alır.
#  D) Duman testi: kullanıcının indireceği RELEASE APK'sı; gerçek GPS (geo fix),
#     demo hesabıyla giriş, harita piksel analizi, arka plan servisi, çökme kontrolü.
#  E) Bütün akışlar, Firebase Emulator Suite modu (gerçek SDK + güvenlik kuralları).
#
# Kullanım: e2e.sh [main|firebase|all]   main = A–D, firebase = E (CI'da paralel iki iş).
#
# Çıktı: $OUT (ekran görüntüleri, loglar, report.md). Çıkış kodu: hata varsa 1.
set -uo pipefail

SUITE="${1:-all}"   # main | firebase | all
OUT="${E2E_OUT:-e2e-out}"
NEW_APK="${NEW_APK:-$(ls apk/new/*.apk 2>/dev/null | head -1)}"
PKG="app.arkada.demo"   # release demo APK (kullanıcının kuracağı)
APP_PKG="app.arkada"    # entegrasyon testlerinin debug derlemesi
ACT="app.arkada.MainActivity"
BT="$(ls -d "$ANDROID_HOME"/build-tools/*/ | sort -V | tail -1)"
REPORT="$OUT/report.md"
FAIL=0
GEO=""; DLG=""

mkdir -p "$OUT/shots"
: > "$REPORT"

# Hiçbir adb çağrısı sonsuza dek beklemesin: cihaz yokken `adb logcat` ve
# `adb wait-for-device` cihaz gelene kadar bekliyor (CI #38: emülatör kapandı,
# iş 80 dk sınırına kadar takıldı). Her çağrı en çok ADB_TIMEOUT saniye.
adb() { timeout --foreground -k 5 "${ADB_TIMEOUT:-180}" adb "$@"; }  # timeout PATH'teki adb'yi çalıştırır

say()  { echo "### $*"; echo "- $*" >> "$REPORT"; }
pass() { echo "E2E_PASS: $*"; echo "- ✅ $*" >> "$REPORT"; }
fail() { echo "E2E_FAIL: $*"; echo "- ❌ $*" >> "$REPORT"; FAIL=1; }
section() { echo; echo "======== $*"; printf '\n## %s\n\n' "$*" >> "$REPORT"; }
shot() { adb exec-out screencap -p > "$OUT/shots/$1.png" 2>/dev/null || true; }
# adb install sonucunun son anlamlı satırı (hata satırı sonda, boş satırlar olabiliyor)
install_once() { adb install "$@" 2>&1 | tr -d '\r' | grep -v '^[[:space:]]*$' | tail -1; }
# Paket yöneticisi servisi hazır mı (en çok ~60 sn bekler).
wait_pm() {
  for _ in $(seq 1 30); do
    adb shell service check package < /dev/null 2>/dev/null | grep -q ': found' && return 0
    sleep 2
  done
  return 1
}
# Emülatörün sistem servisleri yeniden başlıyorsa (API 36, CI #60: "Broken pipe",
# "Can't find service: package") servis gelince bir kez daha denenir. İmza ya da
# sürüm hatası gibi gerçek sonuçlar olduğu gibi döner.
install_apk() {
  local r
  r=$(install_once "$@")
  case "$r" in
    *"Can't find service"*|*"Broken pipe"*|*"Failure calling service"*)
      wait_pm
      r=$(install_once "$@")
      ;;
  esac
  echo "$r"
}
cert_of() { "$BT/apksigner" verify --print-certs "$1" 2>/dev/null | grep -m1 "SHA-256 digest" | awk '{print $NF}'; }
pkg_of() { "$BT/aapt" dump badging "$1" 2>/dev/null | sed -nE "1s/^package: name='([^']+)'.*/\1/p"; }
# Şimdiye kadarki sonuçları iş loguna yaz (makine yarıda kapanırsa kaybolmasın).
dump_now() { bash scripts/ci/dump_results.sh "$OUT" partial || true; }
cleanup() { for p in $GEO $DLG; do kill "$p" 2>/dev/null || true; done; }
trap cleanup EXIT

# Gerçek GPS gibi: emülatöre sürekli konum ver, $1 derece adımla kuzeye yürü.
start_geo() {
  local step="$1"
  ( i=0; while true; do
      lat=$(python3 -c "print(round(40.9876 + $step*$i, 6))")
      adb emu geo fix 29.0287 "$lat" >/dev/null 2>&1
      i=$((i+1)); sleep 2; done ) &
  GEO=$!
}
stop_geo() { [ -n "$GEO" ] && kill "$GEO" 2>/dev/null; GEO=""; adb emu geo fix 29.0287 40.9876 >/dev/null 2>&1 || true; }

# Konum ön plan servisi çalışıyor mu? ($1: dumpsys activity services çıktısı)
fgs_on() {
  tr -d '\r' < "$1" | awk '/GeolocatorLocationService/{f=1} f && /isForeground=/{print; exit}' | grep -q "isForeground=true"
}
probe() {  # $1: ad, $2: paket
  adb shell dumpsys activity services "$2" < /dev/null > "$OUT/probe_$1_services.txt" 2>&1 || true
  adb shell dumpsys notification --noredact < /dev/null > "$OUT/probe_$1_notifications.txt" 2>&1 || true
}

# Uygulamayı arka plana at, servis/bildirim durumunu kaydet, geri getir.
# $1 ekran görüntüsü öneki, $2 paket
background_trip() {
  sleep 1
  adb shell input keyevent KEYCODE_HOME
  # 85 sn: takipçinin dakikada bir yaptığı "kalp atışı" en az bir kez arka
  # planda geçsin (eski kod o anda akışı yeniden kurup paylaşımı durduruyordu, D35).
  sleep 85
  probe bg "$2"
  adb shell cmd statusbar expand-notifications 2>/dev/null
  sleep 3
  adb exec-out screencap -p > "$OUT/shots/${1}05_background_notification.png" 2>/dev/null
  adb shell cmd statusbar collapse 2>/dev/null
  sleep 1
  adb shell am start -n "$2/$ACT" >/dev/null 2>&1
}

# Kısa arka plan turu: HOME, 8 sn bekle, uygulamayı geri getir. Android'de
# uygulama ön plana dönünce Flutter yerel harita görünümünün sanal ekranını
# yeniden kurar: harita bundan sonra da çiziliyor mu? $1: paket
resume_trip() {
  sleep 1
  adb shell input keyevent KEYCODE_HOME
  sleep 8
  adb shell am start -n "$1/$ACT" >/dev/null 2>&1
}

# Arka plandan dönüşte çekilen ekran görüntüsünde harita çizili mi? $1 png, $2 etiket
# (Eski SurfaceView/sanal ekran modunda MapLibre dönüşte çizicisini sıfırlayıp
# haritayı boş bırakıyordu; TextureView moduna geçildi, bkz. DECISIONS D33.)
check_resume_map() {
  local json ok=0
  json=$(python3 scripts/ci/map_check.py "$1" 2>/dev/null) && ok=1
  if [ "$ok" = 1 ]; then
    pass "$2: arka plandan dönünce harita yeniden çizildi — $json"
  else
    fail "$2: arka plandan dönünce harita çizilmedi — ${json:-görüntü yok}"
  fi
}

# Android 16 (API 36) emülatöründe Google Play hizmetlerinin "Location Accuracy"
# penceresi haritanın üstünde açık kalıyor (CI #43 main-api36). İzin testinde
# sistem pencereleri betiği "Turn on"a basar; duman testinde de bakılır.
dismiss_accuracy() {
  if python3 scripts/ci/ui_tap.py "location accuracy" "$OUT/ui_accuracy.xml" --check >/dev/null 2>&1; then
    python3 scripts/ci/ui_tap.py "Turn on" "$OUT/ui_accuracy.xml" --exact >/dev/null 2>&1 \
      && say "Google \"Location Accuracy\" penceresi: \"Turn on\"a dokunuldu"
    sleep 3
  fi
}

# Koyu temada çekilen harita görüntüsü: harita yine açık pastel renklerle çizili mi
# (D77: koyu tema haritayı etkilemez). map_check.py açık paletin renklerini arar.
check_dark_map() {
  local json ok=0
  json=$(python3 scripts/ci/map_check.py "$1" 2>/dev/null) && ok=1
  if [ "$ok" = 1 ]; then
    pass "$2: koyu temada harita açık renkli çizildi — $json"
  else
    fail "$2: koyu temada harita açık renkli çizilmedi — ${json:-görüntü yok}"
  fi
}

# Gece harita teması (D87): stil çalışırken değişti; görüntüde gece renkleri var mı?
check_night_map() {
  local json ok=0
  json=$(python3 scripts/ci/map_check.py "$1" --theme night 2>/dev/null) && ok=1
  if [ "$ok" = 1 ]; then
    pass "$2: Gece harita teması çizildi (stil çalışırken değişti) — $json"
  else
    fail "$2: Gece harita teması ekranda görünmüyor — ${json:-görüntü yok}"
  fi
}

# Yeni buluşma iğnesi ekran görüntüsünde GERÇEKTEN çizili mi? Harita sorgusu
# iğneyi bulsa da ekrandaki görüntü donmuş olabilir (bkz. DECISIONS D36).
# Test, iğnenin yerini E2E_PIN:<ekran>:x:y, sayıma katılmayacak kutuları
# E2E_PINAVOID:<ekran>:x0:y0:x1:y1 olarak yazar. $1 log, $2 önek, $3 etiket,
# $4 bildirilmesi zorunlu ekran (boş olabilir)
check_pins() {
  local log="$1" prefix="$2" label="$3" must="${4:-}" shot x y json rc seen=""
  local -a args
  while IFS=: read -r shot x y; do
    seen="$seen $shot"
    args=()
    while IFS=: read -r ax0 ay0 ax1 ay1; do
      args+=("--avoid=$ax0,$ay0,$ax1,$ay1")
    done < <(grep -ao "E2E_PINAVOID:$shot:[0-9-]*:[0-9-]*:[0-9-]*:[0-9-]*" "$log" | cut -d: -f3-)
    if [ ! -f "$OUT/shots/$prefix$shot.png" ]; then
      fail "$label: buluşma iğnesi ekranda mı ($shot) — ekran görüntüsü yok"
      continue
    fi
    json=$(python3 -I scripts/ci/pin_check.py "$OUT/shots/$prefix$shot.png" "$x" "$y" "${args[@]}" 2>&1)
    rc=$?
    if [ "$rc" = 0 ]; then
      pass "$label: yeni buluşma iğnesi ekranda gerçekten çizili ($shot) — $json"
    elif [ "$rc" = 2 ]; then
      # İğnenin yeri o anda büyük ölçüde avatarlarla örtülü: karar verilemedi.
      say "⚠️ $label: iğne ekranda doğrulanamadı ($shot; yeri başka simgelerle örtülü) — $json"
    else
      fail "$label: yeni buluşma iğnesi ekranda görünmüyor ($shot; harita görüntüsü donmuş olabilir) — $json"
    fi
  done < <(grep -ao "E2E_PIN:[A-Za-z0-9_]*:[0-9-]*:[0-9-]*" "$log" | cut -d: -f2- | awk '!s[$0]++')
  if [ -n "$must" ] && [[ " $seen " != *" $must "* ]]; then
    fail "$label: yeni buluşma iğnesinin ekrandaki yeri bildirilmedi ($must)"
  fi
}

# Emülatörün Android sistemi (system_server) çöktüyse rapora altyapı hatası
# olarak yaz: uygulamanın değil emülatörün sorunu, yeniden çalıştırmak yeter.
note_system_death() {
  if grep -q "DeadSystemException" "$1" 2>/dev/null; then
    say "⚠️ ALTYAPI: emülatörün Android sistemi çöktü (DeadSystemException). Uygulama hatası değil; işi yeniden çalıştır."
  fi
}

# Emülatör süreci tamamen kaybolursa (CI #38: izin testi sırasında sessizce
# kapandı, adb'de cihaz kalmadı) aynı ayarlarla yeniden başlat. Seçenekler
# ci.yml'deki android-emulator-runner'ın kullandıklarıyla aynı (AVD adı "test").
device_online() { [ "$(adb get-state 2>/dev/null | tr -d '\r')" = device ]; }
revive_emulator() {
  local i
  # Kısa bir kopukluk ("offline") olabilir: önce 30 sn bekle.
  for i in 1 2 3 4 5 6; do device_online && return 0; sleep 5; done
  say "⚠️ ALTYAPI: emülatör kayboldu (adb'de cihaz yok); aynı ayarlarla yeniden başlatılıyor."
  { date; free -h; sudo -n dmesg 2>/dev/null | grep -iE "out of memory|oom|killed process|qemu|segfault" | tail -30
    pgrep -a qemu; } > "$OUT/emulator_lost.txt" 2>&1
  cat "$OUT/emulator_lost.txt"
  pkill -f qemu-system 2>/dev/null && sleep 3
  nohup "$ANDROID_HOME/emulator/emulator" -port 5554 -avd test -no-window \
    -gpu "${E2E_GPU:-swiftshader_indirect}" -noaudio -no-boot-anim -camera-back none \
    > "$OUT/emulator_restart.txt" 2>&1 &
  for i in $(seq 1 60); do   # en çok 5 dk
    [ "$(adb shell getprop sys.boot_completed < /dev/null 2>/dev/null | tr -d '\r')" = 1 ] && break
    sleep 5
  done
  if ! device_online; then
    say "⚠️ ALTYAPI: emülatör yeniden başlatılamadı (emulator_restart.txt)."
    return 1
  fi
  prepare_device
  say "Emülatör yeniden başlatıldı; testler sürüyor."
}

# Sistem yeniden ayağa kalkana kadar bekle (en çok 2 dk). Emülatör tamamen
# kaybolduysa önce yeniden başlat.
wait_system() {
  local i
  device_online || revive_emulator || return 1
  for i in $(seq 1 24); do
    if [ "$(adb shell getprop sys.boot_completed < /dev/null 2>/dev/null | tr -d '\r')" = 1 ] &&
       adb shell service check activity < /dev/null 2>/dev/null | grep -q ": found"; then
      return 0
    fi
    sleep 5
  done
  say "⚠️ ALTYAPI: emülatör sistemi 2 dk içinde ayağa kalkmadı."
}

# `flutter test` (entegrasyon testi) çalıştırır ve çıktısındaki işaretleri izler:
#  E2E_CHECKPOINT:<ad> → ekran görüntüsü, E2E_PROBE:<ad> → dumpsys kaydı,
#  E2E_ACTION:home → background_trip, E2E_ACTION:resume → resume_trip,
#  E2E_ACTION:stop_dialogs → sistem pencereleri betiğini durdur,
#  E2E_ACTION:tap|longpress:x:y → gerçek
#  dokunuş (adb shell input), E2E_PNG → cihazda üretilen görsel.
# Test içindeki print'ler logcat'e değil flutter test çıktısına gider; GitHub'da
# varsayılan "github" raporlayıcısı çıktıyı test bitene kadar tuttuğu için
# --reporter expanded şart (yoksa ekran görüntüleri yanlış anda alınır).
# Kullanım: run_flutter_test <önek> <paket> <log> <flutter test argümanları...>
# Süre sınırı: emülatörün Android sistemi çökünce ("The system died", CI #27)
# test bir saat takılıp işin tamamını zaman aşımına düşürüyordu. Normal süre
# 5–10 dk; sınır E2E_TEST_TIMEOUT saniye (varsayılan 25 dk). Aşılırsa çıkış 124.
# Takılma bekçisi (CI #44 firebase): uygulamanın ekranı testin 5. saniyesinde
# yeniden yaratıldı; test eski ekrana bağlı kalıp kare beklerken 23 dk hiç çıktı
# vermedi. Test başladıktan sonra E2E_STALL_SECS (8 dk) çıktı gelmezse durdurulur
# ($2 dosyasına neden yazılır). Test her adımda satır yazar; derleme sırasında
# (ilk test satırından önce) sınır 30 dk.
stall_watch() {
  local log="$1" flag="$2" lim age
  while sleep 20; do
    [ -f "$log" ] || continue
    if grep -qE '^[0-9]{2}:[0-9]{2} \+' "$log"; then lim="${E2E_STALL_SECS:-480}"; else lim=1800; fi
    age=$(( $(date +%s) - $(stat -c %Y "$log") ))
    if [ "$age" -gt "$lim" ]; then
      echo "$age sn çıktı yok; son satır: $(grep -v '^[[:space:]]*$' "$log" | tail -1 | cut -c1-160)" > "$flag"
      pkill -f "flutter_tools.snapshot test" 2>/dev/null || true
      return
    fi
  done
}

# Akış testleri (it_, fb_) takılırsa uygulama verisi silinip bir kez baştan
# denenir; izin testi (perm_) denenmez: sistem pencereleri betiği o sırada
# durmuş olabilir.
run_flutter_test() {
  local prefix="$1" pkg="$2" log="$3" rc flag="$OUT/hang_$1.txt" try
  for try in 1 2; do
    rm -f "$flag"
    stall_watch "$log" "$flag" &
    local watch=$!
    run_flutter_test_once "$@"
    rc=$?
    kill "$watch" 2>/dev/null; wait "$watch" 2>/dev/null
    [ -f "$flag" ] || return "$rc"
    say "⚠️ $prefix akış testi takıldı ($(cat "$flag")); durduruldu"
    if [ "$try" = 2 ] || [ "$prefix" = perm_ ]; then
      fail "${prefix} akış testi takıldı ve durduruldu ($(cat "$flag"))"
      return "$rc"
    fi
    adb shell am force-stop "$pkg" >/dev/null 2>&1 || true
    adb shell pm clear "$pkg" >/dev/null 2>&1 || true
    say "↻ $prefix akış testi baştan bir kez daha deneniyor"
  done
  return "$rc"
}

run_flutter_test_once() {
  local prefix="$1" pkg="$2" log="$3"; shift 3
  : > "$log"
  timeout -k 30 "${E2E_TEST_TIMEOUT:-1500}" \
    flutter test --reporter expanded "$@" 2>&1 | while IFS= read -r line; do
    printf '%s\n' "$line"
    printf '%s\n' "$line" >> "$log"
    case "$line" in
      *E2E_CHECKPOINT:*)
        n="${line##*E2E_CHECKPOINT:}"; n="$(printf '%s' "$n" | tr -cd 'A-Za-z0-9_-')"
        adb exec-out screencap -p < /dev/null > "$OUT/shots/$prefix$n.png" 2>/dev/null ;;
      *E2E_PROBE:*)
        n="${line##*E2E_PROBE:}"; n="$(printf '%s' "$n" | tr -cd 'A-Za-z0-9_-')"
        probe "$n" "$pkg" ;;
      *E2E_ACTION:tap:*)
        # Gerçek Android dokunuşu (parmakla aynı giriş yolu), fiziksel piksel.
        xy="${line##*E2E_ACTION:tap:}"
        x="$(printf '%s' "${xy%%:*}" | tr -cd '0-9')"; y="$(printf '%s' "${xy#*:}" | tr -cd '0-9')"
        [ -n "$x" ] && [ -n "$y" ] && adb shell input tap "$x" "$y" < /dev/null ;;
      *E2E_ACTION:longpress:*)
        # Gerçek uzun basma: aynı noktada 1,5 sn süren "kaydırma".
        xy="${line##*E2E_ACTION:longpress:}"
        x="$(printf '%s' "${xy%%:*}" | tr -cd '0-9')"; y="$(printf '%s' "${xy#*:}" | tr -cd '0-9')"
        [ -n "$x" ] && [ -n "$y" ] && adb shell input swipe "$x" "$y" "$x" "$y" 1500 < /dev/null ;;
      *E2E_ACTION:stop_dialogs*)
        # Sistem pencereleri betiği (uiautomator) dursun: açtığı erişilebilirlik
        # bağlantısı test bitimine denk gelirse Flutter test çerçevesi testi düşürüyor.
        [ -n "${DLG:-}" ] && kill "$DLG" 2>/dev/null ;;
      *E2E_ACTION:resume*)
        resume_trip "$pkg" & ;;
      *E2E_ACTION:home*)
        background_trip "$prefix" "$pkg" & ;;
      *E2E_PNG:*)
        # Cihazda üretilen bir PNG (avatar vb.), parça parça: ad:i:n:base64
        IFS=: read -r n i total chunk <<< "${line##*E2E_PNG:}"
        n="$(printf '%s' "$n" | tr -cd 'A-Za-z0-9_-')"
        mkdir -p "$OUT/avatars"
        [ "$i" = 1 ] && : > "$OUT/avatars/$prefix$n.b64"
        printf '%s' "$chunk" | tr -cd 'A-Za-z0-9+/=' >> "$OUT/avatars/$prefix$n.b64"
        if [ "$i" = "$total" ]; then
          base64 -d "$OUT/avatars/$prefix$n.b64" > "$OUT/avatars/$prefix$n.png" 2>/dev/null || true
          rm -f "$OUT/avatars/$prefix$n.b64"
          # Önizleme: gri zemin üzerinde 3 kat büyütülmüş (saydamlık görünsün)
          convert "$OUT/avatars/$prefix$n.png" -background '#9e9e9e' -flatten \
            -filter point -resize 300% "$OUT/shots/${prefix}png_$n.png" 2>/dev/null || true
        fi ;;
    esac
  done
  return "${PIPESTATUS[0]}"
}

# Entegrasyon testi sonuç satırlarını rapora ekle. $1: log, $2: etiket
report_it() {
  while IFS= read -r l; do
    case "$l" in
      E2E_PASS:*) echo "- ✅ $2${l#E2E_PASS: }" >> "$REPORT" ;;
      E2E_FAIL:*) echo "- ❌ $2${l#E2E_FAIL: }" >> "$REPORT" ;;
      E2E_LAYERS:*) echo "- 🗺️ $2Ekranda çizili öğe sayıları: ${l#E2E_LAYERS: }" >> "$REPORT" ;;
      E2E_TIMING:*) echo "- ⏱️ $2${l#E2E_TIMING: }" >> "$REPORT" ;;
    esac
  done < <(grep -E "E2E_(PASS|FAIL|TIMING):" "$1" | sed 's/^.*\(E2E_\)/\1/' | awk '!seen[$0]++'; grep -E "E2E_LAYERS:" "$1" | sed 's/^.*\(E2E_\)/\1/' | tail -1)
}

# Cihaz ayarları (başta ve emülatör yeniden başlatılınca).
prepare_device() {
  adb wait-for-device
  # Yeniden başlatmada android-emulator-runner'ın yaptığını burada yap.
  local a
  for a in window_animation_scale transition_animation_scale animator_duration_scale; do
    adb shell settings put global "$a" 0.0 2>/dev/null || true
  done
  adb shell settings put system screen_off_timeout 1800000 || true
  adb shell svc power stayon true || true
  adb shell input keyevent KEYCODE_WAKEUP || true
  adb shell wm dismiss-keyguard 2>/dev/null || true
  # 2 çekirdekli CI makinesinde sistem bazen "... isn't responding" penceresi açıp
  # uygulamanın ve izin pencerelerinin önüne geçiyor (Firebase Test Lab da kapatır).
  adb shell settings put global hide_error_dialogs 1 2>/dev/null || true
  adb shell settings put secure anr_show_background 0 2>/dev/null || true
  # Konum servisini aç, emülatöre Kadıköy konumunu ver (boylam enlem).
  adb shell cmd location set-location-enabled true 2>/dev/null || true
  adb shell settings put secure location_mode 3 2>/dev/null || true
  adb emu geo fix 29.0287 40.9876 || true
}
prepare_device
say "Emülatör: Android $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r')), $(adb shell wm size | tr -d '\r'), $(adb shell wm density | tr -d '\r')"
DEVICE=$(adb devices | awk 'NR>1 && $2=="device" {print $1; exit}')

suite_main() {
# --------------------------------------------------------------------------- A
section "A) Kurulum ve güncelleme (\"Uygulama yüklenmedi\" hatası)"
for f in apk/run3/*.apk apk/run5/*.apk apk/prev/*.apk "$NEW_APK"; do
  [ -f "$f" ] || continue
  badge=$("$BT/aapt" dump badging "$f" 2>/dev/null | head -1 | sed 's/ platformBuild.*//')
  say "\`$(basename "$(dirname "$f")")/$(basename "$f")\` → $badge — imza SHA-256: \`$(cert_of "$f")\`"
done
OLD3=$(ls apk/run3/*.apk 2>/dev/null | head -1)
OLD5=$(ls apk/run5/*.apk 2>/dev/null | head -1)
if [ -n "$OLD3" ] && [ -n "$OLD5" ]; then
  r=$(install_apk "$OLD3"); say "Telefondaki durum: eski APK (CI #3) kuruldu → $r"
  r=$(install_apk -r "$OLD5"); say "Üstüne CI #5 APK'sı kurulmaya çalışıldı → $r"
  if echo "$r" | grep -q "INSTALL_FAILED_UPDATE_INCOMPATIBLE"; then
    pass "TEŞHİS doğrulandı: CI #5, CI #3'ten farklı anahtarla imzalı → Android güncellemeyi reddediyor (telefondaki \"Uygulama yüklenmedi\")"
  elif [ "$(cert_of "$OLD3")" != "$(cert_of "$OLD5")" ]; then
    pass "TEŞHİS: CI #3 ve CI #5 farklı anahtarlarla imzalı (telefondaki \"Uygulama yüklenmedi\" nedeni)"
  fi
  r=$(install_apk -r "$NEW_APK")
  if echo "$r" | grep -q Success; then
    pass "Yeni demo APK, eski \"Arkada\" telefonda yüklüyken sorunsuz kuruldu"
  else
    fail "Yeni demo APK eski uygulamanın yanına kurulamadı: $r"
  fi
  adb uninstall "$APP_PKG" >/dev/null 2>&1 || true
else
  say "Eski APK'lar indirilemedi (süresi dolmuş olabilir); senaryo atlandı."
fi
PREV_APK=$(ls apk/prev/*.apk 2>/dev/null | head -1)
if [ -n "$PREV_APK" ]; then
  adb uninstall "$PKG" >/dev/null 2>&1 || true
  r=$(install_apk "$PREV_APK"); say "Önceki CI demo APK'sı ($(basename "$PREV_APK")) kuruldu → $r"
  r=$(install_apk -r "$NEW_APK")
  if [ "$(pkg_of "$PREV_APK")" != "$(pkg_of "$NEW_APK")" ]; then
    # Uygulama kimliği değiştiyse (D79) bu bir güncelleme değil, yan yana kurulum.
    say "⚠️ Önceki demo APK'nın uygulama kimliği farklı (\`$(pkg_of "$PREV_APK")\` → \`$(pkg_of "$NEW_APK")\`): güncelleme testi bu sefer atlandı → $r"
  elif echo "$r" | grep -q Success; then
    pass "Yeni demo APK, bir öncekinin ÜSTÜNE güncelleme olarak kuruldu (imza sabit)"
  elif [ "$(cert_of "$PREV_APK")" != "$(cert_of "$NEW_APK")" ]; then
    say "⚠️ Önceki demo APK farklı anahtarla imzalı (anahtar geçişi ya da kalıcı anahtar yokken geçici anahtar, D78): $r"
  else
    fail "Aynı imzaya rağmen güncelleme kurulamadı: $r"
  fi
fi
adb uninstall "$PKG" >/dev/null 2>&1 || true
adb uninstall "$APP_PKG" >/dev/null 2>&1 || true
# Eski kimlikli APK'lar da (ör. D79 öncesi) emülatörde kalmasın.
for f in apk/run3/*.apk apk/run5/*.apk apk/prev/*.apk; do
  [ -f "$f" ] || continue
  p=$(pkg_of "$f"); [ -n "$p" ] && adb uninstall "$p" >/dev/null 2>&1 || true
done

dump_now

# --------------------------------------------------------------------------- B
section "B) Gerçek ilk açılış: izin diyalogları, ön plan servisi, arka planda paylaşım"
run_perm_test() {
  start_geo 0.0001
  python3 scripts/ci/system_dialogs.py "$OUT" > "$OUT/system_dialogs_stdout.txt" 2>&1 &
  DLG=$!
  run_flutter_test "perm_" "$APP_PKG" "$OUT/permissions.log" \
    integration_test/permissions_test.dart -d "$DEVICE" --no-pub
  PT=$?
  kill "$DLG" 2>/dev/null; DLG=""
  stop_geo
}
run_perm_test
# Test bir doğrulama yapmadan yarıda koptuysa ("did not complete", hiç E2E_FAIL yok)
# uygulama bağlantısı kopmuştur (CI #32: emülatör, rıza ekranında bağlantıyı
# düşürdü; uygulama çökmedi). Bu altyapı hatası: temiz kurulumla bir kez daha dene.
if [ "$PT" -ne 0 ] && grep -q "did not complete" "$OUT/permissions.log" \
    && ! grep -q "E2E_FAIL" "$OUT/permissions.log"; then
  say "⚠️ İzin akışı testi yarıda koptu (uygulama bağlantısı, altyapı). Temiz kurulumla bir kez daha deneniyor."
  cp "$OUT/permissions.log" "$OUT/permissions_try1.log"
  [ -f "$OUT/system_dialogs.txt" ] && mv "$OUT/system_dialogs.txt" "$OUT/system_dialogs_try1.txt"
  adb uninstall "$APP_PKG" >/dev/null 2>&1 || true
  wait_system
  run_perm_test
fi
report_it "$OUT/permissions.log" ""
be=$(grep -ao "Impeller rendering backend ([A-Za-z]*)" "$OUT/permissions.log" | head -1)
[ -n "$be" ] && say "Flutter çizimi: $be"
taps() { grep -c "SYSTEM_TAP $1" "$OUT/system_dialogs.txt" 2>/dev/null || true; }
say "Sistem pencereleri: konum diyaloğu $(taps location_while_in_use) kez, \"Allow all the time\" sayfası $(taps location_allow_all_the_time) kez, bildirim diyaloğu $(taps notifications_allow) kez açıldı"
[ "$(taps location_allow_all_the_time)" = "1" ] \
  && pass "Arka plan izni için ayar sayfası tam BİR kez açıldı (eski çift ekran hatası yok)" \
  || fail "Arka plan ayar sayfası $(taps location_allow_all_the_time) kez açıldı (beklenen 1)"
if [ -f "$OUT/probe_fg_services.txt" ]; then
  fgs_on "$OUT/probe_fg_services.txt" && pass "Konum ön plan servisi çalışıyor (uygulama açıkken)" \
    || fail "Konum ön plan servisi çalışmıyor (uygulama açıkken)"
  grep -q "sharing your location" "$OUT/probe_fg_notifications.txt" \
    && pass "Kalıcı bildirim görünüyor: \"Arkada is sharing your location\"" \
    || fail "Paylaşım bildirimi görünmüyor"
fi
if [ -f "$OUT/probe_bg_services.txt" ]; then
  fgs_on "$OUT/probe_bg_services.txt" && pass "Uygulama arka plandayken ön plan servisi sürüyor" \
    || fail "Uygulama arka plana geçince konum servisi durdu"
fi
if [ -f "$OUT/probe_ghost_services.txt" ]; then
  fgs_on "$OUT/probe_ghost_services.txt" && fail "Hayalet modda konum servisi hâlâ açık" \
    || pass "Hayalet modda konum servisi ve bildirimi kapandı"
fi
if [ "$PT" -eq 0 ]; then pass "İzin akışı testi geçti"; else fail "İzin akışı testi başarısız (çıkış $PT)"; fi
adb logcat -d > "$OUT/logcat_permissions.txt" 2>/dev/null || true
note_system_death "$OUT/logcat_permissions.txt"
wait_system

dump_now

# --------------------------------------------------------------------------- C
section "C) Bütün akışlar — mock mod (karşılama, harita, 3B, avatar, yol tarifi, buluşma, yarış, durum, Geliyorum, şerit, hayalet, dil, koyu tema, harita teması, hesap silme)"
adb shell pm clear "$APP_PKG" >/dev/null 2>&1 || true
run_flutter_test "it_" "$APP_PKG" "$OUT/integration.log" \
  integration_test/app_test.dart -d "$DEVICE" --no-pub --dart-define=E2E_GPU="${E2E_GPU:-}" \
  --dart-define=PLACE_SEARCH=demo --dart-define=DEMO_BOT_CHAT=false
IT=$?
report_it "$OUT/integration.log" ""
[ -f "$OUT/shots/it_17_after_resume.png" ] && check_resume_map "$OUT/shots/it_17_after_resume.png" "Mock mod"
[ -f "$OUT/shots/it_16b_dark_map.png" ] && check_dark_map "$OUT/shots/it_16b_dark_map.png" "Mock mod"
[ -f "$OUT/shots/it_16c_night_map.png" ] && check_night_map "$OUT/shots/it_16c_night_map.png" "Mock mod"
# İğnenin ekranda piksel olarak çizildiği yalnız swangle'da görülebilir;
# swiftshader_indirect simge katmanlarını ekrana çizmiyor (ci.yml, D82).
if [ "${E2E_GPU:-}" = swangle ]; then
  check_pins "$OUT/integration.log" "it_" "Mock mod" "11_meetup_pins"
else
  say "⚠️ Mock mod: iğnenin ekranda çizildiği denetlenmedi (GPU modu ${E2E_GPU:-?} simgeleri çizmiyor; harita sorgusu iğneyi buldu mu, akış testinde)"
fi
if [ "$IT" -eq 0 ]; then pass "Akış testi (mock) geçti"; else fail "Akış testi (mock) başarısız (çıkış $IT)"; fi
[ "$IT" -eq 124 ] && say "⏱️ Akış testi süre sınırını aştı (${E2E_TEST_TIMEOUT:-1500} sn)"
adb logcat -d > "$OUT/logcat_integration.txt" 2>/dev/null || true
note_system_death "$OUT/logcat_integration.txt"
wait_system
adb uninstall "$APP_PKG" >/dev/null 2>&1 || true
# Testin ölçtüğü düğme konumları (fiziksel piksel) → release duman testinde dokunmak için.
grep -o "E2E_COORD:[a-z_]*:[0-9]*:[0-9]*:[0-9]*:[0-9]*" "$OUT/integration.log" | awk '!s[$0]++' > "$OUT/coords.txt" || true
coord() {  # ekranda görünüyorsa "x y"
  awk -F: -v k="$1" '$2==k && $4 < $6 - 120 && $4 > 60 {print $3" "$4; exit}' "$OUT/coords.txt"
}

dump_now

# --------------------------------------------------------------------------- D
section "D) Release APK duman testi (indirilecek dosyanın kendisi; gerçek GPS)"
r=$(install_apk "$NEW_APK")
if echo "$r" | grep -q Success; then pass "Release APK kuruldu"; else fail "Release APK kurulamadı: $r"; fi
r=$(install_apk -r "$NEW_APK")
if echo "$r" | grep -q Success; then pass "Aynı APK üstüne güncelleme olarak kuruldu"; else fail "Güncelleme kurulumu başarısız: $r"; fi
# İzin diyalogları B'de test edildi; burada önceden verilir.
for p in ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION ACCESS_BACKGROUND_LOCATION POST_NOTIFICATIONS; do
  adb shell pm grant "$PKG" "android.permission.$p" 2>/dev/null || true
done
adb logcat -c; adb logcat -b crash -c 2>/dev/null || true
start_geo 0.00003

adb shell am start -W -n "$PKG/$ACT" | tr -d '\r' | grep -E "Status|TotalTime" || true
sleep 15
# Temiz kurulum: önce karşılama sayfaları (D85) → "Atla". Konumu C'deki akış testi ölçtü.
shot smoke_00_intro
xy=$(coord intro_skip)
if [ -n "$xy" ]; then
  # shellcheck disable=SC2086
  adb shell input tap $xy; say "Karşılama sayfalarında \"Atla\"ya dokunuldu (x y = $xy)"
else
  python3 scripts/ci/ui_tap.py "Atla" "$OUT/ui_intro.xml" --exact \
    || python3 scripts/ci/ui_tap.py "Skip" "$OUT/ui_intro.xml" --exact \
    || say "Karşılama \"Atla\" düğmesi bulunamadı (sayfa çıkmadıysa sorun değil)"
fi
sleep 4
shot smoke_01_launch
xy=$(coord demo)
if [ -n "$xy" ]; then
  # shellcheck disable=SC2086
  adb shell input tap $xy; say "Giriş ekranında \"Demo\" hesabına dokunuldu (x y = $xy)"
else
  python3 scripts/ci/ui_tap.py "Demo" "$OUT/ui_login.xml" --exact || say "Demo düğmesinin konumu bilinmiyor"
fi
# Açık rıza ekranı (D42, D68): üç kutu + "Kabul ediyorum". Konumları C'deki akış testi ölçtü.
sleep 10
shot smoke_01b_consent
for k in consent_age consent_accept consent_terms consent_continue; do
  xy=$(coord "$k")
  if [ -n "$xy" ]; then
    # shellcheck disable=SC2086
    adb shell input tap $xy
  else
    case "$k" in
      consent_age) python3 scripts/ci/ui_tap.py "13" "$OUT/ui_consent.xml" || true ;;
      consent_accept) python3 scripts/ci/ui_tap.py "rıza" "$OUT/ui_consent.xml" \
        || python3 scripts/ci/ui_tap.py "consent" "$OUT/ui_consent.xml" || true ;;
      consent_terms) python3 scripts/ci/ui_tap.py "okudum ve kabul" "$OUT/ui_consent.xml" \
        || python3 scripts/ci/ui_tap.py "read and accept" "$OUT/ui_consent.xml" || true ;;
      consent_continue) python3 scripts/ci/ui_tap.py "Kabul ediyorum" "$OUT/ui_consent.xml" --exact \
        || python3 scripts/ci/ui_tap.py "I agree" "$OUT/ui_consent.xml" --exact || true ;;
    esac
  fi
  sleep 2
done
say "Rıza ekranında üç kutu işaretlenip \"Kabul ediyorum\"a dokunuldu"
sleep 25
dismiss_accuracy
shot smoke_02_map
if python3 scripts/ci/map_check.py "$OUT/shots/smoke_02_map.png" > "$OUT/map_check_normal.json"; then
  pass "Release APK: giriş yapıldı, harita piksel olarak çizildi — $(cat "$OUT/map_check_normal.json")"
else
  fail "Release APK: harita çizilmemiş görünüyor — $(cat "$OUT/map_check_normal.json")"
fi
xy=$(coord walking)
if [ -n "$xy" ]; then
  # shellcheck disable=SC2086
  adb shell input tap $xy
  sleep 15
  shot smoke_03_walking_3d
  python3 scripts/ci/map_check.py "$OUT/shots/smoke_03_walking_3d.png" > "$OUT/map_check_walking.json" || true
  say "Yürüyüş (3B) ekranı piksel analizi: $(cat "$OUT/map_check_walking.json")"
  xy=$(coord driving)
  # shellcheck disable=SC2086
  [ -n "$xy" ] && adb shell input tap $xy
  sleep 4
fi
probe release "$PKG"
fgs_on "$OUT/probe_release_services.txt" && pass "Release APK: konum ön plan servisi çalışıyor" \
  || fail "Release APK: konum ön plan servisi çalışmıyor"
grep -q "sharing your location" "$OUT/probe_release_notifications.txt" \
  && pass "Release APK: paylaşım bildirimi görünüyor" || fail "Release APK: paylaşım bildirimi yok"
adb shell input keyevent KEYCODE_HOME
# En az bir "kalp atışı" (dakikada bir) arka planda geçsin (D35).
sleep 75
probe release_bg "$PKG"
fgs_on "$OUT/probe_release_bg_services.txt" && pass "Release APK arka plandayken konum paylaşımı sürüyor" \
  || fail "Release APK arka plana geçince konum servisi durdu"
adb shell cmd statusbar expand-notifications 2>/dev/null || true
sleep 3
shot smoke_04_notification
adb shell cmd statusbar collapse 2>/dev/null || true
adb shell am start -W -n "$PKG/$ACT" >/dev/null 2>&1
sleep 8
shot smoke_05_resume
check_resume_map "$OUT/shots/smoke_05_resume.png" "Release APK"
stop_geo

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
adb shell am force-stop "$PKG" || true
}

suite_firebase() {
# --------------------------------------------------------------------------- E
section "E) Firebase Emulator Suite modu (gerçek Firebase SDK'ları + güvenlik kuralları)"
if [ -d firebase/node_modules ]; then
  ( cd firebase && JAVA_TOOL_OPTIONS="-Xmx768m" exec npx firebase emulators:start --only auth,firestore \
      --project demo-arkada --config ../firebase.json ) > "$OUT/firebase_emulators.txt" 2>&1 &
  FBE=$!
  up=0
  for _ in $(seq 1 120); do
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
    run_flutter_test "fb_" "$APP_PKG" "$OUT/integration_emulator.log" \
      integration_test/app_test.dart -d "$DEVICE" --no-pub \
      --dart-define=BACKEND=emulator --dart-define=EMULATOR_HOST=10.0.2.2 \
      --dart-define=E2E_GPU="${E2E_GPU:-}" --dart-define=PLACE_SEARCH=demo
    IT2=$?
    kill "$SIM" 2>/dev/null || true
    report_it "$OUT/integration_emulator.log" "[Firebase emulator] "
    # Hesap silme (D94): testin sildiği hesabın Auth kaydı ve Firestore verisi
    # emulator'de gerçekten kalmadı mı? (yönetici yetkisiyle, kurallar atlanır)
    del_uid=$(grep -ao "E2E_DELETED_UID:[A-Za-z0-9_]*" "$OUT/integration_emulator.log" | tail -1 | cut -d: -f2)
    if [ -n "$del_uid" ]; then
      if json=$(cd firebase && node scripts/check_deleted.mjs "$del_uid" 2>&1); then
        pass "[Firebase emulator] silinen hesabın Auth kaydı ve bütün verisi gitti — $json"
      else
        fail "[Firebase emulator] silinen hesaptan kalanlar var — $json"
      fi
    elif [ "$IT2" -eq 0 ]; then
      fail "[Firebase emulator] hesap silme bölümü çalışmadı (E2E_DELETED_UID yok)"
    else
      say "⚠️ [Firebase emulator] hesap silme bölümüne gelinmedi; silme denetimi atlandı"
    fi
    [ -f "$OUT/shots/fb_17_after_resume.png" ] && check_resume_map "$OUT/shots/fb_17_after_resume.png" "[Firebase emulator]"
    [ -f "$OUT/shots/fb_16b_dark_map.png" ] && check_dark_map "$OUT/shots/fb_16b_dark_map.png" "[Firebase emulator]"
    [ -f "$OUT/shots/fb_16c_night_map.png" ] && check_night_map "$OUT/shots/fb_16c_night_map.png" "[Firebase emulator]"
    if [ "$IT2" -eq 0 ]; then
      pass "Akış testi (Firebase emulator modu) geçti"
    else
      fail "Akış testi (Firebase emulator modu) başarısız (çıkış $IT2)"
    fi
    adb logcat -d > "$OUT/logcat_emulator_mode.txt" 2>/dev/null || true
  else
    fail "Firebase emulator'ü açılamadı (firebase_emulators.txt)"
  fi
  kill "$FBE" 2>/dev/null || true
  pkill -f "cloud-firestore-emulator" 2>/dev/null || true
else
  say "firebase/node_modules yok; emulator modu atlandı"
fi
}

[ "$SUITE" = main ] || [ "$SUITE" = all ] && suite_main
[ "$SUITE" = firebase ] || [ "$SUITE" = all ] && suite_firebase

section "Sonuç"
if [ "$FAIL" -eq 0 ]; then say "HEPSİ GEÇTİ"; else say "HATALAR VAR"; fi
exit "$FAIL"
