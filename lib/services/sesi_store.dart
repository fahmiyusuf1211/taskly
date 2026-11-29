import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';
import '../models/pengguna_model.dart';

/// Menyimpan sesi (token + pemiliknya) di perangkat.
///
/// Tanpa ini, aplikasi akan meminta masuk lagi setiap kali dibuka — dan waktu
/// demo itu mengganggu. Isinya disimpan sebagai satu string JSON supaya
/// token dan pengguna tidak pernah terpisah.
///
/// Ini cara paling sederhana yang bekerja (satu key, satu tulis, satu baca).
/// Yang TIDAK dilakukan: enkripsi. Untuk aplikasi ini token disimpan apa
/// adanya di penyimpanan aplikasi, sama seperti kebanyakan aplikasi Flutter.
/// Kalau nanti butuh lebih aman, ganti ke flutter_secure_storage — tapi itu
/// menambah dependency native (Android keystore), dan belum perlu sekarang.
class SesiTersimpan {
  const SesiTersimpan({required this.token, required this.pengguna});

  final String token;
  final PenggunaModel pengguna;
}

class SesiStore {
  const SesiStore._();

  static const _key = 'taskly.sesi';

  /// Membaca sesi tersimpan, lalu langsung mengisi [ApiConfig.token] supaya
  /// permintaan berikutnya sudah membawa header Authorization.
  ///
  /// Mengembalikan null kalau belum pernah masuk, atau isinya rusak.
  static Future<SesiTersimpan?> muat() async {
    final prefs = await SharedPreferences.getInstance();
    final mentah = prefs.getString(_key);
    if (mentah == null) return null;

    try {
      final json = jsonDecode(mentah) as Map<String, dynamic>;
      final sesi = SesiTersimpan(
        token: json['token'] as String,
        pengguna: PenggunaModel.fromJson(json['pengguna'] as Map<String, dynamic>),
      );
      ApiConfig.token = sesi.token;
      return sesi;
    } catch (_) {
      // Isi yang tidak bisa dibaca (mis. sisa versi lama) langsung dibuang,
      // supaya aplikasi tidak macet di keadaan yang tidak bisa dipulihkan.
      await prefs.remove(_key);
      return null;
    }
  }

  static Future<void> simpan({required String token, required PenggunaModel pengguna}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({'token': token, 'pengguna': pengguna.toJson()}),
    );
    ApiConfig.token = token;
  }

  static Future<void> hapus() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    ApiConfig.token = null;
  }
}
