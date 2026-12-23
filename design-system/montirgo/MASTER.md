# MontirGo — Pedoman UI/UX (Master)

Sumber kebenaran tampilan untuk implementasi Flutter. Desain referensi ada di project Google Stitch
"MontirGo Mobile App Design". Kalau Stitch dan dokumen ini berbeda, **dokumen ini yang dipakai**.

Ringkasan token yang bisa dibaca mesin/agen ada di [`DESIGN.md`](../../DESIGN.md) (format DESIGN.md, plus
`.impeccable/design.json`). Isinya diturunkan dari dokumen ini + kode ekspor Stitch. **Bila mengubah token di sini,
ubah juga DESIGN.md.** Catatan per layar tetap hanya di dokumen ini.

Prinsip utama: **pelanggan yang panik dan mitra yang sedang di jalan harus paham layar dalam 3 detik.**
Satu layar = satu tujuan = satu tombol utama.

---

## 1. Warna (token, jangan pakai hex langsung di widget)

| Token | Light | Dark | Dipakai untuk |
|---|---|---|---|
| `primary` | `#C2410C` | `#FB923C` | Tombol utama (teks putih / teks gelap di dark), link teks kecil |
| `brand` | `#EA580C` | `#F97316` | Ikon, ilustrasi, progress, indikator nav aktif, aksen besar. **Bukan** latar teks kecil |
| `navy` | `#1B2A41` | `#E2E8F0` | Judul, header mitra |
| `danger` | `#DC2626` | `#F87171` | Darurat, SOS, Keluar, Hapus, Batalkan |
| `dangerText` | `#C81E1E` | `#F87171` | Teks merah kecil di atas `dangerTint` (pesan error, chip Darurat) |
| `success` | `#15803D` | `#4ADE80` | Teks status sukses, harga pendapatan |
| `background` | `#F8FAFC` | `#0F172A` | Latar layar |
| `surface` | `#FFFFFF` | `#1E293B` | Kartu, sheet |
| `textPrimary` | `#0F172A` | `#F8FAFC` | Teks utama |
| `textSecondary` | `#5B6A80` | `#CBD5E1` | Caption, keterangan. **Tidak boleh lebih terang** |
| `border` | `#E2E8F0` | `#334155` | Garis kartu & input |

Kontras sudah dicek (WCAG AA ≥ 4,5:1): putih di `#C2410C` = 5,18 · `#5B6A80` di putih = 5,50 dan di `#F1F5F9` = 5,02 · `#C81E1E` di `#FFEDEA` = 5,07 ·
`#15803D` di putih = 5,02 · putih di `#DC2626` = 4,83 · `#CBD5E1` di `#1E293B` = 9,85.
Yang **gagal** dan dilarang: putih di `#EA580C` (3,56), `#16A34A` di putih (3,3), `#94A3B8` di putih (2,56).

## 2. Tipografi — Plus Jakarta Sans

| Peran | Ukuran / Berat |
|---|---|
| Display (angka besar: total, pendapatan) | 28 / Bold, angka tabular |
| Headline (judul layar) | 20 / Bold |
| Title (judul kartu, nama montir) | 16 / SemiBold |
| Body | 14 / Regular, line-height 1.5 |
| Input | 16 / Regular |
| Label tombol | 16 / SemiBold |
| Caption (minimum) | 12 / Medium |

Tidak ada teks di bawah 12. Harga & ETA pakai `FontFeature.tabularFigures()` agar tidak "goyang" saat berubah.
Format uang selalu `Rp50.000` (titik ribuan, tanpa spasi) lewat satu fungsi `formatRupiah()`.

## 3. Ruang, bentuk, bayangan

- Grid 4/8: jarak 4, 8, 12, 16, 24, 32. Padding layar 16.
- Radius: kartu 16, tombol 12, chip 999 (pill), bottom sheet 24 (atas).
- Bayangan hanya 2 tingkat: `card` (blur 12, opacity 6%) dan `sheet` (blur 24, opacity 10%).
- Ikon: satu set saja (**Phosphor** varian *regular*), ukuran 20 (dalam teks) dan 24 (berdiri sendiri). Tanpa emoji.

