---
name: MontirGo
description: Montir, bengkel, dan derek terdekat dalam satu aplikasi; tenang dan jelas untuk orang yang sedang mogok.
colors:
  primary: "#C2410C"
  primary-hover: "#9A3412"
  brand: "#EA580C"
  brand-tint: "#FFF7ED"
  brand-border: "#FDBA74"
  navy: "#1B2A41"
  navy-light: "#394760"
  navy-tint: "#ECF1FF"
  danger: "#DC2626"
  danger-hover: "#BF0715"
  danger-tint: "#FFEDEA"
  success: "#15803D"
  success-icon: "#16A34A"
  success-tint: "#EAFBF0"
  map-blue: "#0078D7"
  background: "#F8FAFC"
  surface: "#FFFFFF"
  surface-subtle: "#F1F5F9"
  text-primary: "#0F172A"
  text-secondary: "#5B6A80"
  border: "#E2E8F0"
  on-primary: "#FFFFFF"
  dark-primary: "#FB923C"
  dark-brand: "#F97316"
  dark-navy: "#E2E8F0"
  dark-danger: "#F87171"
  dark-success: "#4ADE80"
  dark-background: "#0F172A"
  dark-surface: "#1E293B"
  dark-text-primary: "#F8FAFC"
  dark-text-secondary: "#CBD5E1"
  dark-border: "#334155"
typography:
  display:
    fontFamily: "Plus Jakarta Sans, sans-serif"
    fontSize: "28px"
    fontWeight: 700
    lineHeight: "36px"
    letterSpacing: "-0.25px"
    fontFeature: "tnum"
  headline:
    fontFamily: "Plus Jakarta Sans, sans-serif"
    fontSize: "20px"
    fontWeight: 700
    lineHeight: "28px"
    letterSpacing: "-0.15px"
  headline-sm:
    fontFamily: "Plus Jakarta Sans, sans-serif"
    fontSize: "18px"
    fontWeight: 700
    lineHeight: "24px"
  title:
    fontFamily: "Plus Jakarta Sans, sans-serif"
    fontSize: "16px"
    fontWeight: 600
    lineHeight: "22px"
  title-sm:
    fontFamily: "Plus Jakarta Sans, sans-serif"
    fontSize: "14px"
    fontWeight: 600
    lineHeight: "20px"
  body:
    fontFamily: "Plus Jakarta Sans, sans-serif"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: "21px"
  input:
    fontFamily: "Plus Jakarta Sans, sans-serif"
    fontSize: "16px"
    fontWeight: 400
    lineHeight: "24px"
  label:
    fontFamily: "Plus Jakarta Sans, sans-serif"
    fontSize: "16px"
    fontWeight: 600
    lineHeight: "24px"
  label-sm:
    fontFamily: "Plus Jakarta Sans, sans-serif"
    fontSize: "13px"
    fontWeight: 600
    lineHeight: "18px"
  caption:
    fontFamily: "Plus Jakarta Sans, sans-serif"
    fontSize: "12px"
    fontWeight: 500
    lineHeight: "16px"
  mono:
    fontFamily: "Red Hat Mono, monospace"
    fontSize: "12px"
    fontWeight: 600
    lineHeight: "16px"
    letterSpacing: "0.5px"
rounded:
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "24px"
  full: "9999px"
spacing:
  xxs: "4px"
  xs: "8px"
  sm: "12px"
  md: "16px"
  lg: "24px"
  xl: "32px"
  section: "48px"
  page-margin: "16px"
  touch-target: "48px"
