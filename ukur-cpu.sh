#!/usr/bin/env bash
# Ukur pemakaian CPU dan RAM PY-Sys di latar belakang.
#   ./ukur-cpu.sh            → 10 menit (sampel tiap 10 detik)
#   ./ukur-cpu.sh 5          → 5 menit
# Tutup panel PY-Sys selama pengukuran dan pakai Mac seperti biasa.
set -euo pipefail
MIN="${1:-10}"
PID="$(pgrep -x PYSys || true)"
[[ -n "$PID" ]] || { echo "✖ PY-Sys tidak sedang berjalan."; exit 1; }
N=$(( MIN * 6 ))
echo "Mengukur PY-Sys (PID ${PID}) selama ${MIN} menit… biarkan panel tertutup."
for i in $(seq 1 "$N"); do
    ps -o %cpu=,rss= -p "$PID" || { echo "✖ PY-Sys berhenti saat diukur."; exit 1; }
    printf "\r  %d/%d" "$i" "$N" >&2
    sleep 10
done | awk '{c+=$1; if ($1>mx) mx=$1; r+=$2; n++}
END {
  printf "\n\nPY-Sys selama pengukuran:\n"
  printf "  CPU rata-rata : %.2f%%\n", c/n
  printf "  CPU puncak    : %.1f%%\n", mx
  printf "  RAM rata-rata : %.0f MB\n", r/n/1024
  printf "\n%s\n", (c/n < 2 ? "✔ Di bawah target 2%." : "⚠ Di atas target 2% — kirim hasil ini untuk dianalisis.")
}'