## 4. Sentuhan & interaksi

- Semua yang bisa ditekan ≥ **48×48 dp** (termasuk ikon telepon, chat, hati, kembali, lonceng, SOS).
- Jarak antar target ≥ 8 dp.
- Setiap tekan ada umpan balik (ripple Material) < 100 ms.
- Tombol yang memproses: nonaktif + spinner di dalam tombol, label berubah ("Mencari…", "Menyimpan…").
- Aksi berbahaya (Batalkan pesanan, Hapus kendaraan, Keluar, Hapus akun) **selalu** pakai dialog konfirmasi
  dan warna `danger`; hapus kendaraan via swipe juga menampilkan SnackBar **"Urungkan"** 4 detik.
- Gestur wajib tugas: pinch/zoom peta, `Dismissible` di Garasi & notifikasi, `DraggableScrollableSheet`
  di beranda & tracking. Setiap gestur punya alternatif tombol (mis. menu ⋮ → Hapus).

## 5. Status & umpan balik (wajib ada di setiap layar data)

| State | Bentuk |
|---|---|
| Memuat | Skeleton kartu (bukan spinner layar penuh) |
| Kosong | Ilustrasi kecil + kalimat jelas + 1 tombol aksi ("Belum ada pesanan. Panggil montir pertama kamu") |
| Gagal / offline | Banner atas "Tidak ada koneksi internet" + tombol "Coba Lagi"; data terakhir tetap tampil |
| Sukses | SnackBar 3–4 detik atau layar sukses (Servis Selesai) |
| Realtime berubah | Status baru muncul dengan animasi singkat + getar ringan (haptic) + notifikasi lokal |

Status pesanan selalu **teks + ikon + warna**, tidak hanya warna:
`Mencari Montir` → `Diterima` → `Menuju Lokasi` → `Dikerjakan` → `Selesai` (atau `Dibatalkan`).

## 6. Navigasi

- Pelanggan: `Beranda · Pesanan · Garasi · Akun` — Mitra: `Beranda · Order · Pendapatan · Akun`. Maks 4, ikon + label.
- Tab aktif: ikon terisi + warna `brand` + label tebal.
- Alur bertahap (pesan darurat, daftar) punya tombol kembali yang **menyimpan isian**.
- Notifikasi pesanan membuka langsung layar tracking/order aktif terkait.
- Peran dipilih **saat Daftar**, bukan saat Masuk. Setelah login, app otomatis membuka beranda sesuai peran.
- Layar Masuk: form langsung di bawah judul → tombol **Masuk** (primary) → "atau" → tombol **Buat Akun Baru**
  (outline, sama tinggi). Di bawah ada kartu "Mau coba dulu?" dengan **Demo Pelanggan / Demo Mitra**
  (login sekali tekan ke akun contoh); kartu ini dikendalikan satu flag `kShowDemoLogin` agar bisa disembunyikan.

## 7. Bahasa (UX writing)

- Bahasa Indonesia santai-sopan, sapaan "kamu". Kalimat pendek, kata kerja di tombol ("Cari Montir Terdekat", bukan "OK").
- Pesan error = penyebab + cara memperbaiki: "Kata sandi minimal 8 karakter", bukan "Input tidak valid".
- Angka selalu dengan satuan: "1,2 km", "7 menit", "Rp15.000/km".

## 8. Khusus mitra (dipakai sambil di jalan)

- Kartu order masuk: informasi terpenting paling atas — **jenis layanan, jarak, estimasi pendapatan** — lalu tombol besar Terima/Tolak dengan hitung mundur.
- Satu tombol status besar di bawah yang labelnya berubah sesuai tahap; tidak perlu memilih dari daftar.
- Toggle "Siap Terima Order" selalu terlihat di beranda mitra; saat offline tampilkan state kosong yang menjelaskan.

