import 'package:get/get.dart';

import '../core/config.dart';
import '../models/pengguna_model.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../services/google_auth.dart';
import '../services/notif_service.dart';
import '../services/sesi_store.dart';

/// Keadaan masuk/keluar aplikasi.
///
/// Pola `.obs` + `Obx` sama dengan [TugasController] yang sudah ada, supaya
/// layar tetap ditulis dengan cara yang sama.
///
/// Alur saat aplikasi dibuka:
///   muatSesi() membaca token tersimpan
///     -> ada  : tanya /api/auth/me untuk memastikan masih sah
///     -> tidak: pengguna diarahkan ke layar masuk
class AuthController extends GetxController {
  AuthController({ApiService? apiService}) : _api = apiService ?? ApiService();

  final ApiService _api;

  /// Pengguna yang sedang masuk, null berarti belum.
  final Rxn<PenggunaModel> pengguna = Rxn<PenggunaModel>();

  /// True selama proses masuk/keluar berjalan — dipakai layar untuk
  /// mematikan tombol dan menampilkan indikator.
  final RxBool sedangProses = false.obs;

  /// Pesan kegagalan yang siap ditampilkan, null kalau tidak ada.
  final RxnString pesanGagal = RxnString();

  bool get sudahMasuk => pengguna.value != null;

  /// Nama untuk disapa di beranda. Selalu ada isinya setelah masuk.
  String get nama => pengguna.value?.nama ?? '';

  /// Huruf pertama nama, untuk avatar bulat di beranda dan halaman profil.
  String get inisial {
    final n = nama.trim();
    return n.isEmpty ? '?' : n.substring(0, 1).toUpperCase();
  }

  @override
  void onClose() {
    _api.close();
    super.onClose();
  }

  /// Dipanggil sekali saat aplikasi dibuka (lihat main.dart).
  ///
  /// Sesi tersimpan dipakai hanya kalau servernya mengakuinya. Kalau tokennya
  /// sudah dicabut atau kedaluwarsa, sesinya dibuang dan pengguna diminta masuk
  /// lagi — bukan dibiarkan melihat layar yang isinya kosong karena setiap
  /// permintaan dijawab 401.
  Future<void> muatSesi() async {
    final tersimpan = await SesiStore.muat();
    if (tersimpan == null) return;

    try {
      // Server yang menentukan; data di perangkat cuma petunjuk awal.
      final terbaru = await _api.penggunaSaatIni();
      pengguna.value = terbaru;
      await SesiStore.simpan(token: tersimpan.token, pengguna: terbaru);
    } on ApiException catch (e) {
      // 401 = token tidak berlaku lagi. Selain itu (mis. server mati) sesi
      // dibiarkan: pengguna tetap masuk dan masalah jaringannya muncul di
      // layar data, bukan dipaksa masuk ulang hanya karena server belum siap.
      if (e.isUnauthorized) await SesiStore.hapus();
      pengguna.value = e.isUnauthorized ? null : tersimpan.pengguna;
    }
  }

  Future<bool> masuk({required String email, required String password}) =>
      _jalankan(() => _api.masuk(email: email, password: password));

  /// Masuk memakai akun Google.
  ///
  /// Bedanya dengan [masuk] hanya di asal kredensialnya: Google yang memilihkan
  /// akunnya, server tetap yang menerbitkan token sesi. Hasilnya digabung ke
  /// jalur yang sama lewat [_jalankan], jadi sesi tersimpan dan pesan gagal
  /// berperilaku persis seperti login biasa.
  ///
  /// Mengembalikan false tanpa pesan kalau pengguna menutup dialog pemilih
  /// akun — itu bukan kesalahan.
  Future<bool> masukGoogle() async {
    if (!ApiConfig.googleAktif) {
      pesanGagal.value = 'Login Google belum disiapkan di build ini.';
      return false;
    }

    sedangProses.value = true;
    pesanGagal.value = null;
    try {
      final idToken = await GoogleAuth.ambilIdToken();
      if (idToken == null) return false;
      return await _jalankan(() => _api.masukGoogle(idToken));
    } on GoogleAuthException catch (e) {
      pesanGagal.value = e.message;
      return false;
    } finally {
      sedangProses.value = false;
    }
  }

