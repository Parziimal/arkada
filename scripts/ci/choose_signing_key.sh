#!/usr/bin/env bash
# APK imza anahtarını seçer (DECISIONS D46, D48).
#
# Girdi (ortam değişkenleri; GitHub gizli değişkenlerinden gelir, boş olabilir):
#   KS_B64      arkada.jks dosyasının base64 hâli   (ARKADA_KEYSTORE_BASE64)
#   KS_PASS     anahtar deposu şifresi              (ARKADA_KEYSTORE_PASSWORD)
#   KS_ALIAS    anahtarın takma adı                 (ARKADA_KEY_ALIAS)
#   KS_KEYPASS  anahtar şifresi                     (ARKADA_KEY_PASSWORD)
#   CI_KS_DIR   bu çalıştırmaya özel geçici anahtarın klasörü (ci.jks + pass;
#               varsayılan ~/arkada-ci-keystore). Önbelleğe alınmaz (D78).
#   OUT_DIR     çözülen dosyanın yazılacağı yer (varsayılan $RUNNER_TEMP)
#
# Çıktı: $GITHUB_ENV'e ARKADA_KEYSTORE_PATH / _PASSWORD / ARKADA_KEY_ALIAS /
# ARKADA_KEY_PASSWORD / ARKADA_SIGNING_KIND (permanent | ci | ci-fallback) /
# ARKADA_SIGNING_PROBLEM.
#
# Kalıcı anahtar kullanılamıyorsa derleme ve testler DURMAZ: APK geçici anahtarla
# imzalanır, sorun uyarı olarak yazılır. Yayın işi ise yalnız kalıcı anahtarla
# imzalanmış APK'yı yayımlar (D78); geçici anahtarlı APK telefondakinin üstüne
# kurulamazdı.
# Gizli değerlerin kendisi asla yazdırılmaz; yalnızca uzunluk / karakter sayısı.
set -uo pipefail

OUT_DIR="${OUT_DIR:-${RUNNER_TEMP:-/tmp}}"
CI_KS_DIR="${CI_KS_DIR:-$HOME/arkada-ci-keystore}"
ENV_FILE="${GITHUB_ENV:-/dev/stdout}"
KS="$OUT_DIR/release.jks"

emit() { # anahtar yolu, depo şifresi, takma ad, anahtar şifresi, tür, sorun
  {
    echo "ARKADA_KEYSTORE_PATH=$1"
    echo "ARKADA_KEYSTORE_PASSWORD=$2"
    echo "ARKADA_KEY_ALIAS=$3"
    echo "ARKADA_KEY_PASSWORD=$4"
    echo "ARKADA_SIGNING_KIND=$5"
    echo "ARKADA_SIGNING_PROBLEM=$6"
  } >> "$ENV_FILE"
}

use_ci() { # tür, sorun
  local p
  p="$(cat "$CI_KS_DIR/pass")"
  [ -n "${GITHUB_ACTIONS:-}" ] && echo "::add-mask::$p"
  emit "$CI_KS_DIR/ci.jks" "$p" arkada-ci "$p" "$1" "${2:-}"
}

problem() {
  echo "::warning title=Kalıcı imza anahtarı kullanılamadı::$1 Bu derleme geçici anahtarla imzalanıyor ve YAYINLANMAZ (README > Kalıcı imza anahtarı)."
  rm -f "$KS"
  use_ci ci-fallback "$1"
  exit 0
}

if [ -z "${KS_B64:-}" ]; then
  echo "Kalıcı anahtar tanımlı değil (ör. dışarıdan gelen PR): geçici anahtar kullanılacak, APK yayınlanmaz."
  use_ci ci
  exit 0
fi

# README'deki komutların kendisi yapıştırılmışsa (çıktısı yerine) bunu açıkça söyle.
if printf '%s' "$KS_B64" | grep -qiE 'keytool|base64 -|\.jks|\.p12'; then
  problem "ARKADA_KEYSTORE_BASE64'e komut ya da dosya adı yapıştırılmış, anahtar dosyasının içeriği değil. Komutu çalıştır, ÇIKTISINI yapıştır (README > Kalıcı imza anahtarı)."
fi

# Yaygın yapıştırma hataları: satır sonları, boşluk, Windows CR, tırnak,
# Windows `certutil -encode` çıktısındaki -----BEGIN/END----- satırları,
# URL-güvenli base64 (- _) ve eksik '=' dolgusu.
clean=$(printf '%s\n' "$KS_B64" | grep -v -e '-----' | tr -d " \t\r\n\"'" | tr -- '-_' '+/')
other=$(printf '%s' "$clean" | tr -d 'A-Za-z0-9+/=' | wc -c | tr -d ' ')
echo "ARKADA_KEYSTORE_BASE64: ${#KS_B64} karakter girilmiş; temizlenince ${#clean}, base64 dışı karakter: $other"
if [ "$other" -gt 0 ]; then
  problem "ARKADA_KEYSTORE_BASE64 base64 metni değil ($other geçersiz karakter). 'base64 -w0 arkada.jks' komutunun çıktısının tamamını yapıştır (README > Kalıcı imza anahtarı)."
