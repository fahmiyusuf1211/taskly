import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

import '../core/config.dart';

/// Pembungkus tipis Google Sign-In.
///
/// Yang diambil dari Google hanya idToken; sisanya (membuat akun, menerbitkan
/// sesi) tetap urusan server Taskly, sama seperti login email+sandi. Jadi tidak
/// ada Firebase, tidak ada SDK backend tambahan.
///
/// Android mewajibkan `serverClientId` berisi client ID OAuth tipe **Web
/// application** — tanpa itu Google tidak mengembalikan idToken sama sekali.
/// Web kebalikannya: `serverClientId` ditolak plugin, yang dipakai `clientId`.
/// Untungnya keduanya berisi nilai yang sama.
class GoogleAuth {
  GoogleAuth._();

  static final GoogleSignIn _signIn = GoogleSignIn.instance;

  /// `initialize` hanya boleh dipanggil sekali seumur proses, jadi hasilnya
  /// diingat dan pemanggilan berikutnya menunggu future yang sama.
  static Future<void>? _siap;

  static Future<void> _pastikanSiap() => _siap ??= kIsWeb
      // Di browser, Google Identity Services memakai client ID ini langsung;
      // origin-nya harus terdaftar di Authorized JavaScript origins.
      ? _signIn.initialize(clientId: ApiConfig.googleClientId)
      : _signIn.initialize(serverClientId: ApiConfig.googleClientId);

  /// Menyiapkan plugin tanpa membuka pemilih akun.
  ///
  /// Di web tombolnya digambar Google sendiri (lihat `google_web_impl.dart`),
  /// dan `renderButton` baru bekerja setelah `initialize` selesai — jadi layar
  /// masuk perlu menunggu future ini dulu.
  static Future<void> siapkan() => _pastikanSiap();


  /// Membuka pemilih akun dan mengembalikan idToken.
  ///
  /// Null berarti pengguna menutup dialognya sendiri — bukan kegagalan.
  /// Kegagalan sungguhan dilempar sebagai [GoogleAuthException] berpesan
  /// bahasa Indonesia, siap ditampilkan apa adanya.
  static Future<String?> ambilIdToken() async {
    if (kIsWeb) {
      // Plugin web tidak punya pemilih akun bawaan; lihat google_web_impl.dart.
      throw const GoogleAuthException(
        'Di browser, masuk lewat tombol Google yang disediakan.',
      );
    }

    await _pastikanSiap();

    final GoogleSignInAccount akun;
    try {
      akun = await _signIn.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      // Penyebab tersering: SHA-1 build ini belum terdaftar di client ID
      // Android, atau package name-nya beda.
      throw GoogleAuthException(
        'Google menolak permintaan masuk (${e.code.name}). Pastikan SHA-1 '
        'aplikasi ini sudah terdaftar di Google Cloud Console.',
      );
    }

    final token = akun.authentication.idToken;
    if (token == null || token.isEmpty) {
      throw const GoogleAuthException(
        'Google tidak memberi idToken. Periksa serverClientId — harus client '
        'ID tipe Web application.',
      );
    }
    return token;
  }

  /// Melepas akun Google terakhir supaya pemilih akun muncul lagi. Dipanggil
  /// saat keluar, supaya login berikutnya tidak langsung memakai akun lama.
  static Future<void> keluar() async {
    if (_siap == null) return;
    try {
      await _signIn.signOut();
    } catch (_) {
      // Tidak penting: sesi Taskly sudah dihapus di sisi kita.
    }
  }
}

class GoogleAuthException implements Exception {
  const GoogleAuthException(this.message);
  final String message;

  @override
  String toString() => message;
}