components:
  button-primary:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.on-primary}"
    typography: "{typography.label}"
    rounded: "{rounded.md}"
    padding: "14px 24px"
    height: "52px"
  button-primary-pressed:
    backgroundColor: "{colors.primary-hover}"
  button-outline:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.navy}"
    typography: "{typography.label}"
    rounded: "{rounded.md}"
    padding: "14px 24px"
    height: "52px"
  button-danger:
    backgroundColor: "{colors.danger}"
    textColor: "{colors.on-primary}"
    typography: "{typography.label}"
    rounded: "{rounded.md}"
    height: "52px"
  card:
    backgroundColor: "{colors.surface}"
    rounded: "{rounded.lg}"
    padding: "16px"
  card-active:
    backgroundColor: "{colors.brand-tint}"
    rounded: "{rounded.lg}"
    padding: "16px"
  chip-status-success:
    backgroundColor: "{colors.success-tint}"
    textColor: "{colors.success}"
    typography: "{typography.caption}"
    rounded: "{rounded.full}"
    padding: "2px 10px"
  chip-status-danger:
    backgroundColor: "{colors.danger-tint}"
    textColor: "{colors.danger}"
    typography: "{typography.caption}"
    rounded: "{rounded.full}"
    padding: "2px 10px"
  chip-filter-selected:
    backgroundColor: "{colors.brand-tint}"
    textColor: "{colors.primary}"
    typography: "{typography.label-sm}"
    rounded: "{rounded.full}"
    padding: "8px 14px"
  input:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.text-primary}"
    typography: "{typography.input}"
    rounded: "{rounded.md}"
    padding: "12px 16px"
    height: "52px"
  icon-tile:
    backgroundColor: "{colors.brand-tint}"
    textColor: "{colors.brand}"
    rounded: "{rounded.md}"
    size: "48px"
  emergency-tile:
    backgroundColor: "{colors.danger}"
    textColor: "{colors.on-primary}"
    typography: "{typography.title}"
    rounded: "{rounded.lg}"
    padding: "16px"
  bottom-sheet:
    backgroundColor: "{colors.surface}"
    rounded: "{rounded.xl}"
    padding: "16px"
---

# Design System: MontirGo

Sumber: 47 layar Google Stitch "MontirGo Mobile App Design" (tema Tailwind di kode ekspor Stitch) dan
[`design-system/montirgo/MASTER.md`](design-system/montirgo/MASTER.md). **Bila Stitch dan MASTER.md berbeda, MASTER.md
yang menang**, dan file ini sudah mengikutinya. Alur dan istilah ada di
[`design-system/montirgo/ALUR.md`](design-system/montirgo/ALUR.md). Platform: Flutter (Android), terang & gelap.

## Overview

**Creative North Star: "The Calm Workshop" (Bengkel yang Tenang)**

MontirGo terasa seperti bengkel langganan yang tenang: hangat karena oranye bengkel, tapi rapi dan tidak berisik.
Penggunanya sering sedang panik (motor mogok di pinggir jalan) atau sedang di jalan (mitra di atas motor). Karena itu
setiap layar harus dipahami dalam **3 detik**: satu tujuan, satu tombol utama, informasi terpenting paling atas.
Ini antarmuka **Operate**: ketepatan dan konsistensi lebih penting daripada ekspresi. Karakter merek muncul lewat
detail kecil yang presisi, bukan dekorasi.

Kepadatan sedang dan lapang: latar slate sangat terang, kartu putih bersudut 16 px, satu aksen oranye yang dipakai
hemat. Merah hanya untuk Darurat dan bahaya. Angka (harga, ETA, km, pendapatan) memakai angka tabular supaya tidak
"goyang" saat berubah. Mode gelap memakai slate gelap, bukan hitam murni, dengan aksen oranye yang lebih terang.

**Key Characteristics:**
- Satu layar = satu tujuan = satu tombol utama oranye.
- Status selalu teks + ikon + warna, dengan bentuk yang sama di semua layar.
- Oranye menuntun, merah memperingatkan, hijau mengonfirmasi uang & selesai.
- Peta di atas, `DraggableScrollableSheet` putih di bawah untuk alur yang berbasis lokasi.
- Target sentuh minimal 48 dp, teks minimal 12 sp.

## Colors

Satu aksen hangat (oranye bengkel) di atas fondasi slate-navy yang tenang, ditambah merah dan hijau fungsional.