fi
if [ "${#clean}" -lt 1000 ]; then
  problem "ARKADA_KEYSTORE_BASE64 çok kısa (${#clean} karakter; bir anahtar dosyası ~3.000-4.000 karakter olur). Dosyanın base64 çıktısının tamamı yapıştırılmamış olabilir."
fi
while [ $(( ${#clean} % 4 )) -ne 0 ]; do clean="$clean="; done
mkdir -p "$OUT_DIR"
if ! printf '%s' "$clean" | base64 -d > "$KS" 2>/dev/null; then
  problem "ARKADA_KEYSTORE_BASE64 çözülemedi (bozuk base64). Çıktıyı yeniden, eksiksiz kopyala."
fi

[ -n "${KS_PASS:-}" ] || problem "ARKADA_KEYSTORE_PASSWORD boş."
list=$(keytool -list -keystore "$KS" -storepass "$KS_PASS" </dev/null 2>&1)
if [ $? -ne 0 ]; then
  if echo "$list" | grep -qi "password\|tampered\|integrity\|padded"; then
    problem "ARKADA_KEYSTORE_PASSWORD yanlış: anahtar dosyası bu şifreyle açılmıyor."
  fi
  problem "ARKADA_KEYSTORE_BASE64 çözüldü ama bir anahtar deposu (.jks / .p12) değil."
fi
type=$(echo "$list" | grep -i "keystore type" | head -1 | awk -F': *' '{print toupper($2)}')
aliases=$(echo "$list" | grep -i "PrivateKeyEntry" | cut -d, -f1)
count=$(printf '%s\n' "$aliases" | grep -c . || true)
echo "Anahtar deposu: ${type:-?}, özel anahtar sayısı: $count"
[ "$count" -ge 1 ] || problem "Anahtar dosyasında özel anahtar yok."

alias="${KS_ALIAS:-}"
if [ -z "$alias" ] || ! printf '%s\n' "$aliases" | grep -qixF -- "$alias"; then
  if [ "$count" -eq 1 ]; then
    echo "::warning::ARKADA_KEY_ALIAS boş ya da dosyada yok; dosyadaki tek anahtar ($aliases) kullanılıyor."
    alias="$aliases"
  else
    problem "ARKADA_KEY_ALIAS dosyada yok. Dosyadaki takma adlar: $(printf '%s' "$aliases" | paste -sd' ' -)."
  fi
else
  alias=$(printf '%s\n' "$aliases" | grep -ixF -- "$alias" | head -1)
fi

# Anahtar şifresi: PKCS12'de depo şifresiyle aynıdır (keytool başkasına izin
# vermez). JKS'de önce verilen anahtar şifresi, olmazsa depo şifresi denenir.
keypass="${KS_KEYPASS:-}"
can_sign() {
  keytool -certreq -alias "$alias" -keystore "$KS" -storepass "${KS_PASS:-}" \
    -keypass "$1" -file "$OUT_DIR/probe.csr" </dev/null >/dev/null 2>&1
  local r=$?
  rm -f "$OUT_DIR/probe.csr"
  return $r
}
if [ "$type" = "PKCS12" ]; then
  if [ -n "$keypass" ] && [ "$keypass" != "${KS_PASS:-}" ]; then
    echo "::warning::PKCS12 dosyasında anahtar şifresi depo şifresiyle aynıdır; ARKADA_KEY_PASSWORD yerine depo şifresi kullanılıyor."
  fi
  keypass="${KS_PASS:-}"
elif [ -z "$keypass" ] || ! can_sign "$keypass"; then
  if can_sign "${KS_PASS:-}"; then
    [ -n "$keypass" ] && echo "::warning::ARKADA_KEY_PASSWORD yanlış; depo şifresi anahtarı açıyor, o kullanılıyor."
    keypass="${KS_PASS:-}"
  else
    problem "ARKADA_KEY_PASSWORD yanlış: anahtar bu şifreyle açılmıyor."
  fi
fi
can_sign "$keypass" || problem "Anahtar imzalamak için açılamadı (takma ad: $alias)."

emit "$KS" "${KS_PASS:-}" "$alias" "$keypass" permanent ""
echo "Kalıcı release anahtarı (gizli değişkenler) kullanılacak (takma ad: $alias)."
