# Font

| Folder / file | Lisensi | Status |
|---|---|---|
| `phosphor/` (Regular, Fill) | MIT, lihat `phosphor/LICENSE` | Terpasang. Ikon dipakai lewat `lib/core/app_icons.dart` |
| `PlusJakartaSans-{Regular,Medium,SemiBold,Bold}.ttf` | SIL OFL 1.1 | **Belum ada.** Unduh dari Google Fonts (fonts.google.com/specimen/Plus+Jakarta+Sans) |
| `RedHatMono-SemiBold.ttf` | SIL OFL 1.1 | **Belum ada.** Unduh dari Google Fonts (fonts.google.com/specimen/Red+Hat+Mono) |

Setelah file TTF ditaruh di folder ini, tambahkan ke `pubspec.yaml` di bawah `fonts:`:

```yaml
    - family: PlusJakartaSans
      fonts:
        - asset: assets/fonts/PlusJakartaSans-Regular.ttf
        - asset: assets/fonts/PlusJakartaSans-Medium.ttf
          weight: 500
        - asset: assets/fonts/PlusJakartaSans-SemiBold.ttf
          weight: 600
        - asset: assets/fonts/PlusJakartaSans-Bold.ttf
          weight: 700
    - family: RedHatMono
      fonts:
        - asset: assets/fonts/RedHatMono-SemiBold.ttf
          weight: 600
```

Selama file belum ada, Flutter memakai font bawaan (Roboto) sebagai cadangan.
Nama keluarga sudah dipakai di `lib/core/theme.dart` (`kFontSans`, `kFontMono`).

`phosphor/` disalin dari paket `phosphor_flutter` 2.1.0 karena paket itu belum
bisa dikompilasi di Flutter 3.47. Membuat ulang kelas ikon:
`python tool/generate_app_icons.py <pub-cache>/phosphor_flutter-2.1.0/lib/src`.