## 9. Mode gelap

Semua warna lewat `ThemeData` + `ColorScheme` (light & dark). Pilihan Tema: Terang / Gelap / Ikuti Sistem,
disimpan di `SharedPreferences`. Peta memakai tile gelap saat mode gelap.
- Layar 21 Pengaturan → "Tema Aplikasi": tiga kartu pratinjau (Terang, Gelap, Ikuti Sistem), default **Ikuti Sistem**,
  keterangan "Ikuti Sistem menyesuaikan dengan pengaturan HP kamu." Tema baru berlaku langsung tanpa restart.
- Kode: `ThemeProvider` menyimpan `ThemeMode.light/dark/system` → `MaterialApp(theme, darkTheme, themeMode)`.
  Saat `system`, Flutter otomatis mengikuti pengaturan HP. Pilihan tema juga ada di Pengaturan mitra (pakai layar yang sama).
- Switch di Pengaturan memakai warna `brand` (oranye), bukan hijau.

## 10. Daftar periksa sebelum layar dianggap selesai

- [ ] Hanya satu tombol utama
- [ ] Teks ≥ 12, kontras sesuai tabel warna
- [ ] Target sentuh ≥ 48 dp, ikon-saja punya `Semantics`/`tooltip`
- [ ] Ada state memuat, kosong, dan gagal
- [ ] Aksi berbahaya pakai konfirmasi
- [ ] Dicek di HP kecil (360 dp) dan mode gelap
- [ ] Bottom sheet / tombol bawah tidak tertutup gesture bar (SafeArea)

## 11. Logo

"Pin Montir": kepala kunci pas yang sekaligus menjadi pin lokasi, dengan baut sebagai titiknya. Artinya montir datang ke
lokasimu. Berkas induk ada di `design-system/montirgo/logo/` (SVG, dan PNG 512 px).

- **Di aplikasi** pakai `LogoMontirGo` (simbol) atau `MerekMontirGo` (simbol + tulisan). Keduanya mengikuti tema.
- **Warna:** pin `navy`, baut `brand`. Di latar gelap pin putih, baut `#FB923C`. Ikon aplikasi selalu berlatar `#1B2A41`.
- **Di bawah 24 px** pakai `montirgo-simbol-kecil.svg` (tanpa baut). Ikon notifikasi memakai versi ini.
- **Ruang kosong** di sekeliling logo minimal selebar bautnya.
- Jangan dimiringkan, diregangkan, diberi bayangan, atau diganti warnanya.
- Bila bentuknya berubah, ubah juga `res/drawable/*.xml` dan `lib/widgets/logo_montirgo.dart`.

---

## Lampiran — Daftar layar di Stitch

Pelanggan: 1/1b/1c Onboarding · 2 Masuk · 2b Daftar · 26 Izin Lokasi · 3 Beranda · 20 Beranda (Dark) ·
4 Panggil Montir Darurat · 23 Mencari Montir · 24 Montir Tidak Ditemukan · 5 Lacak Montir ·
15 Lacak (Keamanan/SOS) · 25 Konfirmasi Batal · 28 Konfirmasi Derek · 13 Chat · 6 Pembayaran & Ulasan ·
18 Invoice · 7 Pesan Derek · 45 Pilih Cara Servis → (40 Booking Servis Berkala → 14 Pilih Mitra) atau
(42 Pilih Dealer Resmi → 43 Booking Dealer → 44 Booking Terkonfirmasi) · 16 Pesanan · 22 Garasi ·
39 Tambah Kendaraan · 17 Pengingat Servis · 11 Akun · 21 Pengaturan.

**Alur, istilah, dan status per jenis pesanan: lihat [`ALUR.md`](ALUR.md).** Ringkasnya:
- Beranda (3, sudah diubah di Stitch): kartu Pesanan Aktif paling atas → "Butuh apa?": Darurat + Servis Berkala + Derek →
  kendaraan utama dengan baris pengingat km → Riwayat Terakhir. Tile "Cek Aki" dihapus.
