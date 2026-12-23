/// Konstanta aplikasi. Angka tarif adalah desain sendiri (desain teknis bagian 4).
library;

/// Sama dengan `version` di pubspec.yaml (tanpa nomor build).
const String kVersiAplikasi = '1.0.0';

/// Versi Kebijakan Privasi yang disetujui saat Daftar. Naikkan bila isinya
/// berubah berarti (kebijakan_privasi_screen.dart).
const String kVersiKebijakan = 'v1.0';

/// APK untuk demo kampus dibuat dengan "MODE_DEMO": true di env.json. Build
/// rilis tanpa itu (untuk publik) tidak punya tombol akun dan alat demo.
const bool kModeDemo = bool.fromEnvironment(
  'MODE_DEMO',
  defaultValue: !bool.fromEnvironment('dart.vm.product'),
);

/// Tampilkan tombol "Demo Pelanggan / Demo Mitra" di layar Masuk.
const bool kShowDemoLogin = kModeDemo;

/// Tampilkan alat demo: Simulasi Perjalanan, lanjutkan status dealer,
/// dan pindahkan data contoh ke sekitar pengguna.
const bool kShowDemoTools = kModeDemo;

// ---- Tarif (Rupiah) ----
const int kTarifDaruratPerKm = 3000;
const int kBiayaKunjunganServisBerkala = 10000;
const int kTarifDerekDasar = 150000;
const int kTarifDerekPerKm = 15000;

/// Tujuan derek sedekat ini dianggap salah pilih titik.
const double kJarakMinDerekKm = 0.1;
const int kBiayaDiagnosaDasar = 25000;

/// Potongan aplikasi 10%; mitra menerima 90%.
const double kPotonganAplikasi = 0.10;

/// Jarak garis lurus (Haversine) dikali faktor ini sebagai estimasi jarak jalan.
const double kFaktorJalan = 1.3;

// ---- Pencarian mitra ----
const int kRadiusMitraDefaultKm = 10;
const int kRadiusMitraMinKm = 3;
const int kRadiusMitraMaxKm = 20;
const Duration kBatasCariDarurat = Duration(minutes: 3);
const Duration kBatasCariServisBerkala = Duration(hours: 2);
const Duration kHitungMundurOrderMasuk = Duration(seconds: 30);

/// Bila GPS belum dapat posisi selama ini, tawarkan pilih lokasi manual.
const Duration kBatasTungguGps = Duration(seconds: 10);
