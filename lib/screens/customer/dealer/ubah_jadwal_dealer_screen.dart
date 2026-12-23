import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/format.dart';
import '../../../core/pesan_error.dart';
import '../../../core/theme.dart';
import '../../../models/dealer.dart';
import '../../../providers/dealer_provider.dart';
import '../../../services/dealer_service.dart';
import '../../../widgets/bar_bawah.dart';
import '../../../widgets/primary_button.dart';
import 'booking_dealer_screen.dart';
import 'pilih_jadwal_dealer.dart';

/// Ubah Jadwal dari tiket: hanya hari dan jam, isian lain tetap. Menutup
/// dengan booking yang sudah diperbarui.
class UbahJadwalDealerScreen extends StatefulWidget {
  const UbahJadwalDealerScreen({super.key, required this.booking});

  final BookingDealer booking;

  @override
  State<UbahJadwalDealerScreen> createState() => _UbahJadwalDealerScreenState();
}

class _UbahJadwalDealerScreenState extends State<UbahJadwalDealerScreen> {
  late final _jadwal = JadwalDealerProvider(
    context.read<DealerService>(),
    dealerId: widget.booking.dealer.id,
  );
  bool _menyimpan = false;
  String? _galat;

  @override
  void initState() {
    super.initState();
    final lama = keWib(widget.booking.jadwal);
    final tanggal = DateTime(lama.year, lama.month, lama.day);
    if (_jadwal.daftarTanggal.contains(tanggal)) _jadwal.pilihTanggal(tanggal);
  }

  @override
  void dispose() {
    _jadwal.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    final baru = _jadwal.jadwal;
    if (baru == null) return;
    final navigator = Navigator.of(context);
    setState(() {
      _menyimpan = true;
      _galat = null;
    });
    try {
      final hasil = await context.read<DealerService>().ubahJadwal(
        widget.booking.id,
        baru,
      );
      navigator.pop(hasil);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _menyimpan = false;
        _galat = pesanError(e);
      });
      await _jadwal.muatSlot();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _jadwal,
      builder: (context, _) {
        final siap = _jadwal.jadwal != null;
        return Scaffold(
          appBar: AppBar(title: const Text('Ubah Jadwal')),
          body: ListView(
            padding: const EdgeInsets.all(AppSpace.pageMargin),
            children: [
              KartuDealerDipilih(dealer: widget.booking.dealer),
              const SizedBox(height: AppSpace.md),
              Text(
                'Jadwal sekarang: '
                '${formatJadwal(keWib(widget.booking.jadwal))} WIB',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpace.md),
              PilihJadwalDealer(
                jadwal: _jadwal,
                pertama: true,
                jadwalLama: widget.booking.jadwal,
              ),
            ],
          ),
          bottomNavigationBar: BarBawah(
            galat: _galat,
            child: PrimaryButton(
              label: siap ? 'Simpan Jadwal' : 'Pilih Jadwal Baru',
              isLoading: _menyimpan,
              loadingLabel: 'Menyimpan…',
              onPressed: siap ? _simpan : null,
            ),
          ),
        );
      },
    );
  }
}