- Istilah tunggal "Servis Berkala" (bukan "Servis Rutin"); layar 40 sudah diganti di Stitch; tag di Pesanan (16) mengikuti saat coding.
- Layar 20 Beranda (Dark) di Stitch sudah disamakan dengan layar 3 (contoh mode gelap); di kode cukup satu widget yang
  mengikuti tema.

Mitra: 8 Beranda Mitra · 27 Beranda Mitra (Offline) · 9 Order Aktif · 19 Butuh Derek ·
10 Pendapatan · 12 Akun Mitra · 41 Layanan & Tarif · 21 Pengaturan.

Catatan layar baru (17 Des 2026):
- Audit konsistensi 18 Des (semua layar dicek terhadap ALUR.md), sudah diperbaiki di Stitch:
  1b Onboarding 2 ("Servis berkala", sebut dealer resmi) · 7 Pesan Derek (nama merek asli diganti "Bengkel Sinar Jaya
  Motor") · 10 Pendapatan (tag Servis Berkala + "Bersih setelah potongan aplikasi 10%") · 16 Pesanan (tag Servis Berkala
  + kartu Dealer Resmi "Lihat Tiket") · 22 Garasi (tanpa odometer saat ini; "Servis terakhir" + "Ganti oli di X km" +
  "Servis gratis: sisa 3") · 44 Tiket (tombol utama "Lihat Pesanan").
- Polish visual alur demo 18 Des (Stitch sudah diperbarui), **berlaku juga saat coding**:
  - Kartu berstatus/aktif **tidak** memakai garis di satu sisi; pakai border penuh `brand` 40% + latar tint
    (`#FFF7ED` terang, `surface` gelap). Berlaku di Beranda (3, 20) dan kartu sejenis lain.
  - Teks sekunder kecil selalu `textSecondary` dan ≥ 12 sp; jangan abu-abu yang lebih pucat.
  - Catatan informasi memakai ikon & teks netral (`textSecondary`); merah hanya untuk error/bahaya.
  - Label bagian form: 13 sp semibold `navy`, jarak 20 dp di atas, 8 dp di bawah (layar 4, 6, dan form lain).
  - Harga: rata kanan, angka tabular (`FontFeature.tabularFigures()`), baris Total semibold `navy`.
  - Metode bayar selalu "Tunai / Digital", dipilih **sebelum** pesanan dikirim (lembar "Mau bayar pakai apa?"; untuk
    Servis Berkala di konfirmasi mitra). Digital: dana ditahan sebesar estimasi sampai mitra menekan Selesaikan.
    Tombol: "Bayar & Cari Montir" (Digital) / "Cari Montir" (Tunai).
  - Tombol layar 6: "Kirim Ulasan", atau "Bayar & Kirim Ulasan" bila ada kekurangan dana digital.
