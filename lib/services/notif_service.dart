import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/task_model.dart';
import 'notif_prefs.dart';

/// Slot pengingat default yang dipakai untuk penjadwalan dan pembatalan.
const List<int> offsetPengingatDefault = [3, 1, 0];

/// ID notifikasi tes (dipisah dari ruang ID tugas).
const int idNotifTes = 999999991;

/// Satu rencana notifikasi hasil perhitungan murni (tanpa plugin).
class RencanaNotif {
  const RencanaNotif({
    required this.id,
    required this.offsetHari,
    required this.jadwal,
    required this.judul,
    required this.isi,
    this.payload,
  });

  final int id;
  final int offsetHari;
  final DateTime jadwal;
  final String judul;
  final String isi;
  final String? payload;
}

/// Menghasilkan ID notifikasi 31-bit yang stabil dan deterministik untuk
/// pasangan `(taskId, offsetHari)`.
///
/// Memakai FNV-1a 32-bit, bukan `String.hashCode`, karena nilai `hashCode`
/// Dart tidak dijamin sama antar eksekusi proses.
int idNotifTugas(String taskId, int offsetHari) {
  var hash = 0x811c9dc5;
  final input = '$taskId#$offsetHari';
  for (var i = 0; i < input.length; i++) {
    hash ^= input.codeUnitAt(i);
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  // Hindari bentrok dengan idNotifTes dan pastikan selalu > 0.
  final id = hash == 0 ? 1 : hash;
  return id == idNotifTes ? id - 1 : id;
}

/// Menghitung jadwal notifikasi untuk satu tugas berdasarkan [pengaturan].
///
/// Fungsi murni supaya mudah diuji unit test tanpa platform channel.
List<RencanaNotif> rencanakanNotif(
  TaskModel task,
  PengaturanNotif pengaturan,
  DateTime sekarang,
) {
  if (!pengaturan.aktif) return const [];
  if (task.status == TaskStatus.completed) return const [];

  final tanggalDeadline = DateTime(
    task.deadline.year,
    task.deadline.month,
    task.deadline.day,
  );

  final hasil = <RencanaNotif>[];
  for (final offset in pengaturan.offsetAktif) {
    final hariNotif = tanggalDeadline.subtract(Duration(days: offset));
    final jadwal = DateTime(
      hariNotif.year,
      hariNotif.month,
      hariNotif.day,
      pengaturan.jam,
      pengaturan.menit,
    );

    if (!jadwal.isAfter(sekarang)) continue;

    final awalan = switch (offset) {
      0 => 'Deadline Hari Ini!',
      1 => 'Deadline Besok!',
      _ => 'Deadline $offset Hari Lagi',
    };
    final keteranganSisa = switch (offset) {
      0 => 'Segera selesaikan hari ini',
      1 => 'Sisa 1 hari',
      _ => 'Sisa $offset hari',
    };

    hasil.add(
      RencanaNotif(
        id: idNotifTugas(task.id, offset),
        offsetHari: offset,
        jadwal: jadwal,
        judul: '$awalan — ${task.title}',
        isi: '${task.mataKuliah.nama} (${task.mataKuliah.sks} SKS) • $keteranganSisa',
        payload: task.id,
      ),
    );
  }
  return hasil;
}

/// Layanan notifikasi pengingat deadline lokal (Android & iOS).
///
/// Di Flutter Web semua metode menjadi no-op agar build web tetap aman tanpa
/// error platform channel.
class NotifService {
  NotifService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static final NotifService instance = NotifService();

  static const String _channelId = 'taskly_deadline';
  static const String _channelName = 'Pengingat Deadline';
  static const String _channelDesc =
      'Notifikasi pengingat H-3, H-1, dan hari-H untuk tugas yang belum selesai.';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _sudahInisialisasi = false;

  NotificationDetails get _detailNotif => const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

  /// Inisialisasi timezone & plugin notifikasi lokal.
  Future<void> inisialisasi() async {
    if (kIsWeb || _sudahInisialisasi) return;

    tz_data.initializeTimeZones();
    _setZonaLokal();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(android: androidInit, iOS: iosInit);

    try {
      await _plugin.initialize(settings);
      await _buatChannelAndroid();
      _sudahInisialisasi = true;
    } on MissingPluginException {
      // Lingkungan test VM tanpa channel native.
    } catch (e) {
      // Di unit test VM, flutter_local_notifications melempar LateInitializationError
      // karena implementasi platform belum didaftarkan.
      if (!e.toString().contains('LateInitializationError')) rethrow;
    }
  }

  void _setZonaLokal() {
    // Fallback aman ke WIB (Asia/Jakarta) jika offset tidak dipetakan ke nama IANA.
    final offset = DateTime.now().timeZoneOffset;
    final lokasi = switch (offset.inHours) {
      7 => 'Asia/Jakarta',
      8 => 'Asia/Makassar',
      9 => 'Asia/Jayapura',
      _ => 'Asia/Jakarta',
    };
    try {
      tz.setLocalLocation(tz.getLocation(lokasi));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }
  }

  Future<void> _buatChannelAndroid() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;

    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDesc,
        importance: Importance.high,
      ),
    );
  }

  /// Meminta izin notifikasi runtime (Android 13+ & iOS).
  ///
  /// Mengembalikan `true` jika diizinkan.
  Future<bool> mintaIzin() async {
    if (kIsWeb) return false;
    if (!_sudahInisialisasi) await inisialisasi();

    var diizinkan = true;

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      final hasil = await android.requestNotificationsPermission();
      diizinkan = hasil ?? true;
    }

    final ios = _plugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      final hasil = await ios.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      diizinkan = diizinkan && (hasil ?? false);
    }

    return diizinkan;
  }

  /// Membatalkan seluruh jadwal lama lalu menjadwalkan ulang untuk semua [tasks].
  Future<void> sinkronkanSemua(List<TaskModel> tasks) async {
    if (kIsWeb) return;
    try {
      if (!_sudahInisialisasi) await inisialisasi();
      if (!_sudahInisialisasi) return;

      await _plugin.cancelAll();

      final pengaturan = await NotifPrefs.muat();
      if (!pengaturan.aktif) return;

      final sekarang = DateTime.now();
      for (final task in tasks) {
        final daftar = rencanakanNotif(task, pengaturan, sekarang);
        for (final rencana in daftar) {
          await _jadwalkan(rencana);
        }
      }
    } on MissingPluginException {
      // Lingkungan test VM tanpa channel native.
    } catch (e) {
      // Di unit test VM, flutter_local_notifications melempar LateInitializationError
      // karena implementasi platform belum didaftarkan.
      if (!e.toString().contains('LateInitializationError')) rethrow;
    }
  }

  /// Memperbarui jadwal notifikasi untuk satu tugas (tambah/ubah/toggle status).
  Future<void> jadwalkanUntukTugas(TaskModel task) async {
    if (kIsWeb) return;
    try {
      if (!_sudahInisialisasi) await inisialisasi();
      if (!_sudahInisialisasi) return;

      await batalkanUntukTugas(task.id);

      final pengaturan = await NotifPrefs.muat();
      final daftar = rencanakanNotif(task, pengaturan, DateTime.now());
      for (final rencana in daftar) {
        await _jadwalkan(rencana);
      }
    } on MissingPluginException {
      // Lingkungan test VM tanpa channel native.
    }
  }

  /// Membatalkan seluruh slot pengingat milik satu tugas.
  Future<void> batalkanUntukTugas(String taskId) async {
    if (kIsWeb) return;
    try {
      if (!_sudahInisialisasi) await inisialisasi();
      if (!_sudahInisialisasi) return;

      for (final offset in offsetPengingatDefault) {
        await _plugin.cancel(idNotifTugas(taskId, offset));
      }
    } on MissingPluginException {
      // Lingkungan test VM tanpa channel native.
    }
  }

  /// Membatalkan semua notifikasi terjadwal (dipakai saat logout / sesi habis).
  Future<void> batalkanSemua() async {
    if (kIsWeb) return;
    try {
      if (!_sudahInisialisasi) await inisialisasi();
      if (!_sudahInisialisasi) return;
      await _plugin.cancelAll();
    } on MissingPluginException {
      // Lingkungan test VM tanpa channel native.
    }
  }

  /// Mengirim satu notifikasi instan untuk verifikasi di halaman pengaturan.
  Future<void> kirimTes() async {
    if (kIsWeb) return;
    try {
      if (!_sudahInisialisasi) await inisialisasi();
      if (!_sudahInisialisasi) return;

      await _plugin.show(
        idNotifTes,
        'Tes Pengingat Taskly',
        'Notifikasi lokal aktif! Pengingat deadline akan muncul sesuai jadwalmu.',
        _detailNotif,
      );
    } on MissingPluginException {
      // Lingkungan test VM tanpa channel native.
    }
  }

  Future<void> _jadwalkan(RencanaNotif rencana) async {
    final tzJadwal = tz.TZDateTime.from(rencana.jadwal, tz.local);
    await _plugin.zonedSchedule(
      rencana.id,
      rencana.judul,
      rencana.isi,
      tzJadwal,
      _detailNotif,
      // Memakai inexactAllowWhileIdle agar tidak perlu izin exact alarm ketat
      // di Android 14+, namun tetap tampil saat app tertutup & mode Doze.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: rencana.payload,
    );
  }
}
