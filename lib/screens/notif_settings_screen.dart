import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/tugas_controller.dart';
import '../core/app_colors.dart';
import '../services/notif_prefs.dart';
import '../services/notif_service.dart';
import '../widgets/neo_card.dart';

/// Halaman pengaturan pengingat notifikasi lokal (H-3, H-1, Hari-H).
class NotifSettingsScreen extends StatefulWidget {
  const NotifSettingsScreen({super.key});

  @override
  State<NotifSettingsScreen> createState() => _NotifSettingsScreenState();
}

class _NotifSettingsScreenState extends State<NotifSettingsScreen> {
  PengaturanNotif _pengaturan = const PengaturanNotif();
  bool _memuat = true;
  bool _menyimpan = false;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    final hasil = await NotifPrefs.muat();
    if (!mounted) return;
    setState(() {
      _pengaturan = hasil;
      _memuat = false;
    });
  }

  Future<void> _simpanDanSinkron(PengaturanNotif baru) async {
    setState(() {
      _pengaturan = baru;
      _menyimpan = true;
    });

    try {
      await NotifPrefs.simpan(baru);
      if (!kIsWeb && Get.isRegistered<TugasController>()) {
        await NotifService.instance.sinkronkanSemua(
          Get.find<TugasController>().tugasList,
        );
      }
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  Future<void> _ubahAktif(bool aktif) async {
    if (aktif && !kIsWeb) {
      final diizinkan = await NotifService.instance.mintaIzin();
      if (!mounted) return;
      if (!diizinkan) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Izin notifikasi ditolak. Aktifkan lewat Pengaturan HP agar pengingat bisa masuk.',
            ),
            backgroundColor: AppColors.ink,
          ),
        );
        return;
      }
    }
    await _simpanDanSinkron(_pengaturan.copyWith(aktif: aktif));
  }

  Future<void> _pilihJam() async {
    final pilihan = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _pengaturan.jam, minute: _pengaturan.menit),
    );
    if (pilihan == null || !mounted) return;

    await _simpanDanSinkron(
      _pengaturan.copyWith(jam: pilihan.hour, menit: pilihan.minute),
    );
  }

  Future<void> _kirimTes() async {
    if (kIsWeb) return;
    final diizinkan = await NotifService.instance.mintaIzin();
    if (!mounted) return;
    if (!diizinkan) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Izin notifikasi belum aktif di perangkat ini.'),
          backgroundColor: AppColors.ink,
        ),
      );
      return;
    }

    await NotifService.instance.kirimTes();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Notifikasi tes dikirim!'),
        backgroundColor: AppColors.ink,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text(
          'Notification Settings',
          style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.ink),
        ),
      ),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
              children: [
                if (kIsWeb) ...[
                  NeoCard(
                    color: AppColors.yellow,
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, color: AppColors.ink),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Pengingat notifikasi latar belakang hanya berjalan '
                            'di aplikasi Android & iOS. Pengaturan ini tetap '
                            'tersimpan di browser.',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                NeoCard(
                  color: AppColors.surfaceBlue,
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _pengaturan.aktif,
                    onChanged: _menyimpan ? null : _ubahAktif,
                    activeTrackColor: AppColors.primary,
                    title: const Text(
                      'Aktifkan Pengingat Deadline',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                    ),
                    subtitle: const Text(
                      'Berjalan lokal via alarm HP, tetap masuk walau aplikasi '
                      'tertutup atau offline.',
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'JADWAL PENGINGAT',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 8),
                NeoCard(
                  child: Column(
                    children: [
                      _toggleOffset(
                        judul: 'H-3 Sebelum Deadline',
                        subjudul: 'Pengingat awal 3 hari sebelumnya',
                        nilai: _pengaturan.ingatkanH3,
                        aktif: _pengaturan.aktif && !_menyimpan,
                        onChanged: (v) =>
                            _simpanDanSinkron(_pengaturan.copyWith(ingatkanH3: v)),
                      ),
                      const Divider(height: 1),
                      _toggleOffset(
                        judul: 'H-1 (Besok)',
                        subjudul: 'Pengingat 1 hari sebelum deadline',
                        nilai: _pengaturan.ingatkanH1,
                        aktif: _pengaturan.aktif && !_menyimpan,
                        onChanged: (v) =>
                            _simpanDanSinkron(_pengaturan.copyWith(ingatkanH1: v)),
                      ),
                      const Divider(height: 1),
                      _toggleOffset(
                        judul: 'Hari-H Deadline',
                        subjudul: 'Pengingat tepat pada hari deadline',
                        nilai: _pengaturan.ingatkanH0,
                        aktif: _pengaturan.aktif && !_menyimpan,
                        onChanged: (v) =>
                            _simpanDanSinkron(_pengaturan.copyWith(ingatkanH0: v)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'JAM PENGINGAT',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _pengaturan.aktif && !_menyimpan ? _pilihJam : null,
                  child: NeoCard(
                    child: Row(
                      children: [
                        Icon(
                          Icons.schedule_outlined,
                          color: _pengaturan.aktif ? AppColors.primary : AppColors.muted,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Pukul ${_pengaturan.labelJam}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: _pengaturan.aktif ? AppColors.ink : AppColors.muted,
                            ),
                          ),
                        ),
                        const Text(
                          'Ubah',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: AppColors.ink, width: 2),
                      ),
                    ),
                    onPressed: kIsWeb ? null : _kirimTes,
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: const Text(
                      'Kirim Notifikasi Tes',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                NeoCard(
                  color: AppColors.surface,
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lightbulb_outline, size: 20, color: AppColors.primary),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Hanya tugas yang belum selesai yang akan diberi '
                          'pengingat. Saat tugas ditandai selesai atau kamu '
                          'logout, jadwal pengingat otomatis dibatalkan.',
                          style: TextStyle(fontSize: 12, color: AppColors.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _toggleOffset({
    required String judul,
    required String subjudul,
    required bool nilai,
    required bool aktif,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: nilai,
      onChanged: aktif ? onChanged : null,
      activeTrackColor: AppColors.primary,
      title: Text(
        judul,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 14,
          color: aktif ? AppColors.ink : AppColors.muted,
        ),
      ),
      subtitle: Text(
        subjudul,
        style: const TextStyle(fontSize: 12, color: AppColors.muted),
      ),
    );
  }
}
