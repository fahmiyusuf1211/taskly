import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:taskly/models/mata_kuliah_model.dart';
import 'package:taskly/models/task_model.dart';
import 'package:taskly/services/notif_prefs.dart';
import 'package:taskly/services/notif_service.dart';

TaskModel _contohTugas({
  String id = 'tugas-1',
  String title = 'Laporan Praktikum',
  required DateTime deadline,
  TaskStatus status = TaskStatus.todo,
}) {
  return TaskModel(
    id: id,
    title: title,
    mataKuliah: MataKuliahModel(id: 'mk-1', nama: 'Pemrograman Mobile', sks: 3),
    deadline: deadline,
    status: status,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('idNotifTugas', () {
    test('deterministik untuk pasangan taskId dan offset yang sama', () {
      expect(idNotifTugas('abc-123', 1), equals(idNotifTugas('abc-123', 1)));
      expect(idNotifTugas('abc-123', 1), greaterThan(0));
      expect(idNotifTugas('abc-123', 1), isNot(equals(idNotifTes)));
    });

    test('berbeda untuk offset berbeda atau taskId berbeda', () {
      final h3 = idNotifTugas('abc-123', 3);
      final h1 = idNotifTugas('abc-123', 1);
      final h0 = idNotifTugas('abc-123', 0);
      final lain = idNotifTugas('xyz-999', 1);

      expect({h3, h1, h0, lain}.length, equals(4));
    });
  });

  group('rencanakanNotif', () {
    final sekarang = DateTime(2026, 12, 10, 7, 0);

    test('menghasilkan jadwal H-3, H-1, dan Hari-H pukul 08:00', () {
      final tugas = _contohTugas(deadline: DateTime(2026, 12, 15, 23, 59));
      final hasil = rencanakanNotif(tugas, const PengaturanNotif(), sekarang);

      expect(hasil.map((r) => r.offsetHari).toList(), equals([3, 1, 0]));
      expect(hasil[0].jadwal, equals(DateTime(2026, 12, 12, 8, 0)));
      expect(hasil[1].jadwal, equals(DateTime(2026, 12, 14, 8, 0)));
      expect(hasil[2].jadwal, equals(DateTime(2026, 12, 15, 8, 0)));
      expect(hasil[0].judul, contains('3 Hari Lagi'));
      expect(hasil[1].judul, contains('Besok'));
      expect(hasil[2].judul, contains('Hari Ini'));
    });

    test('melewati tugas yang sudah selesai', () {
      final tugas = _contohTugas(
        deadline: DateTime(2026, 12, 15),
        status: TaskStatus.completed,
      );
      final hasil = rencanakanNotif(tugas, const PengaturanNotif(), sekarang);
      expect(hasil, isEmpty);
    });

    test('melewati semua jadwal jika notifikasi dinonaktifkan', () {
      final tugas = _contohTugas(deadline: DateTime(2026, 12, 15));
      final hasil = rencanakanNotif(
        tugas,
        const PengaturanNotif(aktif: false),
        sekarang,
      );
      expect(hasil, isEmpty);
    });

    test('melewati jadwal yang sudah lewat waktunya', () {
      final tugas = _contohTugas(deadline: DateTime(2026, 12, 11));
      // Sekarang 2026-12-10 09:00 -> H-3 (8 Des) & H-1 (10 Des 08:00) sudah lewat.
      final siang = DateTime(2026, 12, 10, 9, 0);
      final hasil = rencanakanNotif(tugas, const PengaturanNotif(), siang);

      expect(hasil.map((r) => r.offsetHari).toList(), equals([0]));
      expect(hasil[0].jadwal, equals(DateTime(2026, 12, 11, 8, 0)));
    });

    test('menghormati pilihan offset dan jam custom', () {
      final tugas = _contohTugas(deadline: DateTime(2026, 12, 15));
      const pengaturan = PengaturanNotif(
        jam: 19,
        menit: 30,
        ingatkanH3: false,
        ingatkanH1: true,
        ingatkanH0: false,
      );
      final hasil = rencanakanNotif(tugas, pengaturan, sekarang);

      expect(hasil.length, equals(1));
      expect(hasil[0].offsetHari, equals(1));
      expect(hasil[0].jadwal, equals(DateTime(2026, 12, 14, 19, 30)));
    });
  });

  group('NotifPrefs', () {
    test('mengembalikan nilai default jika belum pernah disimpan', () async {
      final p = await NotifPrefs.muat();
      expect(p.aktif, isTrue);
      expect(p.jam, equals(8));
      expect(p.menit, equals(0));
      expect(p.labelJam, equals('08:00'));
      expect(p.offsetAktif, equals([3, 1, 0]));
    });

    test('simpan dan muat kembali menjaga seluruh nilai', () async {
      const awal = PengaturanNotif(
        aktif: false,
        jam: 20,
        menit: 15,
        ingatkanH3: false,
        ingatkanH1: true,
        ingatkanH0: true,
      );
      await NotifPrefs.simpan(awal);
      final terbaca = await NotifPrefs.muat();

      expect(terbaca.aktif, isFalse);
      expect(terbaca.jam, equals(20));
      expect(terbaca.menit, equals(15));
      expect(terbaca.labelJam, equals('20:15'));
      expect(terbaca.ingatkanH3, isFalse);
      expect(terbaca.ingatkanH1, isTrue);
      expect(terbaca.ingatkanH0, isTrue);
    });
  });
}