- Kejelasan UX pelanggan & mitra 18 Des (Stitch sudah diperbarui), **berlaku juga saat coding**:
  - Prinsip: setiap layar menjawab "apa yang terjadi sekarang", "apa langkah berikutnya", dan "berapa biayanya / berapa
    yang saya terima". Mitra selalu melihat **pendapatan bersih** (90%), bukan harga pelanggan.
  - 23 Mencari Montir: chip hitung mundur (bukan "Radius 5 km"), "Kami cari sampai 3 menit. Kamu belum dikenai biaya."
  - 24 Tidak Ditemukan: "dibatalkan otomatis, tidak dikenai biaya"; pilihan Cari Lagi · Pesan Derek · "Jadwalkan Servis
    Berkala untuk nanti". Tombol "Perluas Radius" dihapus (radius milik mitra, bukan pelanggan).
  - 28 Konfirmasi Derek: rincian biaya cek montir Rp31.000 (Rp25.000 + jarak) + estimasi derek Rp196.500 = Rp227.500;
    tombol kedua "Tolak, Lanjut Diperbaiki di Tempat"; catatan biaya cek tetap dibayar.
  - 19 Butuh Derek: alasan (Mesin rusak berat / Butuh alat bengkel / Kecelakaan) + tujuan di peta; tombol "Sarankan ke
    Pelanggan" (derek belum dipanggil sebelum pelanggan setuju); tampilkan estimasi derek dan biaya cek untuk montir.
  - 13 Chat (pelanggan & mitra): dibuka dari ikon chat di samping telepon (angka = belum dibaca), sejak mitra menerima
    sampai selesai; sesudahnya hanya bisa dibaca. "Lihat Peta" di Stitch menjadi "Lihat Pesanan". Balasan cepat berbeda
    per peran; "Kirim lokasi" tidak dipakai karena titik jemput sudah ada di peta mitra. Pesan gagal bisa diketuk ulang.
  - 8 Beranda Mitra: switch oranye, judul kartu navy (bukan merah), "Estimasi pendapatanmu Rp45.000 – Rp108.000"
    paling menonjol + "Sudah dipotong biaya aplikasi 10%", keterangan "Order otomatis ditolak bila waktu habis".
  - 27 Beranda Mitra Offline: state kosong menjelaskan akibat offline + tombol "Mulai Terima Order".
  - 9 Order Aktif: tombol utama selalu menyebut **langkah berikutnya** (saat Menuju Lokasi: "Sudah Sampai, Mulai
    Kerjakan"), baris "Langkah berikutnya: …", tombol Buka Navigasi, chat, tautan "Butuh derek?", chip
    "Demo: Simulasi Perjalanan" (hanya bila `kShowDemoTools`).
  - 10 Pendapatan: riwayat montir tanpa order Derek; keterangan "Nominal sudah bersih (90%)".
  - 36 Beranda Mitra Terkunci: tanpa kata "atur tarif"; kartu "Yang terjadi berikutnya" (3 langkah).
- 39 Tambah Kendaraan: semua switch (kendaraan utama, jatah gratis) berwarna `brand` oranye, sudah sama di Stitch.
  Kartu opsional "Punya jatah servis gratis dari dealer?" (switch, default **mati**; Stitch menampilkannya menyala
  sebagai contoh). Saat menyala: stepper "Total servis gratis" (1–10), stepper "Sudah dipakai" (0–total), input
  "Berlaku sampai km" (opsional), dan baris info "Sisa: N servis". Disimpan ke `vehicles.free_service_total/used/max_km`;
  switch mati = kolom dikosongkan. Pengguna bisa mengubahnya lagi lewat Garasi → edit kendaraan.
- 42–44 Dealer Resmi: simulasi, nama dealer pelesetan (AHAZZ, Hondo), tanpa logo/warna merek asli.
  Chip "Garansi Aktif" (datanya tidak ada) dan "Langkah 1 dari 2" dari Stitch tidak dipakai.
- 45 Pilih Cara Servis: kalimat "kendaraan di bawah 2 tahun biasanya lebih tepat ke dealer" adalah saran umum
  buatan sendiri, bukan aturan garansi resmi; boleh dihapus.
- 40 Booking Servis Berkala: estimasi = harga paket + biaya kunjungan Rp10.000 (sesuai desain teknis bagian 4).
- 41 Layanan & Tarif: tarif **ditetapkan platform** (read-only); mitra hanya memilih layanan yang dikerjakan
  dan radius kerja. Potongan aplikasi **10%** (sudah diputuskan), mitra menerima 90%.
  Beda dari Stitch: isi daftar mengikuti `service_catalog` (dikelompokkan Darurat / Servis Berkala, harga motor dan mobil
  sebaris), tanpa ikon per layanan. Mitra derek hanya mengatur kendaraan dan radius. Keluar tanpa menyimpan ditanya dulu.
- 17 Pengingat Servis: tiap item hanya menampilkan target km ("Berikutnya di 14.450 km") + km & tanggal servis
  terakhir + tombol "Jadwalkan Servis". Tanpa hitung mundur hari dan tanpa lingkaran (lihat desain teknis 3.7).
  Beda dari Stitch: hanya paket yang ada di katalog (tanpa Ganti Kampas Rem), tombolnya di bawah keterangan supaya muat
  di layar sempit, ada "Isi Km"/"Ubah Km" untuk paket yang belum tercatat servis, dan chip merah "Sudah waktunya".
- 14 Pilih Mitra: satu kartu berlabel "Mitra Baru" (masa percobaan).
- Mitra favorit: ikon hati di 14 (kanan atas kartu) dan 16 Riwayat (di samping nama mitra, hanya pesanan selesai).
  Kosong = garis `textSecondary`, favorit = terisi `danger`; area sentuh 48. Layar **Mitra Favorit** (tidak ada di
  Stitch) dibuka dari 11 Akun: tombol "Pesan Servis Berkala" membuka 40, lalu mitranya teratas dan ditonjolkan di 14.
  Mitra derek hanya bisa disimpan, karena Derek dan Darurat selalu dikirim ke mitra terdekat.
- **SOS** (15): tombol bulat merah 56 di kanan bawah peta Lacak. Hanya membuka sheet Bagikan Lokasi; tidak ada yang dihubungi
  sebelum pengguna memilih. "Telepon 112" selalu terlihat di bawah sheet, di luar bagian yang digulir. Tautan peta berisi posisi
  saat dikirim, jadi jangan ditulis "posisi langsung". Tanpa GPS yang dikirim titik jemput, dan teksnya mengatakan begitu.
- **Invoice** (18): kertasnya selalu tema terang karena dibagikan sebagai gambar. Satu tombol "Bagikan Invoice" (Unduh PDF di
  Stitch tidak dibuat). Rincian = estimasi + penyesuaian = total; jasa dan suku cadang tidak dicatat terpisah.
- **Alamat Tersimpan** dan **Kontak Darurat** (tidak ada di Stitch): dari tab Akun, kerangka `KerangkaDaftarPribadi`. Alamat
  muncul sebagai chip di atas alamat pada layar Pilih Lokasi di Peta.

Pendaftaran mitra (stepper 4 langkah: Akun → Dokumen → Keahlian → Kuis): 2b Daftar (Langkah 1) ·
29 Dokumen Identitas · 30 Bukti Keahlian · 31 Kuis (intro) · 32 Soal Kuis · 33 Hasil Kuis (Lulus) ·
34 Status Pengajuan · 35 Perlu Revisi · 36 Beranda Mitra (Terkunci).
Admin: 37 Verifikasi Mitra (daftar) · 38 Detail Verifikasi. Alur & aturan: lihat
`docs/research/2026-12-17-persyaratan-pendaftaran-mitra.md` bagian 6.
Beda dari Stitch (sudah dibangun):
- 29/30: isi mengikuti tipe mitra (montir, bengkel, derek). Ditambah isian 4 digit NIK dan tautan isi persetujuan.
- 31/33: menampilkan sisa percobaan dan kapan boleh mengulang. Hasil "Belum lulus" memakai layar 33 yang sama.
- 34: satu layar untuk menunggu, disetujui, ditolak, dan perlu revisi (35). Tanpa "Hubungi Bantuan" karena belum ada
  kontak bantuan sungguhan. 35 ditambah "Ubah Data Keahlian".
- 36: tanpa kartu pendapatan Rp0; header sama dengan Beranda Mitra (8).
- 38: foto yang perlu diulang ditandai per foto. Setujui butuh semua pemeriksaan dicentang; revisi dan tolak butuh catatan.
- Pesan kesalahan form tampil tepat di atas tombol bawah (`BarBawah(galat: …)`), bukan di ujung isi yang digulir.
