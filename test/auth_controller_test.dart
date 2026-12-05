import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:taskly/controllers/auth_controller.dart';
import 'package:taskly/core/config.dart';
import 'package:taskly/services/api_service.dart';

/// Uji logika masuk/daftar tanpa menyentuh jaringan.
///
/// Yang diuji di sini adalah hal-hal yang tidak kelihatan dari tampilan dan
/// mudah rusak tanpa ketahuan: apakah token benar-benar disimpan, apakah
/// pengguna diisi setelah berhasil, dan apakah kegagalan tidak meninggalkan
/// aplikasi dalam keadaan "setengah masuk".

/// Membuat ApiService tiruan dengan perilaku yang bisa diatur.
///
/// [loginStatus] dan [registerStatus] menentukan jawaban server; sisanya
/// dijawab 200 supaya jalur suksesnya bisa diuji.
ApiService _api({
  int loginStatus = 200,
  int registerStatus = 200,
  int meStatus = 200,
  void Function(String path)? catat,
}) {
  return ApiService(
    client: MockClient((request) async {
      catat?.call(request.url.path);
      final body = {
        'data': {
          'token': 'token-dari-server',
          'user': {'id': 'u-1', 'email': 'uji@kampus.test', 'nama': 'Pengguna Uji'},
        },
      };
      if (request.url.path == '/api/auth/login') {
        if (loginStatus != 200) {
          return _json({'error': 'Email atau kata sandi salah'}, loginStatus);
        }
      }
      if (request.url.path == '/api/auth/register') {
        if (registerStatus != 200) {
          return _json({'error': '"uji@kampus.test" sudah terdaftar'}, registerStatus);
        }
      }
      if (request.url.path == '/api/auth/me') {
        if (meStatus != 200) return _json({'error': 'Sesi tidak valid'}, meStatus);
        return _json({
          'data': {
            'user': {'id': 'u-1', 'email': 'uji@kampus.test', 'nama': 'Nama Terbaru'},
          },
        });
      }
      return _json(body);
    }),
  );
}

