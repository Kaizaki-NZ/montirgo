"""Membuat lib/core/app_icons.dart dari kode ikon phosphor_flutter 2.1.0 (MIT).

Kenapa: phosphor_flutter 2.1.0 tidak bisa dikompilasi di Flutter 3.47
(IconData sekarang kelas final). Font-nya tetap dipakai, dibundel di
assets/fonts/phosphor/, dan ikonnya dibuat sebagai IconData biasa.

Pemakaian: python tool/generate_app_icons.py <folder lib/src phosphor_flutter>
"""
import re
import sys
from pathlib import Path

src = Path(sys.argv[1])
pola = re.compile(r"static const (\w+) =\s*PhosphorFlatIconData\((0x[0-9a-f]+), '(\w+)'\);")


def baca(nama_file):
    return pola.findall((src / nama_file).read_text(encoding="utf-8"))


def kelas(nama, keluarga, ikon, dok):
    baris = [f"/// {dok}", f"abstract final class {nama} {{"]
    for nama_ikon, kode, _ in ikon:
        baris.append(f"  static const IconData {nama_ikon} = IconData({kode}, fontFamily: '{keluarga}');")
    baris.append("}")
    return "\n".join(baris)


regular = baca("phosphor_icons_regular.dart")
fill = baca("phosphor_icons_fill.dart")

isi = "\n".join([
    "// GENERATED oleh tool/generate_app_icons.py. Jangan diedit manual.",
    "// Ikon: Phosphor Icons (MIT, lihat assets/fonts/phosphor/LICENSE).",
    "// ignore_for_file: constant_identifier_names",
    "",
    "import 'package:flutter/widgets.dart';",
    "",
    kelas("AppIcons", "PhosphorRegular", regular,
          "Ikon Phosphor varian regular (default di seluruh aplikasi)."),
    "",
    kelas("AppIconsFill", "PhosphorFill", fill,
          "Ikon Phosphor varian fill: hanya tab aktif di navigasi bawah."),
    "",
])
out = Path("lib/core/app_icons.dart")
out.write_text(isi, encoding="utf-8")
print(f"{len(regular)} regular, {len(fill)} fill -> {out}")
