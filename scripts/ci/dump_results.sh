#!/usr/bin/env bash
# E2E sonuçlarını iş loguna ve özet sayfasına yazar. Ekran görüntüleri küçültülüp
# base64 JPEG olarak loga basılır: artifact indirmeden, yalnızca GitHub API'deki
# iş logundan da okunabilsin diye (scripts/ci/extract_from_log.py geri çıkarır).
set -uo pipefail
OUT="${1:-e2e-out}"
MODE="${2:-final}"   # partial: test sürerken ara döküm (özet sayfasına yazmaz)
[ -d "$OUT" ] || { echo "sonuç klasörü yok: $OUT"; exit 0; }
# Daha önce dökülen dosyaları tekrar basma (ara dökümler + son döküm).
STAMP="$OUT/.dumped"
fresh() { [ ! -f "$STAMP" ] || [ "$1" -nt "$STAMP" ]; }
NEXT_STAMP="$(mktemp "$OUT/.stamp.XXXXXX")"

TITLE="${E2E_TITLE:-Android emülatör testleri}"
if [ "$MODE" = final ] && [ -n "${GITHUB_STEP_SUMMARY:-}" ] && [ -f "$OUT/report.md" ]; then
  { echo "# $TITLE"; cat "$OUT/report.md"; } >> "$GITHUB_STEP_SUMMARY"
fi
echo "=====E2E_REPORT_BEGIN"
cat "$OUT/report.md" 2>/dev/null
echo "=====E2E_REPORT_END"

for f in "$OUT"/*.txt "$OUT"/*.json "$OUT"/*.xml; do
  [ -f "$f" ] || continue
  case "$f" in *logcat_*) continue ;; esac
  fresh "$f" || continue
  echo "=====E2E_TEXT_BEGIN $(basename "$f")"
  case "$f" in
    *probe_*_services.txt)       # sadece konum servisi kaydı
      tr -d '\r' < "$f" | awk '/ServiceRecord/{p=0} /GeolocatorLocationService/{p=1} p' | head -60 ;;
    *probe_*_notifications.txt)  # sadece bizim bildirimlerimiz
      tr -d '\r' < "$f" | grep -E "NotificationRecord|android.title|android.text|channel=" \
        | grep -B1 -A3 -iE "arkada|geolocator" | head -60 ;;
    *) head -c 60000 "$f" ;;
  esac
  echo
  echo "=====E2E_TEXT_END"
done
for f in "$OUT"/logcat_*.txt; do
  [ -f "$f" ] || continue
  fresh "$f" || continue
  echo "=====E2E_TEXT_BEGIN $(basename "$f" .txt)_filtered.txt"
  grep -E "E2E_|FATAL|AndroidRuntime|flutter|MapLibre|maplibre|Mbgl|libEGL|OpenGL|geolocator|Geolocator|ForegroundService|PermissionController" "$f" | tail -500
  echo "=====E2E_TEXT_END"
done

TMP="$(mktemp -d)"
for f in "$OUT"/shots/*.png; do
  [ -f "$f" ] || continue
  fresh "$f" || continue
  n="$(basename "$f" .png)"
  if command -v convert >/dev/null 2>&1; then
    convert "$f" -resize 540x -quality 80 "$TMP/$n.jpg" 2>/dev/null || continue
  elif command -v sips >/dev/null 2>&1; then   # macOS
    sips -s format jpeg -s formatOptions 80 --resampleWidth 540 "$f" --out "$TMP/$n.jpg" >/dev/null 2>&1 || continue
  else
    cp "$f" "$TMP/$n.png"; mv "$TMP/$n.png" "$TMP/$n.jpg"
  fi
  echo "=====E2E_FILE_BEGIN $n.jpg"
  python3 -c "import base64,sys,textwrap; print('\\n'.join(textwrap.wrap(base64.b64encode(open(sys.argv[1],'rb').read()).decode(),120)))" "$TMP/$n.jpg"
  echo "=====E2E_FILE_END"
done
rm -rf "$TMP"
# Bu dökümün başladığı an: sonradan yazılan dosyalar bir sonraki dökümde basılır.
mv "$NEXT_STAMP" "$STAMP"
