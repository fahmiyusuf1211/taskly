import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../core/app_colors.dart';
import '../core/app_routes.dart';
import '../widgets/neo_card.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('My Profile', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
        const SizedBox(height: 22),

        // Nama, inisial, dan identitas diambil dari akun yang sedang masuk —
        // sebelumnya ditulis mati sehingga selalu menampilkan orang yang sama.
        Obx(() {
          final pengguna = auth.pengguna.value;

          return NeoCard(
            color: AppColors.surfaceBlue,
            child: Column(
              children: [
                CircleAvatar(
                  radius: 38,
                  backgroundColor: AppColors.yellow,
                  child: Text(
                    auth.inisial,
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  pengguna?.nama ?? 'Belum masuk',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  pengguna?.email ?? '-',
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Mahasiswa • Teknik Informatika',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          );
        }),

        const SizedBox(height: 20),
        _setting(Icons.person_outline, 'Edit Profile', AppRoutes.ubahProfil),
        _setting(Icons.notifications_outlined, 'Notification Settings', AppRoutes.pengaturanNotif),
        _setting(Icons.palette_outlined, 'Appearance', null),
        _setting(Icons.info_outline, 'About Taskly', null),
        const SizedBox(height: 4),
        _tombolKeluar(auth),
      ],
    );
  }

  /// Baris menu. `rute` null berarti fiturnya belum ada — barisnya tetap
  /// tampil tapi tidak bisa diklik, supaya tidak terkesan rusak.
  Widget _setting(IconData icon, String title, String? rute) {
    final aktif = rute != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: aktif ? () => Get.toNamed<void>(rute) : null,
        child: NeoCard(
          child: Row(
            children: [
              Icon(
                icon,
                color: aktif ? AppColors.primary : AppColors.muted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: aktif ? AppColors.ink : AppColors.muted,
                  ),
                ),
              ),
              if (aktif)
                const Icon(Icons.chevron_right)
              else
                const Text(
                  'Segera',
                  style: TextStyle(color: AppColors.muted, fontSize: 11),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Gaya tombolnya mengikuti tombol "Hapus Permanen" di layar Mata Kuliah:
  /// merah, tebal, sudut membulat. Dikasih konfirmasi dulu supaya tidak
  /// terklik tanpa sengaja.
  Widget _tombolKeluar(AuthController auth) => Obx(() {
        final sibuk = auth.sedangProses.value;

        return SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.redAccent.withValues(alpha: 0.6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppColors.ink, width: 2),
              ),
            ),
            onPressed: sibuk ? null : () => _konfirmasiKeluar(auth),
            icon: const Icon(Icons.logout, size: 20),
            label: const Text(
              'Keluar',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
            ),
          ),
        );
      });

  void _konfirmasiKeluar(AuthController auth) {
    final konteks = Get.context!;

    showDialog<void>(
      context: konteks,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.ink, width: 2),
        ),
        title: const Text(
          'Keluar dari Taskly?',
          style: TextStyle(fontWeight: FontWeight.w900, color: Colors.redAccent),
        ),
        content: const Text(
          'Kamu perlu memasukkan email dan kata sandi lagi untuk masuk. '
          'Data tugasmu tetap tersimpan di server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.bold),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: AppColors.ink, width: 1.5),
              ),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await auth.keluar();
              if (auth.sudahMasuk) return; // tidak jadi keluar
              Get.offAllNamed<void>(AppRoutes.masuk);
            },
            child: const Text('Keluar', style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }
}
