#!/usr/bin/env bash
# iOS simülatöründe derleme + uçtan uca test (CI: ci.yml → "ios" işi, macOS).
# Her push'ta ve elle başlatmada çalışır (D83).
#
# Kullanım:
#   ios_e2e.sh boot   simülatörü seçip açmaya başlar (beklemez), UDID'yi
#                     GITHUB_ENV'e yazar: ilk açılış ~5 dk, derlemeyle aynı anda.
#   ios_e2e.sh        testi çalıştırır.
set -uo pipefail

OUT="${E2E_OUT:-ios-out}"
mkdir -p "$OUT/shots"
REPORT="$OUT/report.md"

pick_udid() {
  xcrun simctl list devices available -j | python3 -c '
import json, sys
d = json.load(sys.stdin)["devices"]
c = [(k, x) for k, v in d.items() if "iOS" in k for x in v if x["name"].startswith("iPhone")]
# En yeni iOS sürümü; o sürümde iPhone SE (375x667, küçük ekran) yerine
# güncel boyutlu bir iPhone tercih edilir.
c.sort(key=lambda kx: (kx[0], "SE" not in kx[1]["name"]))
print(c[-1][1]["udid"] if c else "")'
}

if [ "${1:-}" = boot ]; then
  UDID=$(pick_udid)
  [ -n "$UDID" ] || exit 0
  xcrun simctl boot "$UDID" 2>/dev/null || true
  [ -n "${GITHUB_ENV:-}" ] && echo "IOS_UDID=$UDID" >> "$GITHUB_ENV"
  echo "Simülatör açılıyor: $UDID"
  exit 0
fi

: > "$REPORT"
UDID="${IOS_UDID:-$(pick_udid)}"
if [ -z "$UDID" ]; then
  echo "- ❌ iPhone simülatörü bulunamadı" >> "$REPORT"; exit 1
fi
NAME=$(xcrun simctl list devices | grep "$UDID" | head -1 | sed 's/ (.*//' | xargs)
# sed bütün girdiyi okur: `head` erken kapatınca xcodebuild "Broken pipe" ile çöküyordu.
echo "- Simülatör: $NAME ($UDID), $(xcodebuild -version 2>/dev/null | sed -n 1p)" >> "$REPORT"
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b > "$OUT/bootstatus.log" 2>&1
tail -2 "$OUT/bootstatus.log"
xcrun simctl location "$UDID" set 40.9876,29.0287 2>/dev/null || true

# Takılma bekçisi (CI #41): Flutter iOS'ta "Xcode build done" satırından sonra
# bazen hiç çıktı vermeden takılıyor (flutter/flutter#181771) ve iş 90 dk
# sınırında kesiliyordu. Derleme bittikten sonra 8 dk, öncesinde 30 dk çıktı
# gelmezse testi durdur. Test her adımda satır yazıyor; 8 dk sessizlik normal değil.
watchdog() {
  local log="$1" lim age
  while sleep 30; do
    [ -f "$log" ] || continue
    if grep -q "Xcode build done" "$log"; then lim=480; else lim=1800; fi
    age=$(( $(date +%s) - $(stat -f %m "$log") ))
    if [ "$age" -gt "$lim" ]; then
      echo "TAKILDI: $age sn çıktı yok" > "$OUT/hang.txt"
      pkill -f "flutter_tools.snapshot test" 2>/dev/null
      sleep 10
      pkill -9 -f "flutter_tools.snapshot test" 2>/dev/null
      return
    fi
  done
}

# Takılınca ya da test geçmeyince ne olduğunu görmek için: ekran, uygulamanın
# sistem kaydı ve çökme raporları ($1: ek).
diagnose() {
  local tag="$1"
  xcrun simctl io "$UDID" screenshot "$OUT/shots/ios_${tag}_screen.png" >/dev/null 2>&1 || true
  xcrun simctl spawn "$UDID" log show --style compact --last 20m \
    --predicate 'process == "Runner"' 2>/dev/null | tail -300 > "$OUT/runner_log_$tag.txt" || true
  local f
  for f in $(ls -t ~/Library/Logs/DiagnosticReports/Runner* 2>/dev/null | head -2); do
    head -c 20000 "$f" > "$OUT/crash_${tag}_$(basename "$f").txt"
  done
  xcrun simctl listapps "$UDID" 2>/dev/null | grep -c "app.arkada" | sed 's/^/app.arkada kurulu kayıt sayısı: /' \
    > "$OUT/apps_$tag.txt" || true
}

