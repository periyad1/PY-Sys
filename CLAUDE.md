# Aturan kerja PY-Sys (untuk setiap sesi Claude)

PY-Sys dikerjakan dari beberapa sesi (termasuk sesi PY-Surf). Agar tidak saling menimpa:

1. **Mulai dari GitHub.** Sebelum mengubah apa pun, ambil kode terbaru dari `periyad1/PY-Sys` (branch `main`): minta pengguna menjalankan `./mulai.sh`, atau clone repo publik itu sendiri. Jangan bekerja dari salinan atau zip lama.
2. **Nomor versi diambil dari GitHub.** Versi berikutnya = rilis terbaru di GitHub + 1 (patch). `./mulai.sh` menyebutkannya.
3. **Kirim perubahan sebagai patch git** terhadap commit terbaru (`git diff` → `git apply --3way`), bukan zip seluruh proyek, supaya file yang tidak disentuh tidak tertimpa.
4. **Jangan sentuh CATATAN-RILIS.md lewat patch**; catatan rilis ditulis lewat `./release.sh "catatan"` atau `./release.sh --simpan "catatan"`.
5. **Setiap versi baru** memperbarui: `Support/Info.plist` (CFBundleShortVersionString dan CFBundleVersion + 1), entri `Change(...)` di `Sources/PYSys/Report.swift` (dicek oleh Build check), dan `Support/BACA-DULU.txt`.
6. `release.sh` menolak berjalan bila folder tertinggal dari GitHub, masih ada konflik, atau tidak terhubung ke GitHub.
7. Ukur beban PY-Sys dengan `./ukur-cpu.sh` setelah menambah fitur yang berjalan di latar; target CPU rata-rata < 2% dengan panel tertutup.