http.Response _json(Map<String, dynamic> body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  setUp(() {
    // ApiConfig.token bersifat statis dan dipakai lintas test — dikosongkan
    // supaya satu test tidak mewarisi keadaan test sebelumnya.
    ApiConfig.token = null;
    SharedPreferences.setMockInitialValues({});
  });

  group('AuthController', () {
    test('masuk berhasil mengisi pengguna dan token', () async {
      final auth = AuthController(apiService: _api());

      final berhasil = await auth.masuk(email: 'uji@kampus.test', password: 'rahasia123');

      expect(berhasil, isTrue);
      expect(auth.sudahMasuk, isTrue);
      expect(auth.nama, 'Pengguna Uji');
      expect(auth.inisial, 'P');
      expect(ApiConfig.token, 'token-dari-server');
      expect(auth.pesanGagal.value, isNull);
      expect(auth.sedangProses.value, isFalse);
    });

    test('masuk gagal: pengguna tetap kosong dan pesan server tampil', () async {
      final auth = AuthController(apiService: _api(loginStatus: 400));

      final berhasil = await auth.masuk(email: 'uji@kampus.test', password: 'salah');

      expect(berhasil, isFalse);
      expect(auth.sudahMasuk, isFalse);
      expect(auth.pesanGagal.value, 'Email atau kata sandi salah');
      // Token untuk pengguna yang belum masuk tidak boleh tertinggal.
      expect(ApiConfig.token, isNull);
      expect(auth.sedangProses.value, isFalse);
    });

    test('daftar berhasil juga langsung masuk', () async {
      final auth = AuthController(apiService: _api());

      final berhasil = await auth.daftar(
        email: 'uji@kampus.test',
        nama: 'Pengguna Uji',
        password: 'rahasia123',
      );

      expect(berhasil, isTrue);
      expect(auth.sudahMasuk, isTrue);
      expect(ApiConfig.token, isNotNull);
    });

    test('akun demo: masuk biasa dipakai kalau akunnya sudah ada', () async {
      final dipanggil = <String>[];
      final auth = AuthController(apiService: _api(catat: dipanggil.add));

      final berhasil = await auth.masukSebagaiDemo();

      expect(berhasil, isTrue);
      expect(dipanggil, contains('/api/auth/login'));
      // Sudah ada, jadi tidak perlu mendaftar ulang.
      expect(dipanggil, isNot(contains('/api/auth/register')));
      expect(ApiConfig.token, isNotNull);
    });

    test('akun demo: didaftarkan otomatis kalau belum ada', () async {
      final dipanggil = <String>[];
      final auth = AuthController(
        // Login dijawab 400 (kredensial tidak cocok = akunnya belum ada),
        // pendaftaran berhasil.
        apiService: _api(loginStatus: 400, catat: dipanggil.add),
      );

      final berhasil = await auth.masukSebagaiDemo();

      expect(berhasil, isTrue);
      expect(dipanggil, contains('/api/auth/login'));
      expect(dipanggil, contains('/api/auth/register'));
      expect(auth.sudahMasuk, isTrue);
      expect(auth.pesanGagal.value, isNull, reason: 'pesan gagal login harus dibersihkan');
    });

    test('akun demo: kalau server mati, tidak mencoba mendaftar', () async {
      final dipanggil = <String>[];
      // Di luar jangkauan: statusCode null. Bukan tanda "akun belum ada".
      final auth = AuthController(
        apiService: ApiService(
          client: MockClient((request) async {
            dipanggil.add(request.url.path);
            throw http.ClientException('koneksi ditolak');
          }),
        ),
      );

      final berhasil = await auth.masukSebagaiDemo();

      expect(berhasil, isFalse);
      expect(dipanggil, isNot(contains('/api/auth/register')));
      expect(auth.pesanGagal.value, contains('Gagal menghubungi server'));
    });

    test('muatSesi membuang sesi yang ditolak server (401)', () async {
      SharedPreferences.setMockInitialValues({
        'taskly.sesi': jsonEncode({
          'token': 'token-basi',
          'pengguna': {'id': 'u-1', 'email': 'uji@kampus.test', 'nama': 'Lama'},
        }),
      });
      final auth = AuthController(apiService: _api(meStatus: 401));

      await auth.muatSesi();

      expect(auth.sudahMasuk, isFalse, reason: 'token mati tidak boleh dianggap masuk');
      expect(ApiConfig.token, isNull);
    });

    test('muatSesi memakai data terbaru dari server', () async {
      SharedPreferences.setMockInitialValues({
        'taskly.sesi': jsonEncode({
          'token': 'token-lama',
          'pengguna': {'id': 'u-1', 'email': 'uji@kampus.test', 'nama': 'Nama Lama'},
        }),
      });
      final auth = AuthController(apiService: _api());

      await auth.muatSesi();

      expect(auth.sudahMasuk, isTrue);
      expect(auth.nama, 'Nama Terbaru');
      expect(ApiConfig.token, 'token-lama', reason: 'token tersimpan tetap dipakai');
    });

    test('muatSesi: server mati tidak memaksa pengguna keluar', () async {
      SharedPreferences.setMockInitialValues({
        'taskly.sesi': jsonEncode({
          'token': 'token-lama',
          'pengguna': {'id': 'u-1', 'email': 'uji@kampus.test', 'nama': 'Nama Lama'},
        }),
      });
      final auth = AuthController(
        apiService: ApiService(
          client: MockClient((_) async => throw http.ClientException('koneksi ditolak')),
        ),
      );

      await auth.muatSesi();

      // Masalah jaringan bukan alasan menyuruh pengguna mengetik sandi lagi.
      expect(auth.sudahMasuk, isTrue);
      expect(auth.nama, 'Nama Lama');
    });

    test('keluar mengosongkan sesi walau server tidak terjangkau', () async {
      SharedPreferences.setMockInitialValues({});
      final auth = AuthController(apiService: _api());
      await auth.masuk(email: 'uji@kampus.test', password: 'rahasia123');
      expect(auth.sudahMasuk, isTrue);

      final authMati = AuthController(
        apiService: ApiService(
          client: MockClient((_) async => throw http.ClientException('koneksi ditolak')),
        ),
      );
      // Pindahkan keadaan "sudah masuk" ke controller ini supaya logout-nya
      // benar-benar diuji pada jalur server-yang-gagal.
      authMati.pengguna.value = auth.pengguna.value;

      await authMati.keluar();

      expect(authMati.sudahMasuk, isFalse);
      expect(ApiConfig.token, isNull);
    });
  });
}
