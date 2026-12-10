#!/usr/bin/env bash
# Jalankan SETIAP kali mulai mengerjakan PY-Sys (sesi mana pun):
#   ./mulai.sh
# Mengambil kode terbaru dari GitHub dan menyebutkan nomor versi berikutnya.
set -euo pipefail
cd "$(dirname "$0")"

git remote get-url origin >/dev/null 2>&1 || { echo "✖ Folder ini tidak terhubung ke GitHub. Pakai: gh repo clone periyad1/PY-Sys PY-Sys-git"; exit 1; }
if [[ -n "$(git ls-files -u)" ]]; then
    echo "✖ Ada konflik yang belum selesai. Untuk kembali ke versi GitHub: git reset --hard origin/main"
    exit 1
fi
if [[ -n "$(git status --porcelain --untracked-files=no)" ]]; then
    echo "⚠ Ada perubahan lokal yang belum disimpan:"
    git status --short --untracked-files=no
    echo "  Simpan dulu (./release.sh --simpan \"…\") atau buang (git reset --hard origin/main), lalu ulangi."
    exit 1
fi

git pull -q --ff-only
LOCAL="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Support/Info.plist)"
LATEST="$(gh release view --json tagName -q .tagName 2>/dev/null || echo "?")"
IFS=. read -r A B C <<< "${LATEST#v}"
NEXT="${A:-0}.${B:-0}.$(( ${C:-0} + 1 ))"

echo "✔ Kode sudah sama dengan GitHub: $(git log --oneline -1)"
echo "  Versi di kode     : ${LOCAL}"
echo "  Rilis terbaru     : ${LATEST}"
echo "  Versi berikutnya  : ${NEXT}"
