/// Konfigurasi terpusat untuk koneksi ke REST API Taskly.
///
/// Base URL sengaja hanya ada di satu tempat ini, supaya saat pindah server
/// (atau ganti ke domain sendiri) tidak perlu menyisir seluruh kode.
///
/// Cara mengganti tanpa mengedit file:
///   flutter run --dart-define=API_BASE_URL=http://192.168.100.5:3000
///   flutter build web --dart-define=API_BASE_URL=https://taskly.example.com
class ApiConfig {
  const ApiConfig._();

  /// Alamat backend. Default menunjuk ke VM Lightsail tempat API berjalan.
  ///
  /// WAJIB https:// — server mengalihkan (301) semua permintaan http:// ke
  /// https://. Redirect itu tidak diikuti untuk POST/PUT/PATCH, sehingga
  /// respons yang diterima berupa HTML dan gagal di-parse sebagai JSON.
  ///
  /// Nilai diambil dari --dart-define kalau ada. Perhatikan: untuk web,
  /// nilai ini di-*bake* saat build, bukan dibaca saat runtime.
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://16.78.104.237',
  );

  /// Batas waktu satu request. 10 detik cukup longgar untuk koneksi
  /// seluler lambat, tapi tetap cepat gagal kalau server mati.
  static const Duration timeout = Duration(seconds: 10);

  /// Client ID OAuth tipe **Web application** dari Google Cloud Console.
  ///
  /// Android memakainya sebagai `serverClientId` — tanpa nilai ini Google tidak
  /// mengembalikan idToken sama sekali. Client ID tipe Android (yang berisi
  /// package name + SHA-1) tidak bisa dipakai untuk itu; ia hanya dipakai
  /// Google untuk mengenali aplikasi yang meminta.
  ///
  /// Server memeriksa klaim `aud` di idToken terhadap nilai yang sama
  /// (`GOOGLE_CLIENT_ID` di .env). Nilainya bukan rahasia — memang ikut
  /// tertanam di aplikasi.
  ///
  /// Bisa diganti saat build tanpa mengedit file:
  ///   flutter run --dart-define=GOOGLE_CLIENT_ID=...apps.googleusercontent.com
  static const String googleClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
    // Bukan rahasia: client ID memang ikut tertanam di aplikasi. Client ini
    // (project PEPMD, 17 Okt 2026) dipakai khusus sebagai audience idToken.
    defaultValue: '911806924400-nca2682nn49d039b1rlbq6qmrh9264nt.apps.googleusercontent.com',
  );

  static bool get googleAktif => googleClientId.isNotEmpty;

  /// Token sesi yang sedang dipakai, diisi setelah berhasil masuk.
  ///
  /// Disimpan di sini, bukan di dalam [ApiService], karena token berlaku untuk
  /// seluruh aplikasi: satu layar login, tapi semua layar lain ikut memakainya
  /// lewat header Authorization. `null` berarti belum masuk.
  ///
  /// Catatan: ini hanya penanda di memori. Yang menyimpannya ke penyimpanan
  /// perangkat (supaya tidak perlu masuk lagi setiap membuka aplikasi) adalah
  /// AuthController saat Fase 2 dikerjakan.
  static String? token;

  static bool get sudahMasuk => token != null;

  /// Akun demo untuk mencoba aplikasi tanpa mendaftar.
  ///
  /// Dipakai tombol "Masuk sebagai akun demo" di layar masuk, dan akun ini juga
  /// yang menjadi pemilik data lama hasil migrasi (lihat
  /// backend/db/migrate-multiuser.sql).
  ///
  /// Kalau akunnya belum ada di server, tombol itu yang mendaftarkannya
  /// sekalian — jadi selalu bisa dipakai, termasuk pada database yang baru.
  ///
  /// Kata sandi ditulis di sini karena memang tidak rahasia: ini akun contoh
  /// untuk mencoba, bukan akun sungguhan. Ganti kata sandinya di server kalau
  /// aplikasinya dipakai orang lain.
  ///
  /// Bentuknya harus email yang sah (ada titik setelah '@') karena aturan
  /// validasi yang sama juga berlaku di server — lihat routes/auth.js.
  static const String emailAkunDemo = 'demo@taskly.test';
  static const String sandiAkunDemo = 'demo-taskly';
}
