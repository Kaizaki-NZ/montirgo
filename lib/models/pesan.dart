import 'dart:typed_data';

/// Keadaan pesan di HP pengirim.
enum StatusKirim { mengirim, gagal, terkirim }

/// Satu pesan chat pada sebuah order (tabel messages).
class Pesan {
  const Pesan({
    required this.id,
    required this.orderId,
    required this.partnerId,
    required this.senderId,
    required this.createdAt,
    this.isi,
    this.pathFoto,
    this.dibaca = false,
    this.namaPengirim,
    this.status = StatusKirim.terkirim,
    this.fotoLokal,
  });

  factory Pesan.fromMap(Map<String, dynamic> m) => Pesan(
    id: m['id'] as String,
    orderId: m['order_id'] as String,
    partnerId: m['partner_id'] as String,
    senderId: m['sender_id'] as String,
    isi: m['body'] as String?,
    pathFoto: m['photo_path'] as String?,
    createdAt: DateTime.parse(m['created_at'] as String),
    dibaca: m['read_at'] != null,
    namaPengirim: (m['pengirim'] as Map?)?['full_name'] as String?,
  );

  final String id;
  final String orderId;

  /// Mitra percakapan ini. Bila order berpindah ke mitra lain, percakapan
  /// dengan mitra lama terpisah.
  final String partnerId;
  final String senderId;
  final String? isi;
  final String? pathFoto;
  final DateTime createdAt;
  final bool dibaca;

  /// Hanya ada pada daftar belum dibaca (untuk notifikasi).
  final String? namaPengirim;

  final StatusKirim status;

  /// Foto yang baru diambil, ditampilkan selama pesan masih dikirim.
  final Uint8List? fotoLokal;

  bool get adaFoto => pathFoto != null || fotoLokal != null;

  /// Satu baris untuk notifikasi.
  String get ringkas => isi ?? 'Mengirim foto';

  Pesan salin({StatusKirim? status, String? pathFoto}) => Pesan(
    id: id,
    orderId: orderId,
    partnerId: partnerId,
    senderId: senderId,
    isi: isi,
    pathFoto: pathFoto ?? this.pathFoto,
    createdAt: createdAt,
    dibaca: dibaca,
    namaPengirim: namaPengirim,
    status: status ?? this.status,
    fotoLokal: fotoLokal,
  );
}