### Primary
- **Oranye Kunci Pas** (`primary`): latar tombol utama dengan teks putih (kontras 5,18:1) dan link teks kecil. Ditekan → `primary-hover`.
- **Oranye Bengkel** (`brand`): ikon, ilustrasi, progress, indikator tab aktif, switch, garis rute. **Tidak pernah** jadi latar teks putih kecil (3,56:1, gagal AA).
- **Krem Oli** (`brand-tint`) + **Tepi Jingga** (`brand-border`): latar dan tepi kartu aktif (Pesanan Aktif, order masuk, pilihan terpilih).

### Secondary
- **Navy Malam** (`navy`): judul layar, judul kartu, header mitra, teks tombol outline. `navy-light` untuk header gelap bertingkat, `navy-tint` untuk ikon kendaraan/servis netral.

### Tertiary
- **Merah Darurat** (`danger`): tile Darurat, SOS, Batalkan, Hapus, Keluar, error. `danger-tint` untuk chip "Darurat" dan alasan bermasalah.
- **Hijau Lunas** (`success`): teks status Selesai, pendapatan mitra, harga yang sudah pasti (5,02:1). `success-icon` hanya untuk ikon/titik, **bukan teks**. `success-tint` untuk chip "Diterima", "Gratis".
- **Biru Peta** (`map-blue`): titik lokasi pengguna di peta saja.

### Neutral
- **Kabut Pagi** (`background`): latar layar. **Putih Kartu** (`surface`): kartu, sheet, app bar, input. `surface-subtle`: catatan info, baris sekunder.
- **Tinta** (`text-primary`) untuk teks utama; **Abu Pelat** (`text-secondary`, 5,50:1) untuk caption dan keterangan, tidak boleh lebih pucat.
- **Garis Halus** (`border`): tepi kartu, input, pemisah.
- Mode gelap memakai pasangan `dark-*` (latar `#0F172A`, kartu `#1E293B`, aksen `dark-primary`/`dark-brand`).

### Named Rules
**The One Wrench Rule.** Hanya satu tombol oranye penuh per layar. Aksi lain memakai tombol outline atau link teks.

**The Red Means Trouble Rule.** Merah hanya untuk Darurat, bahaya, dan error. Catatan informasi memakai ikon dan teks `text-secondary`, bukan merah.

**The Green Money Rule.** Nominal yang diterima mitra dan status Selesai berwarna `success`; harga yang masih estimasi tetap `text-primary` dengan kata "Estimasi".

## Typography

**Display Font:** Plus Jakarta Sans (dibundel sebagai aset, fallback sans-serif)
**Body Font:** Plus Jakarta Sans
**Label/Mono Font:** Red Hat Mono, khusus pelat nomor dan kode booking

**Character:** Plus Jakarta Sans geometris dan ramah, cukup tegas untuk judul tanpa terasa kaku; satu keluarga untuk
semua peran supaya tampilan tenang. Mono dipakai hanya untuk data yang dibaca per karakter.

### Hierarchy
- **Display** (700, 28 px, 36 px): angka besar: total biaya, pendapatan minggu ini. Selalu angka tabular.
- **Headline** (700, 20 px, 28 px): judul utama layar dan judul sheet ("Mencari montir terdekat…").
- **Headline-sm** (700, 18 px, 24 px): judul di app bar.
- **Title** (600, 16 px, 22 px): judul kartu, nama montir, nama kendaraan.
- **Title-sm** (600, 14 px, 20 px): judul baris daftar, label nilai di kartu ringkas.
- **Body** (400, 14 px, 1,5): isi, alamat, deskripsi.
- **Input** (400, 16 px): teks di field supaya HP tidak memperbesar layar.
- **Label** (600, 16 px): label tombol. **Label-sm** (600, 13 px): label bagian form (warna `navy`, 20 dp di atas, 8 dp di bawah) dan chip filter.
- **Caption** (500, 12 px): keterangan kecil, waktu, chip status. Batas bawah mutlak.
- **Mono** (600, 12 px, spasi 0,5 px): pelat "B 1234 XYZ", kode "DLR-2612-0457".

### Named Rules
**The Twelve Floor Rule.** Tidak ada teks di bawah 12 sp, termasuk label tab, chip, dan catatan kaki.

