import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/order.dart';
import '../../models/service_package.dart';
import '../../providers/mitra_provider.dart';
import '../../services/order_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/chip_layanan.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/segera_hadir.dart';
import '../../widgets/status_chip.dart';
import 'order_aktif_mitra_screen.dart';

/// Tab Order mitra: order yang sedang ditangani dan riwayatnya.
class OrderMitraScreen extends StatefulWidget {
  const OrderMitraScreen({super.key});

  @override
  State<OrderMitraScreen> createState() => _OrderMitraScreenState();
}

class _OrderMitraScreenState extends State<OrderMitraScreen> {
  late Future<List<Order>> _daftar;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  void _muat() {
    final id = context.read<MitraProvider>().profil.id;
    _daftar = context.read<OrderService>().daftarMitra(id);
  }

  Future<void> _segarkan() async {
    setState(_muat);
    await _daftar.catchError((_) => <Order>[]);
  }

  Future<void> _buka(Order o) async {
    if (!o.status.ditangani) return;
    final mitra = context.read<MitraProvider>();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OrderAktifMitraScreen(
          order: o,
          partnerId: mitra.profil.id,
          posisiAwal: mitra.posisi,
        ),
      ),
    );
    await mitra.segarkanAktif();
    await _segarkan();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Order')),
      body: RefreshIndicator(
        onRefresh: _segarkan,
        child: FutureBuilder<List<Order>>(
          future: _daftar,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return ListView(
                padding: const EdgeInsets.all(AppSpace.pageMargin),
                children: [
                  const ErrorBanner(
                    pesan:
                        'Riwayat order belum bisa dimuat. Tarik ke bawah '
                        'untuk mencoba lagi.',
                  ),
                ],
              );
            }
            final daftar = snap.data!;
            if (daftar.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 80),
                  SegeraHadir(
                    icon: AppIcons.clipboardText,
                    judul: 'Belum ada order',
                    isi:
                        'Nyalakan Siap Terima Order di Beranda. Order yang '
                        'kamu terima muncul di sini.',
                  ),
                ],
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(AppSpace.pageMargin),
              itemCount: daftar.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
              itemBuilder: (context, i) {
                final o = daftar[i];
                final selesai = o.status == OrderStatus.completed;
                return AppCard(
                  isActive: o.status.ditangani,
                  onTap: o.status.ditangani ? () => _buka(o) : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ChipLayanan(o.serviceType),
                          const Spacer(),
                          StatusChip(
                            label: o.labelStatus,
                            tone: selesai
                                ? ChipTone.success
                                : o.status == OrderStatus.cancelled
                                ? ChipTone.danger
                                : ChipTone.brand,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.xs),
                      Text(o.judul, style: text.titleSmall),
                      Text(
                        [
                          o.relasi.namaPelanggan,
                          o.serviceType == ServiceType.routine &&
                                  o.scheduledAt != null
                              ? formatJadwal(o.scheduledAt!)
                              : formatTanggal(o.createdAt),
                        ].whereType<String>().join(' • '),
                        style: text.bodyMedium?.copyWith(
                          color: p.textSecondary,
                        ),
                      ),
                      if (selesai && o.partnerEarning != null)
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            '+${formatRupiah(o.partnerEarning!)}',
                            style: text.titleMedium?.copyWith(
                              color: p.success,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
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
