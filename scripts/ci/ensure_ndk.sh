#!/usr/bin/env bash
# Flutter'ın kullandığı Android NDK'yı derlemeden önce kurar. GitHub makinesinde
# Gradle'ın indirdiği NDK arşivi bir kez bozuk geldi ("Error on ZipFile unknown
# archive", CI run 22) ve derleme düştü; burada bozuk kurulum silinip yeniden
# denenir. Gradle aynı sürümü kurulu bulunca indirmez. Hiçbir durumda işi
# düşürmez: kuramazsa Gradle eskisi gibi kendisi dener.
set -uo pipefail
EXT="${FLUTTER_ROOT:-}/packages/flutter_tools/gradle/src/main/kotlin/FlutterExtension.kt"
V=$(sed -n 's/.*val ndkVersion: String = "\([0-9.]*\)".*/\1/p' "$EXT" 2>/dev/null | head -1)
if [ -z "$V" ]; then
  echo "NDK sürümü bulunamadı; Gradle kendisi indirecek."
  exit 0
fi
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
SM="$SDK/cmdline-tools/latest/bin/sdkmanager"
LOG="${RUNNER_TEMP:-/tmp}/ndk_install.log"
for i in 1 2 3 4; do
  if [ -f "$SDK/ndk/$V/source.properties" ]; then
    echo "NDK $V hazır."
    exit 0
  fi
  echo "NDK $V kuruluyor ($i. deneme)…"
  yes | "$SM" --install "ndk;$V" > "$LOG" 2>&1 || tail -5 "$LOG"
  if [ -f "$SDK/ndk/$V/source.properties" ]; then
    echo "NDK $V kuruldu."
    exit 0
  fi
  rm -rf "$SDK/ndk/$V"
  sleep $((i * 15))
done
echo "NDK $V kurulamadı; Gradle yeniden deneyecek."
exit 0
