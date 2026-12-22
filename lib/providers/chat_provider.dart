import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../core/uuid.dart';
import '../models/order.dart';
import '../models/pesan.dart';
import '../services/chat_service.dart';
import '../services/order_service.dart';

/// Layar Chat (13): percakapan satu order dengan satu mitra.
class ChatProvider extends ChangeNotifier {
  ChatProvider({
    required this._chat,
    required OrderService pesanan,
    required Order order,
    required this.saya,
  }) : _pesanan = pesanan,
       _order = order,
       _partnerId = order.partnerId {
    _subOrder = pesanan.pantau(order.id).listen((o) {
      _order = o.lengkapiDari(_order);
      notifyListeners();
    }, onError: (_) {});
    // Pesanan dari layar Mencari belum membawa nama & HP mitra.
    if (order.relasi.namaMitra == null) _lengkapiOrder();
    _dengarkan();
  }

  final ChatService _chat;
  final OrderService _pesanan;

  /// Id pengguna yang membuka layar ini.
  final String saya;

  /// Percakapan tetap milik mitra ini walau order berpindah ke mitra lain.
  final String? _partnerId;

  late final StreamSubscription<Order> _subOrder;
  StreamSubscription<List<Pesan>>? _subPesan;
  Order _order;
  List<Pesan> _server = const [];
  final _lokal = <String, Pesan>{}; // belum terlihat di data server
  bool _memuat = true;
  bool _terlihat = true;
  bool _dibuang = false;
  String? _galat;

  Order get order => _order;
  bool get memuat => _memuat;

  /// Percakapan gagal dimuat atau realtime terputus.
  String? get galat => _galat;

  bool get sayaPelanggan => saya == _order.customerId;

  /// Chat dibuka selama order ditangani mitra percakapan ini.
  bool get bisaKirim => _order.bisaChat && _order.partnerId == _partnerId;

  /// Pesan percakapan ini, terlama dulu.
  List<Pesan> get pesan {
    final id = {for (final p in _server) p.id};
    return [
      for (final p in _server)
        if (p.partnerId == _partnerId) p,
      for (final p in _lokal.values)
        if (!id.contains(p.id)) p,
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  void _dengarkan() {
    _subPesan?.cancel();
    _subPesan = _chat
        .pantau(_order.id)
        .listen(
          (daftar) {
            _server = daftar;
            for (final p in daftar) {
              _lokal.remove(p.id);
            }
            _memuat = false;
            _galat = null;
            notifyListeners();
            _tandaiDibaca();
          },
          onError: (Object e) {
            _memuat = false;
            _galat =
                'Pesan baru belum bisa dimuat. Periksa koneksi internetmu.';
            notifyListeners();
          },
        );
  }

  void cobaLagi() {
    _memuat = _server.isEmpty;
    _galat = null;
    notifyListeners();
    _dengarkan();
  }

  Future<void> _lengkapiOrder() async {
    try {
      final o = await _pesanan.ambil(_order.id);
      if (_dibuang || o.partnerId != _partnerId) return;
      _order = o;
      notifyListeners();
    } catch (_) {}
  }

  /// Aplikasi ke latar atau kembali: pesan yang masuk selagi layar tidak
  /// dilihat jangan langsung ditandai dibaca.
  void aturTerlihat(bool terlihat) {
    if (terlihat == _terlihat) return;
    _terlihat = terlihat;
    if (terlihat) _dengarkan(); // muat ulang yang terlewat
  }

  Future<void> _tandaiDibaca() async {
    final adaBaru = pesan.any((p) => p.senderId != saya && !p.dibaca);
    if (!adaBaru || !_terlihat) return;
    try {
      await _chat.tandaiDibaca(_order.id);
    } catch (_) {} // dicoba lagi saat ada pesan berikutnya
  }

  Future<void> kirimTeks(String teks) async {
    final isi = teks.trim();
    if (isi.isEmpty) return;
    await _kirim(_baru(isi: isi));
  }

  Future<void> kirimFoto(Uint8List foto) => _kirim(_baru(foto: foto));

  Future<void> kirimUlang(Pesan p) =>
      _kirim(p.salin(status: StatusKirim.mengirim));

  Pesan _baru({String? isi, Uint8List? foto}) => Pesan(
    id: uuidV4(),
    orderId: _order.id,
    partnerId: _partnerId ?? '',
    senderId: saya,
    isi: isi,
    fotoLokal: foto,
    createdAt: clock.now(),
    status: StatusKirim.mengirim,
  );

  /// Pesan langsung tampil sebagai "Mengirim…", lalu diganti versi server.
  Future<void> _kirim(Pesan p) async {
    var kirim = p;
    _lokal[p.id] = kirim;
    notifyListeners();
    try {
      final foto = p.fotoLokal;
      if (foto != null && p.pathFoto == null) {
        final path = await _chat.unggahFoto(p.orderId, p.id, foto);
        kirim = p.salin(pathFoto: path);
      }
      final terkirim = await _chat.kirim(
        id: p.id,
        orderId: p.orderId,
        isi: p.isi,
        pathFoto: kirim.pathFoto,
      );
      if (!_server.any((s) => s.id == p.id)) _lokal[p.id] = terkirim;
    } catch (_) {
      _lokal[p.id] = kirim.salin(status: StatusKirim.gagal);
    }
    if (!_dibuang) notifyListeners();
  }

  @override
  void dispose() {
    _dibuang = true;
    _subOrder.cancel();
    _subPesan?.cancel();
    super.dispose();
  }
}