  /// Sama seperti [masukGoogle], tapi tokennya sudah dipegang pemanggil.
  ///
  /// Dipakai di web: di sana tombol Google digambar Google sendiri, jadi
  /// tokennya datang lewat aliran peristiwa dan tidak bisa di-await.
  Future<bool> masukGoogleDenganToken(String idToken) =>
      _jalankan(() => _api.masukGoogle(idToken));

  Future<bool> daftar({
    required String email,
    required String nama,
    required String password,
  }) =>
      _jalankan(() => _api.daftar(email: email, nama: nama, password: password));

  /// Masuk memakai akun demo satu klik.
  ///
  /// Kalau akunnya belum ada di server, ia didaftarkan dulu — supaya tombol ini
  /// selalu berhasil, termasuk pada database yang baru diisi.
  Future<bool> masukSebagaiDemo() async {
    if (await masuk(email: ApiConfig.emailAkunDemo, password: ApiConfig.sandiAkunDemo)) {
      return true;
    }

    // Kegagalan karena kredensial (400) berarti akunnya belum ada; sisanya
    // (mis. server mati) dibiarkan apa adanya dan pesannya sudah terisi.
    if (pesanGagal.value == null || !_pesanKredensialSalah) return false;

    return daftar(
      email: ApiConfig.emailAkunDemo,
      nama: 'Akun Demo',
      password: ApiConfig.sandiAkunDemo,
    );
  }

  Future<void> keluar() async {
    sedangProses.value = true;
    pesanGagal.value = null;
    try {
      // Kalau servernya tidak terjangkau, sesi lokal tetap dihapus — pengguna
      // memang ingin keluar, dan token yang tertinggal cuma membingungkan.
      await _api.keluar();
    } on ApiException {
      // diabaikan dengan sengaja
    } finally {
      await SesiStore.hapus();
      await NotifService.instance.batalkanSemua();
      // Akun Google juga dilepas, supaya login berikutnya menampilkan pemilih
      // akun lagi, bukan langsung memakai akun yang tadi.
      await GoogleAuth.keluar();
      pengguna.value = null;
      sedangProses.value = false;
    }
  }

  void bersihkanPesan() => pesanGagal.value = null;

  /// Dipanggil saat server menjawab 401 di layar mana pun.
  Future<void> sesiHabis() async {
    await SesiStore.hapus();
    await NotifService.instance.batalkanSemua();
    pengguna.value = null;
  }

  /// Mengubah nama tampilan lalu memperbarui sesi tersimpan.
  ///
  /// Tidak lewat [_jalankan] karena server tidak menerbitkan token baru di
  /// sini — hanya data pengguna yang berubah, token yang lama tetap dipakai.
  Future<bool> ubahNama(String nama) async {
    sedangProses.value = true;
    pesanGagal.value = null;

    try {
      final terbaru = await _api.ubahNama(nama);
      final token = ApiConfig.token;
      if (token != null) {
        await SesiStore.simpan(token: token, pengguna: terbaru);
      }
      pengguna.value = terbaru;
      return true;
    } on ApiException catch (e) {
      pesanGagal.value = e.message;
      return false;
    } catch (_) {
      pesanGagal.value = 'Terjadi kesalahan tak terduga. Coba lagi.';
      return false;
    } finally {
      sedangProses.value = false;
    }
  }

  bool _pesanKredensialSalah = false;

  /// Membungkus alur masuk/daftar: matikan tombol, simpan sesi kalau berhasil,
  /// dan simpan pesan kalau gagal.
  Future<bool> _jalankan(
    Future<({String token, PenggunaModel pengguna})> Function() aksi,
  ) async {
    sedangProses.value = true;
    pesanGagal.value = null;
    _pesanKredensialSalah = false;

    try {
      final sesi = await aksi();
      await SesiStore.simpan(token: sesi.token, pengguna: sesi.pengguna);
      pengguna.value = sesi.pengguna;
      return true;
    } on ApiException catch (e) {
      pesanGagal.value = e.message;
      // 400 dari login/daftar = identitas atau kata sandi tidak cocok.
      _pesanKredensialSalah = e.statusCode == 400;
      return false;
    } catch (_) {
      pesanGagal.value = 'Terjadi kesalahan tak terduga. Coba lagi.';
      return false;
    } finally {
      sedangProses.value = false;
    }
  }
}
