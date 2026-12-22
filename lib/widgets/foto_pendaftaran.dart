import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_icons.dart';
import '../core/colors.dart';
import '../core/theme.dart';
import '../models/pengajuan_mitra.dart';
import '../providers/pendaftaran_provider.dart';
import 'ambil_foto.dart';
import 'status_chip.dart';

/// Mengambil foto dari kamera/galeri lalu mengunggahnya ke [slot].
Future<void> gantiFotoPendaftaran(BuildContext context, SlotFoto slot) async {
  final daftar = context.read<PendaftaranProvider>();
  if (daftar.sedangMengunggah(slot)) return;
  final foto = await ambilFoto(context);
  if (foto == null) return;
  final galat = await daftar.unggah(slot, foto);
  if (galat == null || !context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text('${labelSlot(slot)}: $galat')));
}

/// Kartu satu dokumen (layar 29): ikon atau foto, nama, dan statusnya.
/// Mengetuk kartu mengambil atau mengganti foto.
class KartuDokumen extends StatelessWidget {
  const KartuDokumen({super.key, required this.slot, this.opsional = false});

  final SlotFoto slot;
  final bool opsional;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final daftar = context.watch<PendaftaranProvider>();
    final foto = daftar.pengajuan?.foto(slot);
    final gambar = foto == null ? null : daftar.pratinjau(slot);
    final memuat = daftar.sedangMengunggah(slot);
    final ada = foto != null && !foto.perluUlang;
    // Teks HP besar: chip pindah ke bawah nama supaya tidak terjepit.
    final teksBesar = MediaQuery.textScalerOf(context).scale(10) > 12;
    final Widget status = memuat
        ? const SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          )
        : ada
        ? const StatusChip(label: 'Terunggah', tone: ChipTone.success)
        : foto != null
        ? const StatusChip(label: 'Foto ulang', tone: ChipTone.danger)
        : StatusChip(
            label: opsional ? 'Opsional' : 'Belum',
            tone: ChipTone.navy,
          );
    final bentuk = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      side: BorderSide(
        color: ada
            ? p.success
            : foto != null
            ? p.danger
            : p.border,
      ),
    );

    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          color: p.surface,
          shape: bentuk,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: memuat ? null : () => gantiFotoPendaftaran(context, slot),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.sm),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: SizedBox.square(
                      dimension: 48,
                      child: gambar != null
                          ? Image(image: gambar, fit: BoxFit.cover)
                          : ColoredBox(
                              color: p.navyTint,
                              child: Icon(slot.$1.ikon, color: p.navy),
                            ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(labelSlot(slot), style: text.titleSmall),
                        Text(
                          ada
                              ? 'Ketuk untuk mengganti foto'
                              : slot.$1.keterangan,
                          style: text.bodySmall,
                        ),
                        if (teksBesar) ...[
                          const SizedBox(height: AppSpace.xxs),
                          status,
                        ],
                      ],
                    ),
                  ),
                  if (!teksBesar) ...[
                    const SizedBox(width: AppSpace.xs),
                    status,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kotak foto bukti kerja (layar 30), beberapa berjajar.
class KotakFoto extends StatelessWidget {
  const KotakFoto({super.key, required this.slot, required this.label});

  final SlotFoto slot;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final daftar = context.watch<PendaftaranProvider>();
    final foto = daftar.pengajuan?.foto(slot);
    final gambar = foto == null ? null : daftar.pratinjau(slot);
    final memuat = daftar.sedangMengunggah(slot);
    final ulang = foto?.perluUlang ?? false;
    final ada = foto != null && !ulang;

    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          color: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(
              color: ada
                  ? p.success
                  : ulang
                  ? p.danger
                  : p.border,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: memuat ? null : () => gantiFotoPendaftaran(context, slot),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 112),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (memuat)
                    const SizedBox.square(
                      dimension: 28,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  else if (gambar != null)
                    Image(
                      image: gambar,
                      height: 76,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    )
                  else
                    Icon(
                      ada ? AppIconsFill.checkCircle : AppIcons.cameraPlus,
                      size: 28,
                      color: ada
                          ? p.success
                          : ulang
                          ? p.danger
                          : p.navy,
                    ),
                  Padding(
                    padding: const EdgeInsets.all(AppSpace.xs),
                    child: Text(
                      memuat
                          ? 'Mengunggah…'
                          : ulang
                          ? '$label: foto ulang'
                          : ada
                          ? '$label terunggah'
                          : label,
                      textAlign: TextAlign.center,
                      style: text.labelSmall?.copyWith(
                        color: ada
                            ? p.success
                            : ulang
                            ? p.danger
                            : p.navy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
