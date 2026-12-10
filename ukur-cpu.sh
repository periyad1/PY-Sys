#!/usr/bin/env bash
# Ukur pemakaian CPU dan RAM PY-Sys di latar belakang.
#   ./ukur-cpu.sh            → 10 menit
#   ./ukur-cpu.sh 5          → 5 menit
# Tutup panel PY-Sys selama pengukuran. Mulai paling cepat 2 menit setelah PY-Sys dibuka,
# karena pemindaian awal saat app baru jalan ikut terhitung.
#
# Rata-rata dihitung dari total waktu CPU yang benar-benar dipakai PY-Sys (ps -o time) dibagi
# lamanya pengukuran: angka yang tepat. Kolom %cpu dari ps hanya rata-rata sesaat yang meluruh,
# sehingga sampel tiap 10 detik bisa terlalu tinggi atau rendah; dipakai hanya untuk "puncak".
set -euo pipefail
MIN="${1:-10}"
PID="$(pgrep -x PYSys || true)"
[[ -n "$PID" ]] || { echo "✖ PY-Sys tidak sedang berjalan."; exit 1; }

# "1-02:03:04.56", "02:03:04.56", "3:04.56" → detik
cputime() {
    ps -o time= -p "$PID" | awk '{
        t=$1; d=0
        if (index(t,"-")) { split(t,a,"-"); d=a[1]; t=a[2] }
        n=split(t,p,":"); s=0
        for (i=1;i<=n;i++) s=s*60+p[i]
        printf "%.2f\n", s+d*86400 }'
}

UP=$(ps -o etime= -p "$PID" | awk '{t=$1; d=0; if (index(t,"-")) { split(t,a,"-"); d=a[1]; t=a[2] }
    n=split(t,p,":"); s=0; for (i=1;i<=n;i++) s=s*60+p[i]; printf "%d\n", s+d*86400 }')
if (( UP < 120 )); then
    echo "PY-Sys baru jalan ${UP} detik; menunggu sampai 2 menit agar pemindaian awal tidak ikut terhitung…"
    sleep $(( 120 - UP ))
fi

N=$(( MIN * 6 ))
echo "Mengukur PY-Sys (PID ${PID}) selama ${MIN} menit… biarkan panel tertutup."
C0=$(cputime); T0=$(date +%s)
PEAK=0; RSS=0
for i in $(seq 1 "$N"); do
    read -r c r < <(ps -o %cpu=,rss= -p "$PID") || { echo "✖ PY-Sys berhenti saat diukur."; exit 1; }
    PEAK=$(awk -v a="$PEAK" -v b="$c" 'BEGIN{print (b>a?b:a)}')
    RSS=$(( RSS + r ))
    printf "\r  %d/%d" "$i" "$N" >&2
    sleep 10
done
C1=$(cputime); T1=$(date +%s)
awk -v c0="$C0" -v c1="$C1" -v t0="$T0" -v t1="$T1" -v pk="$PEAK" -v rss="$RSS" -v n="$N" 'BEGIN {
  avg = (c1-c0) / (t1-t0) * 100
  printf "\n\nPY-Sys selama pengukuran (%d detik, waktu CPU %.1f detik):\n", t1-t0, c1-c0
  printf "  CPU rata-rata : %.2f%%\n", avg
  printf "  CPU puncak    : %.1f%%\n", pk
  printf "  RAM rata-rata : %.0f MB\n", rss/n/1024
  printf "\n%s\n", (avg < 2 ? "✔ Di bawah target 2%." : "⚠ Di atas target 2% — kirim hasil ini untuk dianalisis.")
}'
