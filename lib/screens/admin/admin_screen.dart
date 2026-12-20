import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/pesan_error.dart';
import '../../core/theme.dart';
import '../../models/profile.dart';
import '../../services/profile_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/konfirmasi_keluar.dart';
import '../../widgets/segera_hadir.dart';
import '../../widgets/status_chip.dart';

/// Layar 37 Verifikasi Mitra (versi M2): daftar mitra yang menunggu verifikasi.
/// Detail dokumen dan tombol Setujui/Revisi/Tolak dibangun di M6.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late Future<List<Profile>> _daftar = _muat();

  Future<List<Profile>> _muat() => context.read<ProfileService>().mitraMenungguVerifikasi();

  Future<void> _segarkan() async {
    setState(() => _daftar = _muat());
    await _daftar.catchError((_) => <Profile>[]);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verifikasi Mitra'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(AppIcons.signOut),
            onPressed: () => konfirmasiKeluar(context),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _segarkan,
        child: FutureBuilder<List<Profile>>(
          future: _daftar,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return ListView(
                padding: const EdgeInsets.all(AppSpace.pageMargin),
                children: [
                  ErrorBanner(pesan: pesanError(snap.error!)),
                  const SizedBox(height: AppSpace.md),
                  OutlinedButton(onPressed: _segarkan, child: const Text('Coba Lagi')),
                ],
              );
            }
            final daftar = snap.data!;
            if (daftar.isEmpty) {
              // ListView supaya tetap bisa ditarik untuk menyegarkan.
              return ListView(
                children: const [
                  SizedBox(height: 120),
                  SegeraHadir(
                    icon: AppIcons.sealCheck,
                    judul: 'Tidak ada pengajuan',
                    isi: 'Semua pengajuan mitra sudah ditinjau.',
                  ),
                ],
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(AppSpace.pageMargin),
              itemCount: daftar.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Text('${daftar.length} menunggu verifikasi', style: text.labelMedium);
                }
                final mitra = daftar[i - 1];
                return AppCard(
                  onTap: () => tampilkanSegeraHadir(context, 'Detail verifikasi'),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(mitra.fullName, style: text.titleMedium),
                            if (mitra.phone != null) Text(mitra.phone!, style: text.bodySmall),
                          ],
                        ),
                      ),
                      StatusChip(label: mitra.partnerType?.label ?? 'Mitra', tone: ChipTone.navy),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