**The Steady Number Rule.** Harga, ETA, jarak, km, dan hitung mundur memakai `FontFeature.tabularFigures()` dan format `Rp50.000`.

## Layout

Satu kolom ponsel (dirancang di 390 dp, wajib rapi di 360 dp). Padding layar 16 dp. Grid 4/8 dengan langkah
4, 8, 12, 16, 24, 32; jarak antarbagian besar 48. Kartu disusun vertikal dengan jarak 16 dp; isi kartu 16 dp.
Tombol utama menempel di bawah layar atau di bawah sheet, lebar penuh, di atas gesture bar (SafeArea).

Dua pola halaman:
- **Peta + sheet** (Beranda, Mencari, Lacak, Order Aktif, Derek): peta mengisi atas, `DraggableScrollableSheet`
  putih bersudut atas 24 dp dengan handle abu di tengah.
- **Daftar/form** (Pesanan, Garasi, Booking, Pengaturan, Pendaftaran): app bar putih dengan tombol kembali 48 dp,
  isi bergulir, tombol utama di bawah. Alur bertahap memakai stepper berlabel ("Langkah 2 dari 4").

Navigasi bawah maksimal 4 tab berikon + label: pelanggan Beranda · Pesanan · Garasi · Akun; mitra Beranda · Order · Pendapatan · Akun.

## Elevation & Depth

Hampir datar. Kedalaman dibangun terutama oleh lapisan nada (latar slate → kartu putih → tint) dan garis tepi 1 px
`border`; bayangan hanya dua tingkat dan sangat lembut. Mode gelap tidak memakai bayangan, cukup beda nada
`dark-background` → `dark-surface`.

### Shadow Vocabulary
- **Card** (blur 12, opacity 6%, offset y 2): kartu di atas latar.
- **Sheet** (blur 24, opacity 10%, offset y −4): bottom sheet di atas peta, kartu mengambang di peta.

### Named Rules
**The Two Shadows Rule.** Hanya bayangan `card` dan `sheet`. Kartu aktif dibedakan dengan tepi dan tint, bukan bayangan lebih tebal.

## Shapes

Lengkung lembut dan konsisten. Kartu 16 dp, tombol dan input 12 dp, tile ikon 12 dp, chip dan avatar pill/lingkaran,
bottom sheet 24 dp di sudut atas. Tepi 1 px `border` pada kartu dan input; kartu aktif memakai tepi penuh
`brand-border`. Tidak ada garis tebal di satu sisi kartu.

## Components

### Buttons
Mantap dan mudah ditekan dengan jempol.
- **Shape:** sudut lembut (12 dp), tinggi 52 dp, lebar penuh di bawah layar.
- **Primary:** `primary` dengan teks putih, label 16/600. Satu per layar. Ditekan → `primary-hover` + ripple < 100 ms.
- **Memproses:** nonaktif + spinner di dalam tombol, label berubah ("Mencari…", "Menyimpan…").
- **Outline:** latar putih, tepi `border`, teks `navy` ("Tolak", "Buka Navigasi", "Batalkan Pencarian").
- **Danger:** `danger` dengan teks putih, hanya di dialog konfirmasi berbahaya.
- **Link teks:** `primary`, 13–14/600, minimal tinggi sentuh 48 dp ("Lihat Status", "Butuh derek?").

### Chips
- **Status:** pill dengan tint + teks warna sejenis: `success-tint`/`success` (Diterima, Gratis, Selesai), `danger-tint`/`danger` (Darurat, Perlu Perbaikan), `brand-tint`/`primary` (Servis Berkala, Langkah N dari M), `navy-tint`/`navy` (Derek, Dealer Resmi).
- **Filter/pilihan:** terpilih = `brand-tint` + tepi `brand` + teks `primary`; tidak terpilih = putih + tepi `border` + teks `text-primary`. Dipakai untuk kendala ("Ban bocor"), jenis kendaraan, jam slot.

