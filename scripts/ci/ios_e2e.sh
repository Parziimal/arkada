#!/usr/bin/env bash
# iOS simülatöründe derleme + uçtan uca test (CI: ci.yml → "ios" işi, macOS).
# Commit mesajında [ios] varsa ya da elle (workflow_dispatch) çalışır; macOS
# dakikaları pahalı olduğu için her push'ta değil.
set -uo pipefail

OUT="${E2E_OUT:-ios-out}"
mkdir -p "$OUT/shots"
REPORT="$OUT/report.md"
: > "$REPORT"

UDID=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
d = json.load(sys.stdin)["devices"]
c = [(k, x) for k, v in d.items() if "iOS" in k for x in v if x["name"].startswith("iPhone")]
# En yeni iOS sürümü; o sürümde iPhone SE (375x667, küçük ekran) yerine
# güncel boyutlu bir iPhone tercih edilir.
c.sort(key=lambda kx: (kx[0], "SE" not in kx[1]["name"]))
print(c[-1][1]["udid"] if c else "")')
if [ -z "$UDID" ]; then
  echo "- ❌ iPhone simülatörü bulunamadı" >> "$REPORT"; exit 1
fi
NAME=$(xcrun simctl list devices | grep "$UDID" | head -1 | sed 's/ (.*//' | xargs)
echo "- Simülatör: $NAME ($UDID), Xcode $(xcodebuild -version | head -1)" >> "$REPORT"
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl location "$UDID" set 40.9876,29.0287 2>/dev/null || true

set +e
flutter test --reporter expanded integration_test/app_test.dart -d "$UDID" --dart-define=PLACE_SEARCH=demo 2>&1 | while IFS= read -r line; do
  printf '%s\n' "$line"
  printf '%s\n' "$line" >> "$OUT/integration.log"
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

grep -E "E2E_(PASS|FAIL):" "$OUT/integration.log" | sed 's/^.*E2E_PASS: /- ✅ /; s/^.*E2E_FAIL: /- ❌ /' >> "$REPORT" || true
grep -E "E2E_LAYERS:" "$OUT/integration.log" | tail -1 | sed 's/^.*E2E_LAYERS: /- 🗺️ Ekranda çizili öğe sayıları: /' >> "$REPORT" || true
if [ "$RC" -eq 0 ]; then
  echo "- ✅ iOS entegrasyon testi geçti" >> "$REPORT"
else
  echo "- ❌ iOS entegrasyon testi başarısız (çıkış $RC)" >> "$REPORT"
fi
exit "$RC"
