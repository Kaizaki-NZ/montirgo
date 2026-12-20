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
{ "SUPABASE_URL": "https://xxxx.supabase.co", "SUPABASE_ANON_KEY": "...", "DEMO_PASSWORD": "..." }
```

lalu jalankan `flutter run --dart-define-from-file=env.json`. Jangan pernah menaruh `service_role` key di aplikasi atau repo.
Tanpa `env.json`, aplikasi menampilkan layar petunjuk setup dan tidak crash.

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
