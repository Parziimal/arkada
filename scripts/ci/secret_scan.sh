#!/usr/bin/env bash
# Repoya gizli bilgi (anahtar, şifre, imza dosyası) girmesin diye basit tarama.
# Dış araç gerektirmez: yalnız git + grep. CI'da her push'ta, istenirse
# commit öncesinde de çalışır (scripts/hooks/pre-commit).
#
#   scripts/ci/secret_scan.sh            # izlenen bütün dosyalar
#   scripts/ci/secret_scan.sh --staged   # yalnız commit'e eklenenler
#   scripts/ci/secret_scan.sh --history  # bütün git geçmişi (eklenen satırlar ve dosya adları)
#
# Yanlış alarm olursa satırın sonuna "secret-scan: ignore" yaz.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

# 1) Hiç commit edilmemesi gereken dosyalar.
bad_names='(^|/)(\.env(\.[a-z]+)?|key\.properties|google-services\.json|GoogleService-Info\.plist|service-account[^/]*\.json|[^/]*adminsdk[^/]*\.json|[^/]*\.(jks|keystore|p12|pem|p8|mobileprovision))$'

# 2) Dosya içinde anahtar biçimleri.
patterns=(
  '-----BEGIN ([A-Z]+ )?PRIVATE KEY-----'
  'AIza[0-9A-Za-z_-]{35}'                        # Google / Firebase API anahtarı
  '5b3ce3597851110001cf6248[0-9a-f]{32}'         # OpenRouteService anahtarı
  'gh[pousr]_[A-Za-z0-9]{36}'                    # GitHub jetonu
  'xox[baprs]-[0-9A-Za-z-]{10,}'                 # Slack jetonu
  'sk-[A-Za-z0-9_-]{32,}'                        # API gizli anahtarları (çeşitli)
  '"private_key_id": *"[0-9a-f]{20,}"'           # Google hizmet hesabı
  '(storePassword|keyPassword)=[^$[:space:]]+'   # Android imza şifresi
)

history_scan() {
  local fail=0
  local names
  names=$(git log --all --pretty=format: --name-only --diff-filter=A | sort -u | grep -v '^$' || true)
  if printf '%s\n' "$names" | grep -Ev '^\.env\.example$' | grep -Eq "$bad_names"; then
    echo "GEÇMİŞTE GİZLİ DOSYA:"
    printf '%s\n' "$names" | grep -Ev '^\.env\.example$' | grep -E "$bad_names" | sed 's/^/  /'
    fail=1
  fi
  for p in "${patterns[@]}"; do
    if git log --all -p --no-color --no-ext-diff -- . ':!scripts/ci/secret_scan.sh' \
        | grep -E '^\+' | grep -v 'secret-scan: ignore' | grep -Eq -e "$p"; then
      echo "GEÇMİŞTE OLASI GİZLİ BİLGİ: $p (bul: git log -p -S ... )"
      fail=1
    fi
  done
  [ "$fail" -eq 0 ] && echo "Geçmiş taraması temiz ($(git rev-list --all --count) commit)."
  return "$fail"
}

if [ "${1:-}" = "--history" ]; then
  history_scan
  exit $?
elif [ "${1:-}" = "--staged" ]; then
  files=$(git diff --cached --name-only --diff-filter=ACM)
else
  files=$(git ls-files)
fi
[ -z "$files" ] && exit 0

fail=0

# 1) Dosya adları
while IFS= read -r f; do
  case "$f" in
    .env.example) continue ;;
  esac
  if printf '%s\n' "$f" | grep -Eq "$bad_names"; then
    echo "GİZLİ DOSYA: $f (repoya girmemeli; .gitignore'a ekle)"
    fail=1
  fi
done <<< "$files"

# 2) Dosya içerikleri
existing=()
while IFS= read -r f; do
  [ -f "$f" ] && existing+=("$f")
done <<< "$files"
for p in "${patterns[@]}"; do
  hits=$(printf '%s\0' "${existing[@]}" \
    | xargs -0 grep -I -n -E -e "$p" -- 2>/dev/null \
    | grep -v 'secret-scan: ignore' \
    | grep -v '^scripts/ci/secret_scan.sh:' || true)
  if [ -n "$hits" ]; then
    echo "OLASI GİZLİ BİLGİ ($p):"
    # Değerin kendisini yazdırma: yalnız dosya ve satır.
    printf '%s\n' "$hits" | cut -d: -f1,2 | sed 's/^/  /'
    fail=1
  fi
done

if [ "$fail" -ne 0 ]; then
  echo
  echo "Gizli bilgi bulundu. .env kullan (README), dosyayı commit'ten çıkar."
  echo "Bir anahtar daha önce push'landıysa onu iptal edip yenisini oluştur."
  exit 1
fi
echo "Gizli bilgi taraması temiz (${#existing[@]} dosya)."
