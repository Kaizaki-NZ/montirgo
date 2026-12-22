import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/uuid.dart';
import '../models/pesan.dart';

/// Chat per order (tabel messages). Aplikasi hanya membaca tabelnya; mengirim
/// dan menandai dibaca lewat RPC supaya aturannya dijaga database.
class ChatService {
  ChatService(this._client);

  final SupabaseClient _client;

  static const _bucketFoto = 'order-photos';

  /// Semua pesan pada order ini, realtime.
  Stream<List<Pesan>> pantau(String orderId) => _client
      .from('messages')
      .stream(primaryKey: ['id'])
      .eq('order_id', orderId)
      .map((baris) => baris.map(Pesan.fromMap).toList());

  /// RPC send_message. [id] dibuat aplikasi: kirim ulang dengan id yang sama
  /// tidak membuat pesan ganda.
  Future<Pesan> kirim({
    required String id,
    required String orderId,
    String? isi,
    String? pathFoto,
  }) async {
    final baris = await _client.rpc(
      'send_message',
      params: {
        'p_id': id,
        'p_order_id': orderId,
        'p_body': isi,
        'p_photo_path': pathFoto,
      },
    );
    return Pesan.fromMap(Map<String, dynamic>.from(baris as Map));
  }

  /// Mengunggah foto chat ke folder order, mengembalikan path-nya.
  Future<String> unggahFoto(String orderId, String id, Uint8List foto) async {
    final path = '$orderId/chat-$id.jpg';
    try {
      await _client.storage
          .from(_bucketFoto)
          .uploadBinary(
            path,
            foto,
            fileOptions: const FileOptions(contentType: 'image/jpeg'),
          );
    } on StorageException catch (e) {
      // Sudah terunggah pada percobaan sebelumnya yang jawabannya terputus.
      if (e.statusCode != '409') rethrow;
    }
    return path;
  }

  Future<void> tandaiDibaca(String orderId) =>
      _client.rpc('mark_messages_read', params: {'p_order_id': orderId});

  /// Pesan dari lawan bicara yang belum dibuka, di semua order, terlama dulu.
  Future<List<Pesan>> belumDibaca(String userId) async {
    final baris = await _client
        .from('messages')
        .select('*, pengirim:profiles!messages_sender_id_fkey(full_name)')
        .isFilter('read_at', null)
        .neq('sender_id', userId)
        .order('created_at', ascending: false)
        .limit(100);
    return baris.map(Pesan.fromMap).toList().reversed.toList();
  }

  /// Memberi tahu setiap kali ada pesan baru atau pesan dibaca. RLS menyaring
  /// supaya hanya percakapan sendiri yang sampai.
  Stream<void> perubahan() {
    late final StreamController<void> aliran;
    RealtimeChannel? kanal;
    aliran = StreamController<void>(
      onListen: () {
        kanal = _client
            .channel('messages-${uuidV4()}')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'messages',
              callback: (_) => aliran.add(null),
            )
            .subscribe();
      },
      onCancel: () async {
        final k = kanal;
        if (k != null) await _client.removeChannel(k);
      },
    );
    return aliran.stream;
  }
}
