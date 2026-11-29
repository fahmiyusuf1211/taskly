// Bantuan masuk untuk skrip di tool/.
//
// Sejak Taskly multi-user, semua endpoint data butuh token sesi. Skrip
// seed/verify perlu akun untuk dipakai.
//
//   dart run tool/seed.dart
//   TASKLY_EMAIL=aku@kampus.test TASKLY_PASSWORD=rahasia123 dart run tool/seed.dart
//
// Kalau akun tidak ada, satu akan dibuat otomatis (nama = bagian depan email).
// Pendaftaran sekaligus menyalin katalog mata kuliah bawaan.
//
// Kata sandi default sengaja hanya berlaku di skrip uji, bukan di aplikasi.
import 'dart:io';

import 'package:taskly/core/config.dart';
import 'package:taskly/models/pengguna_model.dart';
import 'package:taskly/services/api_exception.dart';
import 'package:taskly/services/api_service.dart';

const _emailDefault = 'seed-tool@uji.test';
const _passwordDefault = 'seed-tool-123';

/// Masuk (atau mendaftar kalau belum ada), lalu mengisi [ApiConfig.token].
///
/// Mengembalikan pengguna yang dipakai, supaya pemanggil bisa menampilkan
/// namanya di log.
Future<PenggunaModel> masukUntukSkrip(ApiService api) async {
  final email = Platform.environment['TASKLY_EMAIL'] ?? _emailDefault;
  final password = Platform.environment['TASKLY_PASSWORD'] ?? _passwordDefault;

  try {
    final sesi = await api.masuk(email: email, password: password);
    ApiConfig.token = sesi.token;
    print('Masuk sebagai $email (${sesi.pengguna.nama})');
    return sesi.pengguna;
  } on ApiException catch (e) {
    // 400 dari /login berarti pasangan email+sandi tidak cocok; untuk skrip ini
    // penyebab paling mungkin akunnya memang belum ada.
    if (e.statusCode != 400) rethrow;

    try {
      final nama = email.contains('@') ? email.split('@').first : email;
      final sesi = await api.daftar(email: email, nama: nama, password: password);
      ApiConfig.token = sesi.token;
      print('Akun baru dibuat: $email (${sesi.pengguna.nama})');
      return sesi.pengguna;
    } on ApiException catch (daftarErr) {
      print('');
      print('Tidak bisa masuk maupun mendaftar sebagai "$email":');
      print('  ${daftarErr.message}');
      print('');
      print('Kalau akunnya sudah ada dengan kata sandi lain, tentukan lewat:');
      print('  TASKLY_EMAIL=... TASKLY_PASSWORD=... dart run tool/seed.dart');
      exit(1);
    }
  }
}