### Cards / Containers
- **Corner Style:** 16 dp.
- **Background:** `surface` di atas `background`.
- **Shadow Strategy:** `card` (lihat Elevation).
- **Border:** 1 px `border`.
- **Internal Padding:** 16 dp; baris di dalam kartu berjarak 8–12 dp.
- **Kartu aktif:** `brand-tint` + tepi penuh `brand-border`. Untuk Pesanan Aktif, order masuk, dan pilihan terpilih.

### Inputs / Fields
- **Style:** putih, tepi 1 px `border`, sudut 12 dp, tinggi 52 dp, teks 16 sp, label di atas field (label-sm `navy`).
- **Focus:** tepi 2 px `brand`.
- **Error / Disabled:** tepi `danger` + pesan di bawah berisi penyebab dan cara memperbaiki; nonaktif = `surface-subtle` + teks `text-secondary`.

### Navigation
- **Bottom nav:** putih dengan garis atas `border`, 4 tab ikon Phosphor 24 + label caption. Aktif = ikon terisi + `brand` + label tebal; tidak aktif = `text-secondary`.
- **App bar:** putih, tombol kembali lingkaran 48 dp, judul headline-sm `navy`.
- **Header mitra:** blok `navy` bersudut bawah, avatar + nama + chip tipe mitra, toggle "Siap Terima Order" (switch `brand`), dua kartu statistik di dalamnya.

### Status Stepper (signature)
Baris 4 langkah horizontal (mis. Diterima → Menuju Lokasi → Dikerjakan → Selesai). Selesai = lingkaran `success-tint` dengan centang `success`; aktif = lingkaran `brand` dengan ikon putih + label `primary`; belum = lingkaran tepi `border` + label `text-secondary`. Di bawahnya satu baris "Langkah berikutnya: …" bila pengguna perlu bertindak.

### Emergency Tile (signature)
Tile lebar penuh `danger` dengan ikon dan teks putih: "Darurat" + "Montir datang dalam ±15 menit". Satu-satunya blok merah penuh di Beranda; dua layanan lain (Servis Berkala, Derek) adalah tile putih dengan ikon tint.

### Incoming Order Card (signature, mitra)
Kartu aktif dengan hitung mundur lingkaran di kanan atas. Urutan: jenis layanan + chip → jarak → **estimasi pendapatan bersih** (display, `success`) + "Sudah dipotong biaya aplikasi 10%" → kendaraan & alamat → tombol Tolak (outline) dan Terima Order (primary) berdampingan.

### Icons
Satu set: **Phosphor** varian regular (aktif tab: fill). 20 dp di dalam teks, 24 dp berdiri sendiri, di dalam tile ikon
48 dp. Tanpa emoji. (Ekspor Stitch memakai Material Symbols; di kode diganti Phosphor yang setara.)

## Do's and Don'ts

### Do:
- **Do** pakai satu tombol `primary` per layar dan letakkan di bawah, lebar penuh, tinggi 52 dp.
- **Do** tulis status sebagai teks + ikon + warna, dengan istilah dari ALUR.md ("Servis Berkala", "Pesanan", "Order").
- **Do** tampilkan biaya dengan kata "Estimasi" sampai harga final, rata kanan, angka tabular, baris Total semibold `navy`.
- **Do** tampilkan ke mitra pendapatan bersih (90%), bukan harga yang dibayar pelanggan.
- **Do** beri setiap layar data state memuat (skeleton), kosong (kalimat + 1 tombol), dan gagal (banner + Coba Lagi).
- **Do** sediakan alternatif tombol untuk setiap gestur (swipe hapus → menu ⋮ → Hapus).

### Don't:
- **Don't** taruh teks putih di atas `brand` (`#EA580C`); pakai `primary` untuk latar tombol.
- **Don't** pakai `success-icon` (`#16A34A`) atau abu `#94A3B8` sebagai warna teks di atas putih.
- **Don't** pakai garis tebal di satu sisi kartu untuk menandai status; pakai tepi penuh + tint.
- **Don't** pakai merah untuk catatan informasi biasa.
- **Don't** pakai nama, logo, atau warna merek dealer/kendaraan asli; nama dealer selalu pelesetan.
- **Don't** tulis teks di bawah 12 sp atau buat target sentuh di bawah 48 dp.
