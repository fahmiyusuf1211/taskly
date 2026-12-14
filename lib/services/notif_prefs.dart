import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Preferensi pengingat deadline lokal pengguna.
class PengaturanNotif {
  const PengaturanNotif({
    this.aktif = true,
    this.jam = 8,
    this.menit = 0,
    this.ingatkanH3 = true,
    this.ingatkanH1 = true,
    this.ingatkanH0 = true,
  });

  final bool aktif;
  final int jam;
  final int menit;
  final bool ingatkanH3;
  final bool ingatkanH1;
  final bool ingatkanH0;

  /// Daftar offset hari sebelum deadline yang sedang diaktifkan.
  List<int> get offsetAktif => [
        if (ingatkanH3) 3,
        if (ingatkanH1) 1,
        if (ingatkanH0) 0,
      ];

  PengaturanNotif copyWith({
    bool? aktif,
    int? jam,
    int? menit,
    bool? ingatkanH3,
    bool? ingatkanH1,
    bool? ingatkanH0,
  }) {
    return PengaturanNotif(
      aktif: aktif ?? this.aktif,
      jam: (jam ?? this.jam).clamp(0, 23),
      menit: (menit ?? this.menit).clamp(0, 59),
      ingatkanH3: ingatkanH3 ?? this.ingatkanH3,
      ingatkanH1: ingatkanH1 ?? this.ingatkanH1,
      ingatkanH0: ingatkanH0 ?? this.ingatkanH0,
    );
  }

  Map<String, dynamic> toJson() => {
        'aktif': aktif,
        'jam': jam,
        'menit': menit,
        'ingatkanH3': ingatkanH3,
        'ingatkanH1': ingatkanH1,
        'ingatkanH0': ingatkanH0,
      };

  factory PengaturanNotif.fromJson(Map<String, dynamic> json) {
    return PengaturanNotif(
      aktif: (json['aktif'] as bool?) ?? true,
      jam: ((json['jam'] as num?)?.toInt() ?? 8).clamp(0, 23),
      menit: ((json['menit'] as num?)?.toInt() ?? 0).clamp(0, 59),
      ingatkanH3: (json['ingatkanH3'] as bool?) ?? true,
      ingatkanH1: (json['ingatkanH1'] as bool?) ?? true,
      ingatkanH0: (json['ingatkanH0'] as bool?) ?? true,
    );
  }

  String get labelJam {
    final hh = jam.toString().padLeft(2, '0');
    final mm = menit.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}

/// Penyimpanan pengaturan notifikasi lokal menggunakan [SharedPreferences].
class NotifPrefs {
  const NotifPrefs._();

  static const _key = 'taskly.notif.pengaturan';

  static Future<PengaturanNotif> muat() async {
    final prefs = await SharedPreferences.getInstance();
    final mentah = prefs.getString(_key);
    if (mentah == null) return const PengaturanNotif();

    try {
      final json = jsonDecode(mentah) as Map<String, dynamic>;
      return PengaturanNotif.fromJson(json);
    } catch (_) {
      await prefs.remove(_key);
      return const PengaturanNotif();
    }
  }

  static Future<void> simpan(PengaturanNotif pengaturan) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(pengaturan.toJson()));
  }
}
