import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:taskly/controllers/auth_controller.dart';
import 'package:taskly/controllers/tugas_controller.dart';
import 'package:taskly/core/app_routes.dart';
import 'package:taskly/main.dart';
import 'package:taskly/models/mata_kuliah_model.dart';
import 'package:taskly/models/pemahaman.dart';
import 'package:taskly/models/pengguna_model.dart';
import 'package:taskly/models/task_model.dart';
import 'package:taskly/screens/detail_task_screen.dart';
import 'package:taskly/screens/masuk_screen.dart';
import 'package:taskly/services/api_service.dart';

/// Data uji yang dikirim seolah-olah dari server.
///
/// [jumlahTugas] diisi supaya hitungan di layar Mata Kuliah cocok dengan
/// jumlah tugas di bawah, dan [deadline] relatif terhadap hari ini agar
/// label urgensi tidak bergantung tanggal berjalan.
const _mkId = 'mk-1';

Map<String, dynamic> _mataKuliahJson() => {
      'id': _mkId,
      'nama': 'Basis Data',
      'sks': 3,
      'jumlahTugas': 1,
    };

Map<String, dynamic> _tugasJson() => {
      'id': 't-1',
      'title': 'Latihan SQL Join',
      'deadline': DateTime.now()
          .toUtc()
          .add(const Duration(days: 3))
          .toIso8601String(),
      'description': 'Mengerjakan query join multi-tabel.',
      'pemahaman': 2,
      'status': 'todo',
      'mataKuliah': {'id': _mkId, 'nama': 'Basis Data', 'sks': 3},
    };

/// ApiService yang tidak menyentuh jaringan sama sekali.
///
/// Semua test widget harus memakai ini: tanpa mock, layar yang memuat data
/// saat dibuka akan menembak server sungguhan dan gagal karena koneksi.
/// `MockClient` datang dari package:http/testing.dart — itu sebabnya
/// ApiService menerima `client` lewat constructor.
ApiService _mockApi() => ApiService(
      client: MockClient((request) async {
        final path = request.url.path;

        // Sejak multi-user, MainShell baru memuat data kalau ada sesi. Test
        // widget yang membuka MainShell karena itu perlu endpoint auth juga.
        if (path == '/api/auth/me') {
          return _json({'data': {'user': _penggunaJson()}});
        }
        if (path == '/api/auth/login' || path == '/api/auth/register') {
          return _json({
            'data': {'token': 'token-uji', 'user': _penggunaJson()},
          });
        }
        if (path == '/api/mata-kuliah') {
          return _json({'data': [_mataKuliahJson()]});
        }
        if (path == '/api/tugas') {
          return _json({'data': [_tugasJson()]});
        }

        return _json({'error': 'endpoint $path tidak di-mock'}, 404);
      }),
    );

