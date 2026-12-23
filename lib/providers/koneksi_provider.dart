import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// Mencoba menyambung ke server aplikasi. Lebih jujur daripada status WiFi:
/// WiFi yang tersambung tanpa internet tetap dianggap putus.
Future<bool> cekServer(Uri server) async {
  try {
    final soket = await Socket.connect(
      server.host,
      server.port,
      timeout: const Duration(seconds: 5),
    );
    soket.destroy();
    return true;
  } catch (_) {
    return false;
  }
}

/// Status internet untuk banner "Tidak ada koneksi internet". Diperiksa
/// berkala selama aplikasi terlihat.
class KoneksiProvider extends ChangeNotifier {
  /// [_cek] null = tidak diperiksa (tes), selalu dianggap tersambung.
  KoneksiProvider(this._cek) {
    if (_cek == null) return;
    _siklus = AppLifecycleListener(
      onShow: periksa,
      onHide: () => _berikut?.cancel(),
    );
    periksa();
  }

  final Future<bool> Function()? _cek;
  AppLifecycleListener? _siklus;
  Timer? _berikut;
  bool _tersambung = true;
  bool _memeriksa = false;
  bool _dibuang = false;
  int _gagalBeruntun = 0;
  int _kaliPulih = 0;

  bool get tersambung => _tersambung;

  /// Naik setiap kali internet kembali; dipakai [SaatPulih].
  int get kaliPulih => _kaliPulih;

  Future<void> periksa() async {
    final cek = _cek;
    if (cek == null || _memeriksa) return;
    _memeriksa = true;
    _berikut?.cancel();
    final ok = await cek();
    _memeriksa = false;
    if (_dibuang) return;

    _gagalBeruntun = ok ? 0 : _gagalBeruntun + 1;
    // Satu kegagalan bisa sekadar sinyal tersendat; dua kali baru dianggap
    // putus supaya banner tidak berkedip.
    final kini = ok || (_tersambung && _gagalBeruntun < 2);
    if (kini != _tersambung) {
      _tersambung = kini;
      if (kini) _kaliPulih++;
      notifyListeners();
    }
    _berikut = Timer(Duration(seconds: ok ? 8 : 2), periksa);
  }

  @override
  void dispose() {
    _dibuang = true;
    _berikut?.cancel();
    _siklus?.dispose();
    super.dispose();
  }
}

/// Untuk layar yang datanya perlu dimuat ulang begitu internet kembali.
mixin SaatPulih<T extends StatefulWidget> on State<T> {
  KoneksiProvider? _koneksi;
  int _pulihTercatat = 0;

  /// Dipanggil saat internet kembali setelah sempat putus.
  void saatPulih();

  @override
  void initState() {
    super.initState();
    _koneksi = context.read<KoneksiProvider?>()?..addListener(_periksaPulih);
    _pulihTercatat = _koneksi?.kaliPulih ?? 0;
  }

  void _periksaPulih() {
    final kali = _koneksi!.kaliPulih;
    if (kali == _pulihTercatat) return;
    _pulihTercatat = kali;
    if (mounted) saatPulih();
  }

  @override
  void dispose() {
    _koneksi?.removeListener(_periksaPulih);
    super.dispose();
  }
}
