#!/usr/bin/env bash
# choose_signing_key.sh için senaryo testleri: doğru girilmiş kalıcı anahtar ve
# yaygın yapıştırma hataları. Gerçek anahtar kullanılmaz; her şey geçici klasörde.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
fails=0

# Sahte "CI önbelleği" anahtarı.
mkdir -p "$T/ci"
echo cipass123456 > "$T/ci/pass"
keytool -genkeypair -keystore "$T/ci/ci.jks" -storetype PKCS12 -storepass cipass123456 \
  -keypass cipass123456 -alias arkada-ci -keyalg RSA -keysize 2048 -validity 100 \
  -dname "CN=CI" >/dev/null 2>&1
# Kullanıcının kalıcı anahtarı (PKCS12, keytool varsayılanı) ve eski tip JKS.
keytool -genkeypair -keystore "$T/p12.jks" -storetype PKCS12 -storepass storepass1 \
  -keypass storepass1 -alias arkada -keyalg RSA -keysize 2048 -validity 100 \
  -dname "CN=Arkada" >/dev/null 2>&1
keytool -genkeypair -keystore "$T/old.jks" -storetype JKS -storepass storepass1 \
  -keypass keypass22 -alias Arkada -keyalg RSA -keysize 2048 -validity 100 \
  -dname "CN=Arkada" >/dev/null 2>&1
P12_ONE=$(base64 -w0 "$T/p12.jks")
P12_WRAP=$(base64 "$T/p12.jks")                       # 76 karakterde satır sonu
P12_CRLF=$(base64 "$T/p12.jks" | sed 's/$/\r/')        # Windows satır sonu
P12_CERTUTIL=$(printf -- '-----BEGIN CERTIFICATE-----\r\n%s\r\n-----END CERTIFICATE-----\r\n' "$(base64 -w64 "$T/p12.jks" | sed 's/$/\r/')")
P12_NOPAD=$(printf '%s' "$P12_ONE" | tr -d '=')
OLD_ONE=$(base64 -w0 "$T/old.jks")

# case <ad> <beklenen tür> <beklenen takma ad|-> <B64> <PASS> <ALIAS> <KEYPASS>
case_() {
  local name="$1" want="$2" want_alias="$3"; shift 3
  local env="$T/env.$RANDOM" out
  : > "$env"
  out=$(KS_B64="$1" KS_PASS="$2" KS_ALIAS="$3" KS_KEYPASS="$4" CI_KS_DIR="$T/ci" \
        OUT_DIR="$T/out" GITHUB_ENV="$env" bash "$HERE/choose_signing_key.sh" 2>&1)
  local rc=$? kind alias path sp kp
  kind=$(grep '^ARKADA_SIGNING_KIND=' "$env" | cut -d= -f2-)
  alias=$(grep '^ARKADA_KEY_ALIAS=' "$env" | cut -d= -f2-)
  path=$(grep '^ARKADA_KEYSTORE_PATH=' "$env" | cut -d= -f2-)
  sp=$(grep '^ARKADA_KEYSTORE_PASSWORD=' "$env" | cut -d= -f2-)
  kp=$(grep '^ARKADA_KEY_PASSWORD=' "$env" | cut -d= -f2-)
  local ok=1
  [ $rc -eq 0 ] || ok=0
  [ "$kind" = "$want" ] || ok=0
  [ "$want_alias" = "-" ] || [ "$alias" = "$want_alias" ] || ok=0
  # Seçilen bilgilerle gerçekten imza açılabiliyor mu?
  keytool -certreq -alias "$alias" -keystore "$path" -storepass "$sp" -keypass "$kp" \
    -file "$T/probe.csr" </dev/null >/dev/null 2>&1 || ok=0
  # Gizli değer çıktıya sızmamalı.
  if [ -n "$2" ] && grep -qF -- "$2" <<<"$out"; then ok=0; echo "  şifre çıktıda göründü!"; fi
  if [ $ok -eq 1 ]; then
    echo "ok   - $name → $kind${alias:+ ($alias)}"
  else
    echo "FAIL - $name → rc=$rc kind=$kind alias=$alias"; echo "$out" | sed 's/^/    /'
    fails=$((fails + 1))
  fi
}

case_ "gizli değişken yok"                  ci          arkada-ci ""              ""          ""        ""
case_ "doğru, tek satır"                    permanent   arkada    "$P12_ONE"      storepass1  arkada    storepass1
case_ "satırlara bölünmüş"                  permanent   arkada    "$P12_WRAP"     storepass1  arkada    storepass1
case_ "Windows satır sonu (CRLF)"           permanent   arkada    "$P12_CRLF"     storepass1  arkada    storepass1
case_ "certutil -encode çıktısı"            permanent   arkada    "$P12_CERTUTIL" storepass1  arkada    storepass1
case_ "eksik = dolgusu"                     permanent   arkada    "$P12_NOPAD"    storepass1  arkada    storepass1
case_ "baş/son boşluk ve tırnak"            permanent   arkada    "  \"$P12_ONE\" " storepass1 arkada   storepass1
case_ "takma ad boş (tek anahtar)"          permanent   arkada    "$P12_ONE"      storepass1  ""        storepass1
case_ "takma ad yanlış (tek anahtar)"       permanent   arkada    "$P12_ONE"      storepass1  release   storepass1
case_ "PKCS12, anahtar şifresi farklı"      permanent   arkada    "$P12_ONE"      storepass1  arkada    baskabir1
case_ "JKS, ayrı anahtar şifresi"           permanent   arkada    "$OLD_ONE"      storepass1  ARKADA    keypass22
case_ "JKS, anahtar şifresi yanlış"         ci-fallback -         "$OLD_ONE"      storepass1  arkada    yanlis123
case_ "README komutları yapıştırılmış"     ci-fallback -         "$(printf 'keytool -genkeypair -keystore arkada.jks -alias arkada -keyalg RSA -keysize 2048 -validity 10000\nbase64 -w0 arkada.jks        # çıktıyı kopyala (macOS: base64 -i arkada.jks)')" storepass1 arkada storepass1
case_ "base64 değil (dosya yolu)"           ci-fallback -         "/Users/me/arkada.jks" storepass1 arkada storepass1
case_ "eksik kopyalanmış"                   ci-fallback -         "${P12_ONE:0:600}" storepass1 arkada storepass1
case_ "depo şifresi yanlış"                 ci-fallback -         "$P12_ONE"      yanlis123   arkada    storepass1
case_ "depo şifresi boş"                    ci-fallback -         "$P12_ONE"      ""          arkada    storepass1
case_ "anahtar deposu değil"                ci-fallback -         "$(head -c 3000 /dev/urandom | base64 -w0)" storepass1 arkada storepass1

echo
if [ $fails -eq 0 ]; then echo "İmza anahtarı seçimi: bütün senaryolar geçti."; else echo "İmza anahtarı seçimi: $fails senaryo başarısız."; exit 1; fi
