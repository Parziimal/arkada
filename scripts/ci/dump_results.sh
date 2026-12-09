#!/usr/bin/env bash
# E2E sonuçlarını iş loguna ve özet sayfasına yazar. Ekran görüntüleri küçültülüp
# base64 JPEG olarak loga basılır: artifact indirmeden, yalnızca GitHub API'deki
# iş logundan da okunabilsin diye (scripts/ci/extract_from_log.py geri çıkarır).
set -uo pipefail
OUT="${1:-e2e-out}"
[ -d "$OUT" ] || { echo "sonuç klasörü yok: $OUT"; exit 0; }

if [ -n "${GITHUB_STEP_SUMMARY:-}" ] && [ -f "$OUT/report.md" ]; then
  { echo "# Android emülatör testleri"; cat "$OUT/report.md"; } >> "$GITHUB_STEP_SUMMARY"
fi
echo "=====E2E_REPORT_BEGIN"
cat "$OUT/report.md" 2>/dev/null
echo "=====E2E_REPORT_END"

for f in "$OUT"/*.txt "$OUT"/*.json; do
  [ -f "$f" ] || continue
  case "$f" in *logcat_*) continue ;; esac
  echo "=====E2E_TEXT_BEGIN $(basename "$f")"
  head -c 60000 "$f"
  echo
  echo "=====E2E_TEXT_END"
done
for f in "$OUT"/logcat_*.txt; do
  [ -f "$f" ] || continue
  echo "=====E2E_TEXT_BEGIN $(basename "$f" .txt)_filtered.txt"
  grep -E "E2E_|FATAL|AndroidRuntime|flutter|MapLibre|maplibre|Mbgl|libEGL|OpenGL|geolocator|Geolocator" "$f" | tail -400
  echo "=====E2E_TEXT_END"
done

TMP="$(mktemp -d)"
for f in "$OUT"/shots/*.png; do
  [ -f "$f" ] || continue
  n="$(basename "$f" .png)"
  convert "$f" -resize 540x -quality 80 "$TMP/$n.jpg" 2>/dev/null || continue
  echo "=====E2E_FILE_BEGIN $n.jpg"
  base64 -w 120 "$TMP/$n.jpg"
  echo "=====E2E_FILE_END"
done
rm -rf "$TMP"
