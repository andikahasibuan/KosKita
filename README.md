# KostKita — Kos Alin Biru

Aplikasi Flutter untuk pemilik kos dan penghuni Kos Alin Biru. Versi ini
menggunakan Firebase Emulator Suite di komputer lokal (`demo-koskita`). Gunakan
data fiktif dan kata sandi uji.

## Menjalankan di Windows

Siapkan Flutter dengan Dart 3.13.2 atau versi 3.x yang lebih baru, Node.js 22/24,
Java 21+ dan Chrome. Jalankan dari direktori proyek. Instalasi awal dan pemuatan
Firebase JS SDK di browser memerlukan internet.

**Cara cepat:** klik dua kali `buka-koskita.cmd` jika Python 3 tersedia.
Peluncur membuka emulator dan server web, memeriksa akun uji, lalu membuka
browser. Biarkan dua jendela layanan tetap terbuka selama pengujian. Peluncur
memakai hasil build yang sudah tersedia; setelah mengubah kode, bangun ulang
sesuai langkah 3. Untuk menjalankan secara manual, ikuti langkah di bawah.

1. Di PowerShell pertama:

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File tool/emulators.ps1
   ```

   Skrip memakai Firebase CLI 15.40.0 melalui `npx`, Auth pada port 9099 dan
   Firestore pada port 8080. Tunggu hingga kedua emulator siap. Skrip juga
   mengenali JRE sementara di `%TEMP%\opencode\koskita-jre`. Bila folder
   sementara dihapus, siapkan Java 21+ di PATH.

2. Di PowerShell kedua:

   ```powershell
   dart pub get
   node tool/seed.mjs
   flutter run -d chrome --no-pub
   ```

   Gunakan `node tool/seed.mjs --examples` untuk menambahkan empat penghuni
   fiktif dengan contoh pembayaran di emulator baru. Login dengan
   `pemilik@example.test` / `KosKita123!`. Tautan reset kata sandi tampil di
   terminal emulator. Skrip tidak mengganti kata sandi yang sudah diubah.
   Untuk mencoba akun penghuni, pemilik membuatkan sandi awal saat menambahkan
   penghuni baru, lalu penghuni masuk memakai email dan sandi awal tersebut.
   Penghuni contoh dari seed yang belum punya akun dapat diberi sandi awal
   melalui **Edit** di menu **Data Penghuni**.

3. Alternatif pratinjau statis dengan Python 3:

   ```powershell
   flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run
   python -m http.server 5190 --bind 127.0.0.1 --directory build/web
   ```

   Buka <http://127.0.0.1:5190>. Setelah membangun ulang web, muat ulang paksa
   (**Ctrl+Shift+R**) agar browser tidak memakai `main.dart.js` lama. Pada
   alamat loopback, halaman web menyiapkan alamat Auth emulator sebelum
   Flutter memulihkan sesi browser. Untuk Android, siapkan
   Android SDK dan emulator Android Studio. Build dan pengujian Android belum
   dilakukan pada lingkungan pengembangan ini. Kode saat ini mengarah ke
   emulator Firebase di `127.0.0.1`; sebelum menguji di emulator Android, host
   perlu disesuaikan ke `10.0.2.2`.

4. Hentikan emulator Firebase dengan **Ctrl+C** agar data diekspor ke
   `.emulator-data/`. Skrip memuat ulang ekspor saat dijalankan kembali.
   Bila proses dihentikan paksa, perubahan setelah ekspor terakhir bisa hilang.
   Jangan unggah folder ekspor ke Git.

## Perilaku aplikasi

- `users/{uid}` menyimpan profil dan peran `pemilik` atau `penghuni`. Hanya
  akun `pemilik` yang dapat mengelola data. Klien tidak dapat mengubah
  perannya sendiri. Penghuni hanya dapat mengubah preferensi notifikasi pada
  dokumen akunnya sendiri serta membaca data kamar, pembayaran, dan pesannya
  sendiri.
- `residents` menyimpan penghuni dengan pilihan 14 nomor kamar. Saat
  menambahkan penghuni baru, pemilik juga membuatkan **Kata Sandi Awal**
  (minimal 6 karakter) dan mengulanginya. Penyimpanan langsung membuat akun
  login Firebase Auth (email dan sandi awal), dokumen `users/{uid}` berperan
  `penghuni`, serta mengisi `userId` pada dokumen penghuni. Email disimpan
  dalam huruf kecil. Pemilik dapat mengubah email login penghuni melalui
  **Edit Penghuni** dengan memasukkan kata sandi penghuni saat ini. Perubahan
  mempertahankan akun, kamar, serta riwayat penghuni yang sama.
  Kata sandi awal tidak disimpan di Firestore dan dapat diganti penghuni lewat
  **Ubah Kata Sandi** di Profil. Penghuni lama yang belum memiliki `userId`
  dapat diberi sandi awal melalui **Edit Penghuni**. Tidak ada lagi fitur
  aktivasi akun di layar login; akun Auth tanpa dokumen `users` hanya melihat
  layar **Akun belum terhubung** dan dapat keluar. Menghapus mengubah `active`
  menjadi `false`; penghuni yang diarsipkan tetap dapat membaca datanya sendiri
  untuk layar **Akun tidak aktif**, tetapi tidak dapat membaca pembayaran atau
  pesan. Gunakan ikon arsip di kolom pencarian untuk melihat pembayaran
  penghuni yang keluar.
- Setelah login, akun `penghuni` masuk ke shell dengan lima menu: **Beranda**,
  **Jadwal**, **Riwayat**, **Pengumuman**, dan **Profil**, mengikuti desain
  "Penghuni Kos". Beranda menampilkan sapaan, nama, kamar,
  pengingat pembayaran (hanya saat ada tagihan belum dibayar), kartu jatuh
  tempo berikutnya, dua pembayaran lunas terbaru, dua pesan terbaru dalam card
  selebar area konten, dan tombol lonceng ke layar **Notifikasi**.
  **Jadwal** merangkum pembayaran berikutnya (tanggal jatuh tempo, periode
  sewa, sisa waktu), informasi pengingat, dan riwayat pembayaran lunas.
  **Riwayat** menghitung periode lunas dan belum dibayar, menyediakan filter
  **Semua**, **Lunas**, dan **Belum Bayar**, lalu menampilkan seluruh periode.
  **Pengumuman** menampilkan pesan untuk penghuni dari yang terbaru dengan
  penanda **Baru** pada pesan teratas; kartu dapat dibuka ke layar **Detail
  Pengumuman** atau **Detail Pengingat**. Semua data ini read-only, dibaca
  real-time dari `payments` dan `messages` milik penghuni sendiri, dan hanya
  selama tab yang membutuhkannya terbuka. Sebelum pembayaran pertama dicatat,
  jadwal bulanan belum dimulai. Pembayaran di muka tetap tampil di riwayat dan
  tidak dianggap tunggakan. **Notifikasi** menggabungkan pengingat, pengumuman,
  dan catatan pembayaran lunas dari data yang sama; aplikasi belum menyimpan
  status sudah dibaca sehingga titik biru ditampilkan untuk setiap pesan.
  **Profil** menampilkan data penghuni secara read-only, form ubah kata sandi,
  preferensi notifikasi, dialog **Tentang KostKita**, dan tombol keluar. Jika
  pemilik mengarsipkan penghuni, layar **Akun tidak aktif** menggantikan shell
  dan menghentikan pembacaan pembayaran atau pesan. Akun tanpa dokumen peran
  atau dengan peran tidak dikenal ditolak sebelum membaca data pemilik.
- Melalui **Edit Profil**, pemilik dapat mengubah email loginnya dengan kata
  sandi saat ini. Setelah email pemilik atau penghuni berubah, masuk memakai
  email baru dan kata sandi yang sama. Alur perubahan email memakai Auth
  emulator lokal; `tool/seed.mjs` dan `tool/check-emulators.mjs` tetap memakai
  akun uji bawaan `pemilik@example.test`.
- **Ubah Kata Sandi** di Profil pemilik dan penghuni membuka form berisi kata
  sandi saat ini, kata sandi baru, dan ulangi kata sandi baru. Aplikasi
  memverifikasi kata sandi lama ke Firebase Auth lalu menggantinya, sehingga
  kata sandi lama langsung tidak berlaku dan sesi tetap masuk. Tautan reset
  hanya tersedia lewat **Lupa kata sandi?** di layar login dan, di emulator,
  tampil di terminal emulator.
- `payments` menggunakan satu dokumen per penghuni dan urutan periode,
  dimulai dari 0. Tanggal pembayaran pertama menjadi acuan. Jika tanggal
  acuan tidak tersedia, jatuh tempo mengikuti akhir bulan. Bulan berikutnya
  kembali ke acuan semula. Formulir mengunci tanggal acuan setelah ada
  pembayaran periode lain. Penghuni yang belum pernah membayar ditampilkan
  sebagai belum bayar. Dashboard menampilkan bulan berjalan; tab Pembayaran
  juga dapat membuka periode terdahulu dan bulan berikutnya.
- `messages` berisi pengingat pribadi (maksimal satu per periode per hari)
  dan pengumuman untuk daftar ID penghuni aktif saat formulir dibuka.
  Sebelum mengirim, pemilik melihat pratinjau nama, kamar, periode, jatuh
  tempo, dan isi pesan. Setelah tersimpan, layar Pengingat Terkirim
  menampilkan pesan dan waktu. Pengingat pada hari yang sama diblokir dan
  dapat dikirim ulang melalui konfirmasi.
- Pengumuman memakai konfirmasi **Terbitkan Pengumuman?** berisi judul, isi,
  dan jumlah penerima. Setelah tersimpan, layar Pengumuman Terkirim
  menampilkan waktu dan jumlah penerima, dengan pilihan melihat daftar atau
  membuat pengumuman baru. Pengumuman bersifat permanen: tidak dapat diubah
  atau dihapus dari aplikasi.
- Pengiriman push melalui Firebase Cloud Messaging belum diaktifkan; pengingat
  dan pengumuman hanya tersimpan di aplikasi tanpa keterangan tambahan di
  layar sukses.
- Alur pemilik sudah lengkap. Peran penghuni saat ini mencakup Beranda,
  Jadwal, Riwayat, Pengumuman beserta detail, Notifikasi, Profil read-only,
  ubah kata sandi, preferensi notifikasi, serta layar akun tidak aktif. Aplikasi
  tidak menyediakan balasan, penghapusan, atau status sudah dibaca untuk pesan;
  pembayaran tetap dicatat oleh pemilik. Akun Auth tanpa dokumen pengguna
  menampilkan layar **Akun belum terhubung**. APK Android belum dibuat dan diuji
  karena Android SDK tidak tersedia di lingkungan pengembangan ini.

## Alur demo dua peran

Jalankan `buka-koskita.cmd` dan buka <http://127.0.0.1:5190/>. Gunakan profil
browser terpisah untuk pemilik dan penghuni agar keduanya bisa tetap login.
Gunakan hanya data fiktif; perubahan demo tersimpan di emulator lokal.

1. **Pemilik:** masuk dengan akun uji dari panduan di atas. Buka **Data
   Penghuni**, lalu daftarkan dua penghuni fiktif dengan email berbeda yang
   belum pernah dipakai dan kata sandi awal masing-masing (misalnya
   `Rahasia123!`). Sampaikan email dan kata sandi awal kepada penghuni.
2. **Penghuni:** masuk di layar login memakai email dan kata sandi awal dari
   pemilik. Tunjukkan **Beranda** dan kondisi pembayaran pertama di
   **Jadwal** serta **Riwayat**.
3. **Pemilik:** catat pembayaran pertama untuk salah satu penghuni. Jika ingin
   memperagakan tunggakan, gunakan acuan pembayaran beberapa bulan yang lalu,
   lalu catat periode berjalan dan sisakan satu periode lama belum dibayar.
   Buka **Jadwal** dan **Riwayat** di akun tersebut dan periksa pembaruan tanpa
   muat ulang.
4. **Pemilik:** kirim pengingat untuk tagihan yang belum dibayar dan
   terbitkan pengumuman. Pada **Pengumuman** dan lonceng **Notifikasi**,
   bandingkan akun tujuan pengingat dengan akun penghuni lain yang hanya
   menerima pengumuman.
5. **Penghuni:** peragakan preferensi notifikasi dan ubah kata sandi di
   **Profil**. Lalu, dari akun pemilik, arsipkan penghuni saat tab
   **Pengumuman** terbuka untuk memperagakan layar **Akun tidak aktif**.

Untuk mengulang demo, gunakan email fiktif baru; pengarsipan tidak
menghapus akun Auth atau riwayat. Versi ini dijalankan dengan Firebase Emulator
lokal di web. Push FCM, deployment cloud, dan APK Android belum tersedia.

## Pengujian

```powershell
dart analyze
flutter test --no-pub
node tool/check-emulators.mjs
flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run
```

Perintah `check-emulators.mjs` memerlukan kedua emulator dan kata sandi uji
awal. Skrip menguji autentikasi, pembatasan akses, pencatatan pembayaran,
pengingat, pengumuman, serta pengarsipan. Data sementara pengujian dibersihkan
sesudahnya. Pengujian Tahap 5 mencakup analisis, 38 pengujian Flutter, dan
pemeriksaan aturan Firestore. Pengujian widget kotak masuk mencakup pemuatan,
kondisi kosong dan gagal, tampilan dua jenis pesan, pembaruan real-time,
serta pelepasan langganan saat pindah tab atau diarsipkan. Build web dan uji
browser dengan dua akun penghuni juga lulus: pengumuman terlihat oleh kedua
penerima, pengingat hanya terlihat oleh akun tujuan, pengiriman ulang
memperbarui pesan yang sama, dan pengarsipan menutup kotak masuk.

Verifikasi perubahan ubah kata sandi mencakup 41 pengujian Flutter: validasi
kata sandi kosong, kurang dari 6 karakter, harus berbeda, ulangi tidak sama,
kata sandi lama salah, sukses untuk penghuni dan pemilik, serta uji browser
bahwa kata sandi lama ditolak setelah diganti.

Verifikasi tampilan penghuni yang disesuaikan dengan desain "Penghuni Kos"
mencakup 43 pengujian Flutter: lima menu bawah, Beranda dengan pengingat dan
jatuh tempo, Jadwal, filter dan hitungan Riwayat, Pengumuman beserta detail,
Notifikasi gabungan, Profil beserta dialog Tentang KostKita, kondisi kosong,
error, dan akun diarsipkan. Pemeriksaan browser dengan akun penghuni sementara
juga lulus untuk Beranda, Jadwal, Riwayat, Pengumuman, Detail, Notifikasi, dan
Profil; data sementara dihapus setelah verifikasi dan alur pemilik tetap sama.

Verifikasi penghapusan aktivasi akun penghuni mencakup 42 pengujian Flutter:
layar login tanpa tautan aktivasi dan reset tetap berfungsi, validasi kata
sandi awal saat menambah atau melengkapi penghuni, pesan email yang sudah
terpakai serta akun Auth tanpa
dokumen pengguna menampilkan layar **Akun belum terhubung**. Pengujian widget
memakai repositori tiruan; pengujian aturan Firestore dijalankan oleh
`node tool/check-emulators.mjs` tanpa mengubah `firestore.rules`. Uji browser
memakai emulator: pemilik menambah penghuni sementara dengan sandi awal,
penghuni masuk memakai sandi awal tersebut, lalu mengganti sandi di Profil
(sandi lama ditolak, sandi baru diterima). Akun dan dokumen uji dihapus
kembali ke baseline 1 penghuni, 2 akun, 1 pembayaran, dan 2 pesan.

Verifikasi Tahap 6 mencakup 38 pengujian Flutter, analisis Dart, pemeriksaan
aturan emulator, build web, dan peluncur Windows. Uji lintas peran memakai akun
pemilik melalui API emulator dan dua akun penghuni melalui browser; tampilan
pemilik juga dicakup oleh pengujian widget. Pemulihan sesi pemilik di alamat
peluncur diverifikasi menggunakan Auth emulator. Akun dan dokumen uji
dihapus; baseline kembali ke 1 dokumen akun, 4 penghuni, 6 pembayaran, dan
0 pesan.