http.Response _json(Map<String, dynamic> body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Map<String, dynamic> _penggunaJson() => {
      'id': 'u-1',
      'email': 'pengguna@uji.test',
      'nama': 'Pengguna Uji',
    };

/// Daftarkan controller dengan API tiruan, layaknya `main()` pada aplikasi
/// sungguhan. Wajib dipanggil sebelum [TasklyApp] di-pump: kalau tidak,
/// `Get.find<TugasController>()` di MainShell melempar
/// "TugasController not found".
///
/// Urutannya penting: pengguna dipasang pada AuthController LEBIH DULU, karena
/// TugasController tidak memuat data saat [onInit] kalau belum ada sesi.
Future<void> _daftarkanController({bool sudahMasuk = true}) async {
  // PintuMasuk membaca sesi tersimpan lewat SharedPreferences. Di test
  // plugin-nya tidak ada, jadi isinya dikosongkan lebih dulu — kalau tidak,
  // pembacaannya melempar MissingPluginException.
  SharedPreferences.setMockInitialValues({});

  final api = _mockApi();
  final auth = Get.put(AuthController(apiService: api));

  if (sudahMasuk) {
    auth.pengguna.value = PenggunaModel.fromJson(_penggunaJson());
  }

  final tugas = Get.put(TugasController(apiService: api));
  if (sudahMasuk) {
    // Data dimuat lebih dulu supaya layar tidak perlu menunggu di tengah test.
    await tugas.muatDataAwal();
  }
}

/// Membungkus [TasklyApp] (yang sudah berisi GetMaterialApp + getPages) dan
/// memastikan widget tree dibersihkan setelah tiap test.
///
/// Menuju [pumpAndSettle] saja tidak cukup: layar pertama (PintuMasuk)
/// menampilkan CircularProgressIndicator, animasi yang tidak pernah berhenti,
/// sehingga pumpAndSettle menunggu selamanya. Karena itu dibuat beberapa frame
/// manual dulu supaya perpindahan layarnya selesai.
Future<void> _pumpApp(WidgetTester tester) async {
  addTearDown(Get.reset);
  await tester.pumpWidget(const TasklyApp());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
}

void main() {
  group('Formula Prioritas & Model Tests', () {
    test('Bobot pemahaman berkebalikan dengan nilai 1-5', () {
      expect(Pemahaman.bobot(1), 5); // Belum paham -> bobot 5 (sangat mendesak)
      expect(Pemahaman.bobot(2), 4);
      expect(Pemahaman.bobot(3), 3);
      expect(Pemahaman.bobot(4), 2);
      expect(Pemahaman.bobot(5), 1); // Sudah lancar -> bobot 1
    });

    test('Perhitungan skor prioritas tugas: (sks * bobot_pemahaman) / sisa_hari', () {
      final matkul = MataKuliahModel(id: 'mk-test', nama: 'Pemrograman Mobile', sks: 3);
      final taskKritis = TaskModel(
        id: 't-1',
        title: 'Tugas Kritis',
        mataKuliah: matkul,
        deadline: DateTime.now().add(const Duration(days: 1)),
        pemahaman: 1, // Bobot = 5
      );

      // SKS = 3, Pemahaman = 1 (Bobot 5), sisa hari = 1 -> skor = (3 * 5) / 1 = 15.0
      expect(taskKritis.skorPrioritas, 15.0);
      expect(taskKritis.urgensi, UrgencyLevel.kritis);
    });

    test('statusToString adalah satu-satunya pemetaan enum -> string', () {
      // Kalau nilai ini berubah, CHECK constraint di backend/db/schema.sql
      // juga harus diubah — test ini yang menahannya.
      expect(TaskModel.statusToString(TaskStatus.todo), 'todo');
      expect(TaskModel.statusToString(TaskStatus.inProgress), 'inProgress');
      expect(TaskModel.statusToString(TaskStatus.completed), 'completed');
    });
  });

  group('Widget Tests', () {
    testWidgets('Smoke test render TasklyApp dan navigasi utama', (WidgetTester tester) async {
      await _daftarkanController();
      await _pumpApp(tester);

      // Cek tulisan Taskly pada Dashboard dan 5 bottom nav items asli
      expect(find.text('Taskly'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Tasks'), findsOneWidget);
      expect(find.text('Schedule'), findsOneWidget);
      expect(find.text('Stats'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
    });

    testWidgets('DetailTaskScreen render countdown dan breakdown skor', (WidgetTester tester) async {
      final mk = MataKuliahModel(id: 'mk-1', nama: 'Basis Data', sks: 3);
      final task = TaskModel(
        id: 't-test',
        title: 'Latihan SQL Join',
        mataKuliah: mk,
        deadline: DateTime.now().add(const Duration(days: 2)),
        pemahaman: 2,
        description: 'Mengerjakan query join multi-tabel.',
      );

      await tester.pumpWidget(
        GetMaterialApp(
          home: DetailTaskScreen(
            task: task,
            mataKuliahList: [mk],
            onUpdateTask: (_) async {},
            onDeleteTask: (_) async {},
          ),
        ),
      );

      expect(find.text('Detail Tugas'), findsOneWidget);
      expect(find.text('Latihan SQL Join'), findsOneWidget);
      expect(find.text('BREAKDOWN FORMULA PRIORITAS'), findsOneWidget);
      expect(find.text('Mengerjakan query join multi-tabel.'), findsOneWidget);
    });
  });

  // ---------------------------------------------------------------------
  // Status penyimpanan di layar Detail.
  //
  // Server memang bisa menolak (mis. tugas sudah dihapus orang lain, atau
  // koneksi mati). Yang diuji di sini: selama server belum menjawab
  // "sukses", layar tidak boleh mengaku berhasil.
  // ---------------------------------------------------------------------
  group('Detail: jangan mengaku berhasil sebelum server menjawab', () {
    testWidgets('toggle status gagal -> status dikembalikan, tanpa pesan sukses',
        (tester) async {
      final mk = MataKuliahModel(id: 'mk-1', nama: 'Basis Data', sks: 3);
      final task = TaskModel(
        id: 't-test',
        title: 'Latihan SQL Join',
        mataKuliah: mk,
        deadline: DateTime.now().add(const Duration(days: 2)),
        pemahaman: 2,
      );

      await tester.pumpWidget(
        GetMaterialApp(
          home: DetailTaskScreen(
            task: task,
            mataKuliahList: [mk],
            // Meniru ApiException dari TugasController: request gagal.
            onUpdateTask: (_) async => throw Exception('server menolak'),
            onDeleteTask: (_) async {},
          ),
        ),
      );

      await tester.tap(find.text('Selesai'));
      await tester.pumpAndSettle();

      // Pesan sukses tidak boleh muncul di mana pun.
      expect(find.textContaining('Tugas ditandai selesai'), findsNothing);
      // Dan statusnya kembali ke semula: judul tidak lagi dicoret
      // (optimistic update dibatalkan).
      final judul = tester.widget<Text>(find.text('Latihan SQL Join'));
      expect(judul.style?.decoration, isNot(TextDecoration.lineThrough));
    });

    testWidgets('toggle status sukses -> pesan sukses muncul', (tester) async {
      final mk = MataKuliahModel(id: 'mk-1', nama: 'Basis Data', sks: 3);
      final task = TaskModel(
        id: 't-test',
        title: 'Latihan SQL Join',
        mataKuliah: mk,
        deadline: DateTime.now().add(const Duration(days: 2)),
        pemahaman: 2,
      );

      await tester.pumpWidget(
        GetMaterialApp(
          home: DetailTaskScreen(
            task: task,
            mataKuliahList: [mk],
            onUpdateTask: (_) async {},
            onDeleteTask: (_) async {},
          ),
        ),
      );

      await tester.tap(find.text('Selesai'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Tugas ditandai selesai'), findsOneWidget);
    });
  });

  // ---------------------------------------------------------------------
  // Layar masuk.
  //
  // Sesi disimpan lewat SharedPreferences. Di test, plugin-nya tidak tersedia
  // tanpa mock khusus — dan itu justru berguna: yang diuji di sini adalah
  // tampilan dan alurnya (tombol, mode daftar, pesan gagal), bukan
  // penyimpanannya.
  // ---------------------------------------------------------------------
  group('Layar masuk', () {
    Future<void> siapkan(WidgetTester tester, {bool sedangProses = false}) async {
      addTearDown(Get.reset);
      SharedPreferences.setMockInitialValues({});

      final auth = AuthController(apiService: _mockApi());
      auth.sedangProses.value = sedangProses;
      Get.put(auth);

      // Layar memuat data tugas setelah berhasil masuk, jadi controller-nya
      // perlu ada — kalau tidak, Get.find melempar "TugasController not found"
      // pada test yang mengirim formulir.
      Get.put(TugasController(apiService: _mockApi()));

      await tester.pumpWidget(
        GetMaterialApp(
          home: const MasukScreen(),
          getPages: AppRoutes.routes,
        ),
      );

      // pump(), bukan pumpAndSettle(): saat sedangProses true, layar
      // menampilkan CircularProgressIndicator yang berputar terus, sehingga
      // pumpAndSettle tidak akan pernah selesai.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('menampilkan formulir masuk dan tombol akun demo', (tester) async {
      await siapkan(tester);

      expect(find.text('Taskly'), findsOneWidget);
      expect(find.text('Masuk'), findsWidgets);
      expect(find.text('Email atau nama pengguna'), findsOneWidget);
      expect(find.text('Kata Sandi'), findsOneWidget);
      // Satu tombol pintas akun demo — inti permintaan Mukti.
      expect(find.text('Masuk sebagai akun demo'), findsOneWidget);
      // Isian nama hanya muncul di mode daftar.
      expect(find.text('Nama'), findsNothing);
    });

    testWidgets('beralih ke mode daftar memunculkan isian nama', (tester) async {
      await siapkan(tester);

      await tester.tap(find.text('Daftar'));
      await tester.pumpAndSettle();

      expect(find.text('Nama'), findsOneWidget);
      expect(find.text('Buat Akun'), findsOneWidget);
    });

    testWidgets('tombol utama mati saat proses berjalan', (tester) async {
      await siapkan(tester, sedangProses: true);

      // Saat sibuk, isi tombolnya berubah jadi indikator berputar — jadi
      // dicari lewat tipe, bukan lewat tulisannya.
      final tombol = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(tombol.onPressed, isNull);

      // Tombol akun demo juga ikut mati, supaya tidak ada dua permintaan jalan.
      // Dicari lewat tulisannya: sekarang ada dua OutlinedButton (Google + demo).
      final demo = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Masuk sebagai akun demo'),
      );
      expect(demo.onPressed, isNull);
    });

    testWidgets('pilihan Masuk/Daftar dikunci saat proses berjalan', (tester) async {
      await siapkan(tester, sedangProses: true);

      final pilihan = tester.widget<SegmentedButton<bool>>(
        find.byType(SegmentedButton<bool>),
      );
      expect(pilihan.onSelectionChanged, isNull);
    });

    // Validasi sebelum dikirim ke server: menghemat satu perjalanan bolak-balik
    // dan pesannya bisa lebih cepat.
    testWidgets('identitas kosong tidak dikirim', (tester) async {
      await siapkan(tester);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
      await tester.pumpAndSettle();

      expect(find.text('Wajib diisi'), findsWidgets);
    });

    testWidgets('bentuk email yang salah ditolak sebelum dikirim', (tester) async {
      await siapkan(tester);

      await tester.enterText(find.byType(TextFormField).first, 'bukan@email');
      await tester.enterText(find.byType(TextFormField).last, 'rahasia123');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
      await tester.pumpAndSettle();

      expect(find.text('Format email tidak valid'), findsOneWidget);
    });

    testWidgets('nama pengguna tanpa @ diterima', (tester) async {
      await siapkan(tester);

      await tester.enterText(find.byType(TextFormField).first, 'fahmi');
      await tester.enterText(find.byType(TextFormField).last, 'rahasia123');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
      await tester.pumpAndSettle();

      // Tidak ada keluhan bentuk; kegagalan hanya mungkin datang dari server.
      expect(find.text('Format email tidak valid'), findsNothing);
      expect(find.text('Wajib diisi'), findsNothing);
    });
  });

  // ---------------------------------------------------------------------
  // Navigasi GetX.
  //
  // Test di atas hanya memastikan layar pertama ter-render. Grup ini
  // memastikan rute di lib/core/app_routes.dart benar-benar berpindah
  // halaman — kalau ada rute yang salah nama atau argumennya tidak cocok,
  // di sinilah ketahuannya, bukan saat demo.
  // ---------------------------------------------------------------------
  group('Navigasi GetX', () {
    testWidgets('Semua rute terdaftar dengan nama yang unik', (tester) async {
      final names = AppRoutes.routes.map((r) => r.name).toList();

      expect(names, containsAll(<String>[
        AppRoutes.pembuka,
        AppRoutes.masuk,
        AppRoutes.home,
        AppRoutes.mataKuliah,
        AppRoutes.tambahTugas,
        AppRoutes.detailTugas,
      ]));
      expect(names.toSet().length, names.length, reason: 'Ada nama rute yang duplikat');
    });

    testWidgets('Home -> Schedule -> kelola mata kuliah lewat Get.toNamed', (tester) async {
      await _daftarkanController();
      await _pumpApp(tester);

      // Tab Schedule masih memakai IndexedStack (bukan rute), jadi diklik biasa.
      await tester.tap(find.text('Schedule'));
      await tester.pumpAndSettle();

      // Tombol ini memanggil Get.toNamed(AppRoutes.mataKuliah, ...).
      await tester.tap(find.byTooltip('Kelola Data Mata Kuliah & SKS'));
      await tester.pumpAndSettle();

      // Kalau rute dan argumennya benar, layar Mata Kuliah yang muncul.
      expect(find.text('Mata Kuliah'), findsWidgets);
      expect(find.textContaining('mata kuliah tersimpan'), findsOneWidget);

      // Kembali ke halaman sebelumnya juga lewat GetX.
      Get.back();
      await tester.pumpAndSettle();
      expect(find.text('Schedule'), findsOneWidget);
    });

    testWidgets('Rute tambahTugas menerima argumen dan menampilkan form', (tester) async {
      final mk = MataKuliahModel(id: 'mk-1', nama: 'Basis Data', sks: 3);

      await _daftarkanController();
      await _pumpApp(tester);

      Get.toNamed<void>(
        AppRoutes.tambahTugas,
        arguments: TambahTugasArgs(mataKuliahList: [mk]),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tambah Tugas'), findsOneWidget);
      expect(find.text('Judul Tugas'), findsOneWidget);
    });

    test('Builder rute menolak argumen bertipe salah dengan pesan jelas', () {
      // Yang diuji langsung adalah builder-nya, bukan Get.toNamed: GetX
      // membangun halaman secara tertunda, sehingga error tipe baru muncul
      // di frame berikutnya dan sulit ditangkap di test.
      //
      // Get.arguments tidak punya setter publik, jadi dibaca dari
      // Get.routeTree/parameters lewat jalur yang sama dengan GetX:
      // Get.parameters tidak dipakai di sini — cukup pastikan builder
      // melempar ArgumentError ketika argumennya tidak sesuai.
      final halamanDetail =
          AppRoutes.routes.firstWhere((r) => r.name == AppRoutes.detailTugas);

      // Tanpa argumen (Get.arguments null di luar navigasi) -> ArgumentError
      // dengan pesan yang menyebut rute dan tipe yang diharapkan, bukan
      // null-dereference yang membingungkan.
      expect(
        () => halamanDetail.page(),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message.toString(),
            'message',
            allOf(contains(AppRoutes.detailTugas), contains('DetailTugasArgs')),
          ),
        ),
      );
    });
  });
}