# $1: deneme adı, sonrası: flutter test ek argümanları
run_it() {
  local tag="$1"; shift
  local log="$OUT/integration_$tag.log"
  : > "$log"
  rm -f "$OUT/hang.txt"
  watchdog "$log" &
  local wd=$!
  flutter test --reporter expanded integration_test/app_test.dart -d "$UDID" \
    --dart-define=PLACE_SEARCH=demo --dart-define=DEMO_BOT_CHAT=false "$@" 2>&1 | while IFS= read -r line; do
    printf '%s\n' "$line"
    printf '%s\n' "$line" >> "$log"
    case "$line" in
      *E2E_CHECKPOINT:*)
        n="${line##*E2E_CHECKPOINT:}"; n="$(printf '%s' "$n" | tr -cd 'A-Za-z0-9_-')"
        xcrun simctl io "$UDID" screenshot "$OUT/shots/ios_$n.png" >/dev/null 2>&1 ;;
      *E2E_PNG:*)
        # Cihazda üretilen avatar PNG'si, parça parça: ad:i:n:base64
        IFS=: read -r n i total chunk <<< "${line##*E2E_PNG:}"
        n="$(printf '%s' "$n" | tr -cd 'A-Za-z0-9_-')"
        mkdir -p "$OUT/avatars"
        [ "$i" = 1 ] && : > "$OUT/avatars/ios_$n.b64"
        printf '%s' "$chunk" | tr -cd 'A-Za-z0-9+/=' >> "$OUT/avatars/ios_$n.b64"
        if [ "$i" = "$total" ]; then
          python3 -c 'import base64,sys; open(sys.argv[2],"wb").write(base64.b64decode(open(sys.argv[1]).read()))' \
            "$OUT/avatars/ios_$n.b64" "$OUT/avatars/ios_$n.png" 2>/dev/null || true
          rm -f "$OUT/avatars/ios_$n.b64"
        fi ;;
    esac
  done
  RC=${PIPESTATUS[0]}
  kill "$wd" 2>/dev/null
  cp "$log" "$OUT/integration.log"
}

set +e
run_it try1
if [ -f "$OUT/hang.txt" ]; then
  echo "- ⚠️ ALTYAPI: test, derlemeden sonra çıktı vermeden takıldı ($(cat "$OUT/hang.txt")); ayrıntılı kayıtla bir kez daha deneniyor." >> "$REPORT"
  diagnose try1
  # Ayrıntılı kayıt (-v): Flutter'ın uygulamayı başlatırken neyi beklediği görünsün.
  run_it try2 -v
  if [ -f "$OUT/hang.txt" ]; then
    echo "- ❌ ALTYAPI: ikinci denemede de takıldı ($(cat "$OUT/hang.txt"))." >> "$REPORT"
    grep -v "E2E_" "$OUT/integration_try2.log" | tail -150 > "$OUT/flutter_verbose_tail.txt"
    diagnose try2
    RC=1
  fi
fi
[ "$RC" -ne 0 ] && [ ! -f "$OUT/runner_log_try1.txt" ] && diagnose fail

grep -E "E2E_(PASS|FAIL|TIMING):" "$OUT/integration.log" | sed 's/^.*E2E_PASS: /- ✅ /; s/^.*E2E_FAIL: /- ❌ /; s/^.*E2E_TIMING: /- ⏱️ /' >> "$REPORT" || true
grep -E "E2E_LAYERS:" "$OUT/integration.log" | tail -1 | sed 's/^.*E2E_LAYERS: /- 🗺️ Ekranda çizili öğe sayıları: /' >> "$REPORT" || true
if [ "$RC" -eq 0 ]; then
  echo "- ✅ iOS entegrasyon testi geçti" >> "$REPORT"
else
  echo "- ❌ iOS entegrasyon testi başarısız (çıkış $RC)" >> "$REPORT"
fi
exit "$RC"
