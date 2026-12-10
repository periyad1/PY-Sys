# Catatan rilis PY-Sys

Perbaikan kecil dicatat di **Belum dirilis** dengan `./release.sh --simpan "catatan"`.
Saat `./release.sh` dijalankan, isi bagian itu menjadi catatan rilis versi baru.

## Belum dirilis

- ukur-cpu.sh: rata-rata dari total waktu CPU
## 1.7.11 — 2026-12-10

- CPU latar belakang jauh lebih rendah.
## 1.7.10 — 2026-12-10

- Lebih hemat CPU di latar belakang.
- Alur kerja: pengaman release.sh, mulai.sh, ukur-cpu.sh, CLAUDE.md
## 1.7.9 — 2026-12-10

- Kenapa Mac lambat?: analisis satu klik dengan penjelasan AI di perangkat dan tombol tindakan. Agen AI: deteksi memori bocor dan saran ukuran model lokal.
## 1.7.8 — 2026-12-09

- PY-Surf 1.3: PY-Sys mengirim RAM proses PY-Surf (tab, GPU, jaringan) ke indikator RAM di toolbar PY-Surf, yang tidak bisa mengukurnya sendiri karena sandbox Apple; jumlah tab PY-Surf kini tampil di pemantau Browser

## 1.7.7 — 2026-12-09

- Panel bisa dilepas menjadi jendela yang bisa dipindah (selalu di atas opsional, posisi diingat). Whitelist Cryo-Sleep kini juga bisa diatur di halaman Cryo-Sleep.

## 1.7.6 — 2026-12-08

- Perbaikan: PY-Surf tidak lagi terasa "hang" setelah ditinggal. Cryo-Sleep tidak membekukan PY-Surf; setelah idle, PY-Surf diminta menidurkan tab latarnya (RAM halaman benar-benar dilepas, tab yang tampil tetap hidup)
- Browser (PY-Surf, Safari, Chrome, Firefox, Edge, Arc, Brave) masuk whitelist Cryo-Sleep bawaan; pengguna lama mendapatkannya otomatis sekali
- README: QRIS dukungan pengembangan

## 1.7.5 — 2026-11-30

- Perbaikan: YouTube/video di browser bisa macet setelah Mac bangun dari tidur. Cryo-Sleep kini berhenti selama Mac tidur dan 3 menit setelah bangun, tidak menghitung waktu tidur sebagai idle, dan tidak pernah membekukan app yang sedang memutar video/audio.

## 1.7.4 — 2026-11-30

- PY-Surf dikenali di pemantau Browser; tombol Bebaskan RAM juga meminta PY-Surf menidurkan tab latarnya.

## 1.7.3 — 2026-11-21

- QRIS "Dukung pengembangan PY-Sys" di Pengaturan diganti dengan kode baru (PY-Sys, Service).

## 1.7.2 — 2026-11-20

- Empat pilihan baru di menu bar: titik warna tekanan memori, jumlah app beku ❄︎, baterai (% dan sisa waktu), dan ruang disk tersisa.
- Nama kontributor (Devie Ryana Suchendra) tampil di Pengaturan, jendela Tentang, dan README.
- README: bagian English lengkap dan lencana jumlah unduhan.

## 1.7.1 — 2026-11-19

- Ekspor/impor pengaturan (Pengaturan → Cadangan pengaturan) untuk pindah Mac atau cadangan. Sumber pembaruan tidak ikut diimpor.
- Laporan masalah sederhana (Pengaturan → Laporan masalah): pemberitahuan setelah crash, lalu salin, simpan ke Desktop, atau laporkan di GitHub.
- Riwayat perubahan 1.6.7 kini menulis waktu yang benar: kotak hasil Bebaskan RAM hilang setelah 20 detik (sebelumnya tertulis 5 menit).

## 1.7

- Panduan awal 4 langkah untuk pengguna baru (bahasa, izin dengan status ✓/✗, tampilan, tips). Bisa dibuka lagi di Pengaturan. Setiap perubahan kode kini dicek build otomatis di GitHub.

## 1.6.8

- Ikon palet dan tombol daya tidak lagi tampil berbingkai saat panel dibuka ulang.

## 1.6.7

- Kotak hasil Bebaskan RAM di Beranda bisa ditutup (×) dan hilang sendiri setelah 20 detik (berhenti saat kursor di atasnya).

## 1.6.7

- Kotak hasil Bebaskan RAM bisa ditutup dengan × dan hilang sendiri 20 detik setelah hasilnya keluar.

## 1.6.6

- Bebaskan RAM baru: hasil langsung terlihat, RAM sebelum → sesudah, alasan app yang dilewati, Bekukan lebih banyak, dan tombol Tutup untuk pemakai RAM terbesar.

## 1.6.5

- Tombol daya di samping Keluar: kunci layar, tidur, keluar akun, restart, dan matikan, dengan konfirmasi.

## 1.6.4

- Pilihan warna Kustom di menu tema cepat kini membuka panel slider warna.

## 1.6.3

- Ikon fitur berwarna per kategori (bisa diganti 4 gaya), warna aksen pilihan (oranye, grafit, aksen macOS, biru, hijau, ungu, merah muda, teal, kustom), mode Gelap pekat, menu tema cepat, tombol Bebaskan RAM di Beranda, repo pembaruan bawaan.

## 1.6.2

- Keamanan: shortcut Desktop tanpa AppleScript, nama file aneh tidak bisa menyisipkan perintah, pembaruan lebih kebal, agen AI yang dijeda pulih setelah crash, SHA-256 di catatan rilis.

## 1.6.1

- Keamanan: pembaruan otomatis hanya menerima rilis bertanda tangan pembuat yang sama; skrip pengaman GitHub dan cadangan sertifikat.

## 1.6

- Logo oranye baru dan tema PY-Sys; tampilan Beranda dengan ringkasan, pencarian fitur, favorit, dan semua fitur berlabel.

## 1.5.3

- Deskripsi berlaku untuk semua ukuran RAM; uji pertama pembaruan otomatis.

## 1.5.2

- Pembaruan otomatis: tanda di menu bar, banner di panel, dan pasang versi baru dengan satu klik.

## 1.5.1

- Mode hemat: pembaruan data lebih jarang saat panel tertutup, sensor suhu dan GPU dibaca seperlunya.

## 1.5

- Uninstaller, file besar & duplikat, laporan PDF, cek pembaruan, jendela Tentang & fitur.

## 1.4

- Pengatur jendela, riwayat clipboard, kecerahan monitor, penjadwal tugas.

## 1.3

- Riwayat 24 jam/7 hari, tulis SSD harian, saran restart, mode fokus, tab browser.

## 1.2

- Agen AI, browser, widget menu bar, sertifikat lokal.

## 1.1

- Klik Kanan+ untuk Finder.

## 1.0

- Rilis pertama: monitoring, Cryo-Sleep, pembersih, toggle, Scroll Reverser, tema, Intel + Apple Silicon.
