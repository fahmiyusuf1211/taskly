/// Pengguna yang sedang masuk.
///
/// Bentuknya mengikuti jawaban server pada bagian `user`:
///   { "id": "...", "email": "...", "nama": "..." }
///
/// `email` bisa berisi alamat surel atau nama pengguna biasa — pendaftaran
/// menerima keduanya, jadi di layar jangan ditulis "email" saja.
class PenggunaModel {
  PenggunaModel({required this.id, required this.email, required this.nama});

  final String id;

  /// Identitas yang dipakai untuk masuk. Bisa email, bisa nama pengguna.
  final String email;

  final String nama;

  factory PenggunaModel.fromJson(Map<String, dynamic> json) {
    return PenggunaModel(
      id: json['id'] as String,
      email: json['email'] as String,
      nama: json['nama'] as String,
    );
  }

  /// Dipakai untuk menyimpan sesi di perangkat dan membacanya kembali.
  Map<String, dynamic> toJson() => {'id': id, 'email': email, 'nama': nama};

  @override
  String toString() => 'PenggunaModel($id, $nama)';
}
