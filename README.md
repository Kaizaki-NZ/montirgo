# MontirGo

Aplikasi Flutter + Supabase untuk mencari **montir darurat**, **servis berkala**, dan **derek** terdekat.
Proyek mata kuliah Pemrograman Mobile.

- Apa & mengapa: [`docs/PRD.md`](docs/PRD.md)
- Bagaimana (arsitektur, database, milestone): [`docs/2026-12-17-desain-teknis.md`](docs/2026-12-17-desain-teknis.md)
- Tampilan (token & komponen): [`DESIGN.md`](DESIGN.md) · alur & istilah: [`design-system/montirgo/ALUR.md`](design-system/montirgo/ALUR.md)

## Menjalankan

Butuh Flutter 3.47+ dan HP/emulator Android.

```bash
flutter pub get
flutter run
```

Mulai M1, kunci Supabase dibaca saat build dan **tidak pernah ditulis di kode** (repo ini publik).
Buat `env.json` di root proyek (sudah masuk `.gitignore`):

```json
{
  "SUPABASE_URL": "https://xxxx.supabase.co",
  "SUPABASE_ANON_KEY": "...",
  "DEMO_PASSWORD": "...",
  "MODE_DEMO": true
}
```

lalu jalankan `flutter run --dart-define-from-file=env.json`. Jangan pernah menaruh `service_role` key di aplikasi atau repo.
Tanpa `env.json`, aplikasi menampilkan layar petunjuk setup dan tidak crash.

`DEMO_PASSWORD` dan `MODE_DEMO` hanya untuk APK demo: keduanya memunculkan tombol akun demo dan alat simulasi.

## Membuat APK rilis

```bash
bash tool/buat_kunci_rilis.sh   # sekali saja; cadangkan hasilnya, jangan di-commit
flutter build apk --release --split-per-abi --dart-define-from-file=env.json \
  --obfuscate --split-debug-info=build/simbol
```

Untuk rilis publik, pakai berkas lain (mis. `rilis.env.json`, juga tidak di-commit) yang hanya berisi
`SUPABASE_URL` dan `SUPABASE_ANON_KEY`, supaya kata sandi dan alat demo tidak ikut terbawa di APK.
Simpan isi `build/simbol` per versi: dipakai `flutter symbolize` untuk membaca laporan crash.
APK yang ditandatangani kunci berbeda tidak bisa menimpa yang lama, jadi hapus dulu versi lama dari HP.

Database (skema, data demo, uji RLS) dan cara menyiapkannya ada di [`supabase/README.md`](supabase/README.md).

## Tes

```bash
flutter analyze
flutter test
```

## Struktur

```
lib/
  core/        token warna, tema, konstanta tarif, format Rupiah, Haversine, ikon
  models/      data dari Supabase (M1+)
  services/    akses Supabase (M1+)
  providers/   state (provider)
  screens/     layar per peran: customer/ partner/ shared/
  widgets/     komponen dasar (PrimaryButton, AppCard, StatusChip)
```

## Lisensi pihak ketiga

Ikon [Phosphor](https://phosphoricons.com) (MIT), font Plus Jakarta Sans & Red Hat Mono (SIL OFL 1.1),
peta © OpenStreetMap contributors.
