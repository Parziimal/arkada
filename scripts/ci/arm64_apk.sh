#!/usr/bin/env bash
# Test edilmiş tek (evrensel) APK'dan yalnız arm64 telefonlar için küçük bir APK
# çıkarır (D98). Yeniden derleme yok: aynı dosyadan armeabi-v7a / x86 / x86_64
# kütüphaneleri silinir, 16 KB sayfaya hizalanır ve aynı anahtarla yeniden
# imzalanır. Sürüm kodu, paket adı ve imza sertifikası değişmez; bu yüzden iki
# dosya birbirinin üstüne güncelleme olarak kurulur.
#
# --split-per-abi kullanılmıyor: Flutter o modda sürüm koduna mimari başına
# 1000/2000/4000 ekliyor; arm64 APK'sını kuran biri sonra evrensel APK'yı
# kuramazdı ("Uygulama yüklenmedi", düşük sürüm).
#
# Kullanım: arm64_apk.sh <evrensel.apk> <çıktı.apk>
# Ortam:    ARKADA_KEYSTORE_PATH, ARKADA_KEYSTORE_PASSWORD, ARKADA_KEY_ALIAS,
#           ARKADA_KEY_PASSWORD (choose_signing_key.sh yazar); BT isteğe bağlı
#           (build-tools klasörü, varsayılan en yenisi).
set -euo pipefail

IN="$1"; OUT="$2"
BT="${BT:-$(ls -d "${ANDROID_HOME:-/usr/local/lib/android/sdk}"/build-tools/*/ | sort -V | tail -1)}"
BT="${BT%/}"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

# 1) Kütüphaneleri ayıkla. Girişlerin sıkıştırma biçimi korunur (.so dosyaları
#    sıkıştırılmamış kalmalı); eski hizalama dolguları (extra) atılır, zipalign
#    yeniden koyar.
python3 -I - "$IN" "$tmp/strip.apk" <<'PY'
import sys, zipfile
src, dst = sys.argv[1], sys.argv[2]
drop = ("lib/armeabi-v7a/", "lib/armeabi/", "lib/x86/", "lib/x86_64/")
kept = removed = 0
with zipfile.ZipFile(src) as zin, zipfile.ZipFile(dst, "w") as zout:
    for info in zin.infolist():
        if info.filename.startswith(drop):
            removed += 1
            continue
        data = zin.read(info)
        out = zipfile.ZipInfo(info.filename, date_time=info.date_time)
        out.compress_type = info.compress_type
        out.external_attr = info.external_attr
        out.create_system = info.create_system
        zout.writestr(out, data)
        kept += 1
print(f"arm64 APK: {kept} giriş kaldı, {removed} kütüphane çıkarıldı")
if removed == 0:
    sys.exit("evrensel APK'da başka mimari bulunamadı")
PY

# 2) 16 KB sayfa hizalaması (Android 15+ cihazlar, Play şartı) + 4 bayt.
"$BT/zipalign" -P 16 -f 4 "$tmp/strip.apk" "$tmp/aligned.apk"

# 3) Aynı anahtarla imzala; evrensel APK gibi yalnız v2 şeması (minSdk 24).
"$BT/apksigner" sign \
  --ks "$ARKADA_KEYSTORE_PATH" --ks-pass env:ARKADA_KEYSTORE_PASSWORD \
  --ks-key-alias "$ARKADA_KEY_ALIAS" --key-pass env:ARKADA_KEY_PASSWORD \
  --v1-signing-enabled false --v2-signing-enabled true \
  --v3-signing-enabled false --v4-signing-enabled false \
  --out "$OUT" "$tmp/aligned.apk"

# 4) Denetim: imza geçerli, hizalı, yalnız arm64, kimlik ve içerik aynı.
"$BT/apksigner" verify "$OUT" >/dev/null
"$BT/zipalign" -c -P 16 4 "$OUT" >/dev/null || { echo "arm64 APK hizalı değil" >&2; exit 1; }
cert() { "$BT/apksigner" verify --print-certs "$1" 2>/dev/null | grep -m1 "SHA-256 digest" | awk '{print $NF}'; }
ident() { "$BT/aapt2" dump badging "$1" 2>/dev/null | head -1 | grep -o "name='[^']*' versionCode='[^']*' versionName='[^']*'"; }
[ "$(cert "$IN")" = "$(cert "$OUT")" ] || { echo "arm64 APK sertifikası farklı" >&2; exit 1; }
[ -n "$(ident "$IN")" ] && [ "$(ident "$IN")" = "$(ident "$OUT")" ] \
  || { echo "arm64 APK kimliği farklı: $(ident "$IN") / $(ident "$OUT")" >&2; exit 1; }
python3 -I - "$IN" "$OUT" <<'PY'
import sys, zipfile
a, b = (zipfile.ZipFile(p) for p in sys.argv[1:3])
want = {i.filename: i.CRC for i in a.infolist()
        if not i.filename.startswith("lib/") or i.filename.startswith("lib/arm64-v8a/")}
got = {i.filename: i.CRC for i in b.infolist()}
libs = {n.split("/")[1] for n in got if n.startswith("lib/")}
if libs != {"arm64-v8a"}:
    sys.exit(f"arm64 APK'da beklenmeyen mimari: {sorted(libs)}")
if want != got:
    diff = sorted(set(want.items()) ^ set(got.items()))[:5]
    sys.exit(f"arm64 APK içeriği evrenselden farklı: {diff}")
for n in ("lib/arm64-v8a/libapp.so", "lib/arm64-v8a/libflutter.so"):
    if n not in got:
        sys.exit(f"arm64 APK'da {n} yok")
PY
echo "arm64 APK hazır: $(ident "$OUT"), $(( $(stat -c %s "$OUT") / 1048576 )) MB (evrensel $(( $(stat -c %s "$IN") / 1048576 )) MB)"
