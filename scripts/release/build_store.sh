#!/usr/bin/env bash
# Mağaza derlemesi (DECISIONS D61, D62): Google Play'e yüklenecek AAB.
#
# - Giriş noktası lib/main_prod.dart: yalnız gerçek Firebase, demo kodu yok.
# - Firebase ayarları .env'den okunur (README §5); eksikse durur.
# - Yükleme anahtarıyla imzalanır (ARKADA_KEYSTORE_PATH / _PASSWORD,
#   ARKADA_KEY_ALIAS / ARKADA_KEY_PASSWORD). Anahtar yoksa durur: hata ayıklama
#   anahtarıyla imzalı paket Play'e yüklenemez. Yalnız derlemeyi denemek için
#   ALLOW_DEBUG_SIGNING=1.
# - Sürüm kodu: BUILD_NUMBER, yoksa daldaki commit sayısı (hep artar).
#   Sürüm adı: BUILD_NAME, yoksa pubspec.yaml'daki sürüm. Sürüm kodu uygulamaya
#   APP_BUILD olarak da verilir: Firestore'daki config/app.minBuild'in altındaki
#   sürümler "Güncelleme gerekiyor" ekranı gösterir (D69).
# - Kod karıştırılır (--obfuscate). Çökme kayıtlarını çözmek için gereken
#   semboller build/store-symbols/<sürüm kodu>/ altında: Dart sembolleri ve
#   Android (R8) eşleme dosyası mapping.txt. Her sürümünkini sakla.
# - Çökme raporları (Crashlytics, D73): UPLOAD_CRASHLYTICS_SYMBOLS=1 verilirse
#   Dart sembolleri Firebase'e yüklenir; Crashlytics'teki Dart yığınları
#   okunur olur. Bunun için önce `cd firebase && npx firebase login`.
#
# Çıktı: build/app/outputs/bundle/release/app-release.aab
set -euo pipefail
cd "$(dirname "$0")/../.."

ENV_FILE="${ENV_FILE:-.env}"
fail() { echo "HATA: $*" >&2; exit 1; }

[ -f "$ENV_FILE" ] || fail "$ENV_FILE yok. Gerçek Firebase ayarlarıyla doldur (README §5)."
value() { grep -E "^$1=" "$ENV_FILE" | tail -1 | cut -d= -f2- | tr -d '\r' || true; }
for key in FIREBASE_API_KEY FIREBASE_PROJECT_ID FIREBASE_MESSAGING_SENDER_ID FIREBASE_ANDROID_APP_ID; do
  [ -n "$(value "$key")" ] || fail "$ENV_FILE içinde $key boş. Mağaza derlemesi yalnız gerçek Firebase'le çalışır."
done
[ -n "$(value PRIVACY_CONTACT)" ] || echo "UYARI: PRIVACY_CONTACT boş; gizlilik politikasında iletişim adresi görünmeyecek." >&2
[ "${ARKADA_DEMO_APP:-}" != "true" ] || fail "ARKADA_DEMO_APP=true: bu demo uygulama kimliği. Mağaza derlemesinde kaldır."

if [ -z "${ARKADA_KEYSTORE_PATH:-}" ] || [ ! -f "${ARKADA_KEYSTORE_PATH}" ]; then
  if [ "${ALLOW_DEBUG_SIGNING:-}" = "1" ]; then
    echo "UYARI: yükleme anahtarı yok, hata ayıklama anahtarıyla imzalanıyor. Bu paket Play'e YÜKLENEMEZ." >&2
  else
    fail "Yükleme anahtarı yok (ARKADA_KEYSTORE_PATH). docs/play/README.md §1 adım 3."
  fi
fi

BUILD_NUMBER="${BUILD_NUMBER:-$(git rev-list --count HEAD)}"
BUILD_NAME="${BUILD_NAME:-$(sed -nE 's/^version: *([^+ ]+).*/\1/p' pubspec.yaml)}"
echo "Mağaza derlemesi: $BUILD_NAME ($BUILD_NUMBER)"

flutter build appbundle --release \
  -t lib/main_prod.dart \
  --dart-define-from-file="$ENV_FILE" \
  --build-number="$BUILD_NUMBER" \
  --build-name="$BUILD_NAME" \
  --dart-define=APP_BUILD="$BUILD_NUMBER" \
  --dart-define=APP_VERSION="$BUILD_NAME" \
  --obfuscate \
  --split-debug-info="build/store-symbols/$BUILD_NUMBER"

ls -la build/app/outputs/bundle/release/app-release.aab
SYMBOLS="build/store-symbols/$BUILD_NUMBER"
MAPPING=build/app/outputs/mapping/release/mapping.txt
if [ -f "$MAPPING" ]; then
  cp "$MAPPING" "$SYMBOLS/mapping.txt"
else
  echo "UYARI: $MAPPING yok; Android yığınları çözülemeyecek." >&2
fi
if [ "${UPLOAD_CRASHLYTICS_SYMBOLS:-}" = "1" ]; then
  echo "Dart sembolleri Crashlytics'e yükleniyor..."
  APP_ID="$(value FIREBASE_ANDROID_APP_ID)"
  # Yalnız Dart sembol dosyaları (mapping.txt bunlardan değil).
  (cd firebase && npx --no-install firebase crashlytics:symbols:upload \
    --app="$APP_ID" "../$SYMBOLS"/*.symbols)
fi
echo "Semboller: $SYMBOLS (sakla)."
