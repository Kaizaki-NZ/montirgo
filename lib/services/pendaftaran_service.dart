import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/uuid.dart';
import '../models/pengajuan_mitra.dart';
import '../models/profile.dart';

/// Pendaftaran mitra dan pemeriksaannya oleh admin. Tabelnya hanya dibaca
/// langsung; semua perubahan lewat RPC di database (schema.sql bagian 14).
class PendaftaranService {
  PendaftaranService(this._client);

  final SupabaseClient _client;

  static const _bucket = 'partner-docs';
  static const _kolom = '*, partner_documents(*)';

  // ---- Mitra ----

  /// Pengajuan milik [userId], atau null bila belum pernah mulai mengisi.
  Future<PengajuanMitra?> ambil(String userId) async {
    final baris = await _client
        .from('partner_applications')
        .select(_kolom)
        .eq('user_id', userId)
        .maybeSingle();
    if (baris == null) return null;
    final kuis = await _client
        .from('quiz_attempts')
        .select()
        .eq('user_id', userId)
        .order('started_at', ascending: false);
    return PengajuanMitra.fromMap(
      baris,
      kuis: kuis.map(HasilKuis.fromMap).toList(),
    );
  }

  /// Menyimpan isian. Pengajuan dibuat bila belum ada.
  Future<void> simpan(IsianPengajuan isian) =>
      _client.rpc('save_application', params: isian.keParams());

  /// Mengunggah satu foto lalu mencatatnya. Foto lama pada slot itu dihapus.
  Future<void> unggah(String userId, SlotFoto slot, Uint8List foto) async {
    final (jenis, urutan) = slot;
    final path = '$userId/${jenis.db}-${uuidV4()}.jpg';
    await _client.storage
        .from(_bucket)
        .uploadBinary(
          path,
          foto,
          fileOptions: const FileOptions(contentType: 'image/jpeg'),
        );
    final lama = await _client.rpc(
      'save_document',
      params: {'p_doc_type': jenis.db, 'p_slot': urutan, 'p_path': path},
    );
    if (lama is String) await _hapusFile([lama]);
  }

  Future<SesiKuis> mulaiKuis() async {
    final data = await _client.rpc('start_quiz');
    return SesiKuis.fromMap(Map<String, dynamic>.from(data as Map));
  }

  /// Menilai jawaban di server. Aman dikirim ulang bila koneksi putus.
  Future<HasilKuis> kirimKuis(String id, List<int?> jawaban) async {
    final data = await _client.rpc(
      'submit_quiz',
      params: {'p_attempt_id': id, 'p_answers': jawaban},
    );
    return HasilKuis.fromMap(Map<String, dynamic>.from(data as Map));
  }

  Future<void> kirimPengajuan() => _client.rpc('submit_application');

  Future<void> daftarUlang() => _client.rpc('restart_application');

  /// Alat demo: akun contoh mengulang pendaftaran dari awal.
  Future<void> ulangiDemo(PengajuanMitra pengajuan) async {
    await _client.rpc('demo_reset_application');
    await _hapusFile([for (final d in pengajuan.dokumen) d.path]);
  }

  /// Memberi tahu saat pengajuan [userId] berubah (keputusan admin).
  Stream<void> perubahan(String userId) {
    late final StreamController<void> aliran;
    RealtimeChannel? kanal;
    aliran = StreamController<void>(
      onListen: () {
        kanal = _client
            .channel('pengajuan-${uuidV4()}')
            .onPostgresChanges(
              event: PostgresChangeEvent.update,
              schema: 'public',
              table: 'partner_applications',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'user_id',
                value: userId,
              ),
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

  // ---- Admin ----

  /// Semua pengajuan yang pernah dikirim, yang menunggu paling lama dulu.
  Future<List<PengajuanMitra>> semuaPengajuan() async {
    final baris = await _client
        .from('partner_applications')
        .select('$_kolom, profil:profiles!partner_applications_user_id_fkey(*)')
        .not('submitted_at', 'is', null)
        .order('submitted_at', ascending: true);
    final kuis = await _client
        .from('quiz_attempts')
        .select()
        .order('started_at', ascending: false);
    return [
      for (final b in baris)
        PengajuanMitra.fromMap(
          b,
          kuis: [
            for (final k in kuis)
              if (k['user_id'] == b['user_id']) HasilKuis.fromMap(k),
          ],
          profil: Profile.fromMap(Map<String, dynamic>.from(b['profil'])),
        ),
    ];
  }

  /// Keputusan admin. [perluUlang] = foto yang harus diunggah ulang (revisi).
  Future<void> putuskan(
    String userId,
    VerificationStatus keputusan, {
    String? catatan,
    Set<String> perluUlang = const {},
  }) => _client.rpc(
    'review_application',
    params: {
      'p_user_id': userId,
      'p_decision': switch (keputusan) {
        VerificationStatus.needsRevision => 'needs_revision',
        _ => keputusan.name,
      },
      'p_note': catatan,
      'p_revise_doc_ids': [...perluUlang],
    },
  );

  /// Menghapus foto yang tidak diperlukan lagi (UU PDP). File dihapus dulu,
  /// baru catatannya: bila gagal di tengah, foto yang tersisa masih terlihat
  /// dan bisa dihapus lagi.
  Future<void> hapusFoto(List<DokumenMitra> dokumen) async {
    if (dokumen.isEmpty) return;
    await _client.storage.from(_bucket).remove([
      for (final d in dokumen) d.path,
    ]);
    await _client.from('partner_documents').delete().inFilter('id', [
      for (final d in dokumen) d.id,
    ]);
  }

  /// Isi foto, diunduh dengan sesi admin. Tanpa tautan publik atau signed URL
  /// yang bisa disebarkan.
  Future<Uint8List> unduhFoto(String path) =>
      _client.storage.from(_bucket).download(path);

  /// Pembersihan pelengkap: kegagalannya tidak membatalkan aksi utama.
  Future<void> _hapusFile(List<String> path) async {
    if (path.isEmpty) return;
    try {
      await _client.storage.from(_bucket).remove(path);
    } catch (_) {}
  }
}
