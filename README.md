<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="design-system/montirgo/logo/montirgo-logo-gelap.svg">
  <img src="design-system/montirgo/logo/montirgo-logo.svg" alt="MontirGo" width="380">
</picture>

**Montir darurat, servis berkala, dan derek dalam satu aplikasi.**

![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.13-0175C2?logo=dart&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-PostgreSQL-3FCF8E?logo=supabase&logoColor=white)
![Android](https://img.shields.io/badge/Android-7.0%2B-34A853?logo=android&logoColor=white)

[**Unduh APK**](https://github.com/Kaizaki-NZ/montirgo/releases/latest) · [Fitur](#fitur) · [Tampilan](#tampilan) · [Arsitektur](#arsitektur) · [Menjalankan](#menjalankan) · [Pengujian](#pengujian) · [Dokumentasi](#dokumentasi)

</div>

---

MontirGo mempertemukan pengendara motor dan mobil dengan montir keliling, bengkel UMKM, dan penyedia derek di sekitarnya.
Pelanggan melihat estimasi biaya sebelum memesan dan memantau posisi montir di peta. Mitra menerima order di sekitarnya
dan melihat pendapatan bersihnya sebelum menekan Terima.

Aplikasi ini dibuat untuk mata kuliah Pemrograman Mobile. **Pembayaran digital dan Dealer Resmi adalah simulasi**: tidak ada
uang sungguhan yang berpindah, dan nama dealernya fiktif.

## Unduh

APK untuk Android 7.0 ke atas ada di [halaman Releases](https://github.com/Kaizaki-NZ/montirgo/releases/latest). Pilih
`arm64-v8a` untuk hampir semua HP sekarang, atau `armeabi-v7a` untuk HP lama 32-bit.

## Tampilan

### Pelanggan

<table>
  <tr>
    <td width="25%" align="center"><img src="docs/gambar/beranda.webp" alt="Beranda dengan peta dan pilihan layanan"><br><b>Beranda</b></td>
    <td width="25%" align="center"><img src="docs/gambar/darurat.webp" alt="Formulir panggil montir darurat"><br><b>Panggil Darurat</b></td>
    <td width="25%" align="center"><img src="docs/gambar/pembayaran.webp" alt="Pilihan bayar tunai atau digital"><br><b>Pembayaran</b></td>
    <td width="25%" align="center"><img src="docs/gambar/lacak.webp" alt="Posisi montir di peta dan perkiraan waktu tiba"><br><b>Lacak Montir</b></td>
  </tr>
</table>

### Mitra dan mode gelap

<table>
  <tr>
    <td width="25%" align="center"><img src="docs/gambar/order-masuk.webp" alt="Order darurat masuk dengan batas waktu"><br><b>Order Masuk</b></td>
    <td width="25%" align="center"><img src="docs/gambar/order-aktif.webp" alt="Mitra menuju lokasi pelanggan"><br><b>Order Aktif</b></td>
    <td width="25%" align="center"><img src="docs/gambar/pendapatan.webp" alt="Grafik pendapatan mingguan"><br><b>Pendapatan</b></td>
    <td width="25%" align="center"><img src="docs/gambar/mode-gelap.webp" alt="Layar lacak dalam mode gelap"><br><b>Mode Gelap</b></td>
  </tr>
</table>

## Fitur

**Pelanggan**

- **Darurat:** pilih keluhan, lihat estimasi, lalu montir terdekat dicarikan sampai 3 menit.
- **Servis Berkala:** pilih jadwal dan mitra, atau pesan ke Dealer Resmi (simulasi) dengan jatah servis gratis.
- **Derek:** tentukan titik jemput dan tujuan. Montir juga bisa menyarankan derek bila kendaraan tidak bisa diperbaiki di tempat.
- **Lacak langsung:** posisi mitra di peta, perkiraan waktu tiba, chat, telepon, dan tombol SOS.
- **Harga terbuka:** harga akhir yang jauh di atas estimasi harus disetujui pelanggan lebih dulu.
- **Garasi:** data kendaraan, riwayat perawatan, dan pengingat servis berdasarkan kilometer.
- **Lainnya:** ulasan, invoice, mitra favorit, alamat tersimpan, dan kontak darurat.

**Mitra**

- Pendaftaran bertahap dengan unggah dokumen dan kuis kompetensi, lalu diverifikasi admin.
- Order masuk sesuai layanan, jenis kendaraan, dan radius kerja, lengkap dengan estimasi pendapatan bersih.
- Satu tombol utama untuk tiap tahap kerja, dengan foto bukti sebelum order diselesaikan.
- Grafik pendapatan mingguan dan riwayat order.

**Admin**

- Memeriksa dokumen dan hasil kuis, lalu menyetujui atau menolak pendaftaran mitra.

## Arsitektur

```mermaid
flowchart LR
  subgraph App["Aplikasi Flutter"]
    direction LR
    Screen --> Provider --> Service
  end
  subgraph SB["Supabase"]
    Auth
    DB[("PostgreSQL<br/>RLS + RPC")]
    Realtime
    Storage
  end
  Service --> Auth
  Service --> DB
  Service --> Storage
  DB --> Realtime --> Service
  App --> OSM["OpenStreetMap"]
```

Setiap layar mengikuti pola `Screen → Provider → Service → Supabase`. Aturan penting berjalan di database, bukan hanya di
aplikasi:

- **Row Level Security** aktif di semua tabel, sehingga pengguna hanya membaca data yang menjadi haknya.
- **Harga dihitung server** lewat fungsi RPC. Angka dari aplikasi tidak dipercaya.
- **Order yang diterima dua mitra bersamaan** hanya jatuh ke satu mitra.
- **Sesi login dienkripsi** dengan kunci dari Android Keystore.

| Bagian | Teknologi |
|---|---|
| Aplikasi | Flutter, Dart, `provider` |
| Backend | Supabase: Auth, PostgreSQL, Realtime, Storage |
| Peta dan lokasi | `flutter_map`, OpenStreetMap, `geolocator`, `geocoding` |
| Grafik dan notifikasi | `fl_chart`, `flutter_local_notifications` |

<details>
<summary><b>Struktur folder</b></summary>

```
lib/
  core/        token warna, tema, tarif, format Rupiah, perhitungan jarak
  models/      bentuk data dari Supabase
  services/    akses Supabase, lokasi, notifikasi, sesi terenkripsi
  providers/   state tiap alur
  screens/     admin/ auth/ customer/ onboarding/ partner/ shared/
  widgets/     komponen yang dipakai bersama
supabase/      skema, data demo, migrasi, dan uji RLS & RPC
test/          tes unit, widget, dan service
docs/          PRD, desain teknis, dan riset
design-system/ pedoman tampilan, alur, dan logo
tool/          skrip bantu
```

</details>

## Menjalankan

**Kebutuhan:** Flutter 3.47 atau lebih baru, HP atau emulator Android 7.0+, dan proyek [Supabase](https://supabase.com) (paket gratis cukup).

1. Ambil kode dan paketnya.

   ```bash
   git clone https://github.com/Kaizaki-NZ/montirgo.git
   cd montirgo
   flutter pub get
   ```

2. Siapkan database dengan mengikuti [`supabase/README.md`](supabase/README.md).

3. Buat `env.json` di folder utama. Berkas ini sudah masuk `.gitignore`.

   ```json
   {
     "SUPABASE_URL": "https://xxxx.supabase.co",
     "SUPABASE_ANON_KEY": "...",
     "DEMO_PASSWORD": "...",
     "MODE_DEMO": true
   }
   ```

4. Jalankan aplikasinya.

   ```bash
   flutter run --dart-define-from-file=env.json
   ```

Tanpa `env.json`, aplikasi menampilkan petunjuk penyiapan. `DEMO_PASSWORD` dan `MODE_DEMO` memunculkan tombol akun demo dan
alat simulasi, jadi hanya untuk APK demo.

> [!WARNING]
> Jangan pernah menaruh kunci `service_role` atau `secret` Supabase di aplikasi maupun di repo ini.

<details>
<summary><b>Membuat APK rilis</b></summary>

```bash
bash tool/buat_kunci_rilis.sh   # sekali saja; cadangkan hasilnya, jangan di-commit
flutter build apk --release --split-per-abi --dart-define-from-file=env.json \
  --obfuscate --split-debug-info=build/simbol
```

- Untuk rilis publik, pakai berkas lain (mis. `rilis.env.json`) yang hanya berisi `SUPABASE_URL` dan `SUPABASE_ANON_KEY`,
  supaya kata sandi dan alat demo tidak terbawa di APK.
- Simpan isi `build/simbol` per versi. `flutter symbolize` memerlukannya untuk membaca laporan crash.
- APK dengan kunci berbeda tidak bisa menimpa yang lama, jadi hapus dulu versi lama dari HP.

</details>

## Pengujian

```bash
flutter analyze
flutter test
```

| Jenis | Jumlah | Cakupan |
|---|---:|---|
| Tes Flutter | 322 | Logika, alur layar, akses Supabase dengan server tiruan, huruf besar, dan kontras |
| Pengecekan SQL | 334 | RLS, RPC, dan aturan harga di [`supabase/tests.sql`](supabase/tests.sql) |

## Batasan

- Notifikasi bersifat lokal, jadi hanya muncul selama aplikasi masih berjalan di latar.
- Perkiraan waktu tiba dihitung dari jarak garis lurus, bukan rute jalan.
- Baru diuji di Android.

## Dokumentasi

| Dokumen | Isi |
|---|---|
| [PRD](docs/PRD.md) | Masalah, pengguna, tujuan, dan ruang lingkup |
| [Desain teknis](docs/2026-12-17-desain-teknis.md) | Arsitektur, skema database, RPC, dan tarif |
| [Pedoman tampilan](design-system/montirgo/MASTER.md) | Warna, tipografi, komponen, dan pemakaian logo |
| [Alur dan istilah](design-system/montirgo/ALUR.md) | Peta alur dan status tiap jenis pesanan |
| [Database](supabase/README.md) | Penyiapan Supabase, akun demo, dan migrasi |

## Atribusi

Peta © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright). Ikon [Phosphor](https://phosphoricons.com) (MIT).
Tulisan pada logo memakai bentuk huruf [Plus Jakarta Sans](https://github.com/tokotype/PlusJakartaSans) (SIL OFL 1.1).

---

<div align="center">
Dibuat oleh <a href="https://github.com/Kaizaki-NZ">Kaizaki-NZ</a>
</div>
