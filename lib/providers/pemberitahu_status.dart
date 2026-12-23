import 'package:flutter/services.dart';

import '../core/format.dart';
import '../core/teks_bayar.dart';
import '../models/order.dart';
import '../models/service_package.dart';
import '../services/notification_service.dart';

/// Getar + notifikasi lokal saat status pesanan pelanggan berubah. Dipakai
/// bersama oleh Beranda (PesananAktifProvider) dan layar Lacak: keduanya bisa
/// menerima perubahan yang sama, tetapi pelanggan cukup diberi tahu sekali.
class PemberitahuStatus {
  PemberitahuStatus(this._notifikasi);

  final NotificationService _notifikasi;
  final _terakhir = <String, (OrderStatus, bool, bool)>{};

  /// Mencatat status yang sudah diketahui pelanggan (mis. ia sendiri yang
  /// membatalkan), tanpa notifikasi.
  void catat(Order o) => _terakhir[o.id] = (
    o.status,
    o.menungguJawabanDerek,
    o.menungguJawabanHarga,
  );

  void beriTahu(Order o) {
    final lama = _terakhir[o.id];
    catat(o);
    final saranBaru = o.menungguJawabanDerek && lama?.$2 != true;
    final hargaBaru = o.menungguJawabanHarga && lama?.$3 != true;
    if (lama?.$1 == o.status && !saranBaru && !hargaBaru) return;
    HapticFeedback.mediumImpact();
    _notifikasi.tampilkan(
      id: o.id.hashCode,
      judul: o.menungguJawabanDerek
          ? 'Montir menyarankan derek'
          : o.menungguJawabanHarga
          ? '${o.sebutanMitra} mengajukan harga baru'
          : o.labelStatus,
      isi: _isi(o),
    );
  }

  static String _isi(Order o) {
    final servis = o.serviceType == ServiceType.routine;
    final jadwal = o.scheduledAt;
    final mitra = o.sebutanMitra;
    return switch (o.status) {
      OrderStatus.accepted when servis =>
        'Mitra menerima pesananmu'
            '${jadwal == null ? '' : ' untuk ${formatJadwal(jadwal)}'}.',
      OrderStatus.accepted =>
        '$mitra menerima pesananmu dan bersiap berangkat.',
      OrderStatus.onTheWay => '$mitra sedang menuju lokasimu.',
      OrderStatus.inProgress when o.menungguJawabanHarga =>
        '${formatRupiah(o.ajuanHarga!.harga)}, di atas estimasi '
            '${formatRupiah(o.estimatedPrice ?? 0)}. Lihat alasannya, lalu '
            'setujui atau tolak.',
      OrderStatus.inProgress when o.derek =>
        'Kendaraanmu sudah dimuat dan sedang diantar.',
      OrderStatus.inProgress when o.menungguJawabanDerek =>
        'Kendaraanmu perlu dibawa ke bengkel. Lihat biayanya, lalu setujui '
            'atau tolak.',
      OrderStatus.inProgress => 'Montir sudah sampai dan mulai mengerjakan.',
      OrderStatus.completed when o.kekurangan > 0 =>
        'Pekerjaan selesai. Ada kekurangan ${formatRupiah(o.kekurangan)} '
            'yang perlu dibayar.',
      OrderStatus.completed when o.derekDisetujui =>
        'Pengecekan montir selesai dengan biaya '
            '${formatRupiah(o.finalPrice ?? o.biayaCek)}.',
      OrderStatus.completed when o.perluBayar =>
        'Pekerjaan selesai. Cek hasil dan bayar.',
      OrderStatus.completed => 'Pekerjaan selesai. Cek hasil dan beri ulasan.',
      OrderStatus.searching =>
        '$mitra membatalkan. Kami carikan ${mitra.toLowerCase()} lain untukmu.',
      OrderStatus.cancelled
          when o.cancelReason == CancelReason.partnerDeclined =>
        'Mitra tidak bisa mengerjakan. Pilih mitra lain untuk jadwalmu.',
      OrderStatus.cancelled when o.cancelReason == CancelReason.noPartner =>
        'Belum ada jawaban sampai batas waktu. ${o.kalimatBatal}',
      OrderStatus.cancelled => 'Pesanan dibatalkan.',
    };
  }
}
