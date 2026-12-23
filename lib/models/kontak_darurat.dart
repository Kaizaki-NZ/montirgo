/// Satu kontak darurat pelanggan (tabel emergency_contacts).
class KontakDarurat {
  const KontakDarurat({required this.id, required this.nama, required this.hp});

  final String id;
  final String nama;

  /// Diawali 08 atau +628, tanpa spasi.
  final String hp;

  factory KontakDarurat.fromMap(Map<String, dynamic> map) => KontakDarurat(
    id: map['id'] as String,
    nama: map['name'] as String,
    hp: map['phone'] as String,
  );

  Map<String, dynamic> keMap() => {'name': nama, 'phone': hp};
}
