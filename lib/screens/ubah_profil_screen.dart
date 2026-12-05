import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../core/app_colors.dart';
import '../widgets/neo_card.dart';

/// Halaman untuk mengubah profil sendiri.
///
/// Yang bisa diubah baru nama tampilan. Email sengaja hanya ditampilkan:
/// ia dipakai sebagai identitas untuk masuk, jadi mengubahnya butuh
/// verifikasi pemilik alamat yang belum ada di server.
class UbahProfilScreen extends StatefulWidget {
  const UbahProfilScreen({super.key});

  @override
  State<UbahProfilScreen> createState() => _UbahProfilScreenState();
}

class _UbahProfilScreenState extends State<UbahProfilScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nama = TextEditingController();
  late final AuthController _auth;

  @override
  void initState() {
    super.initState();
    _auth = Get.find<AuthController>();
    _nama.text = _auth.pengguna.value?.nama ?? '';
  }

  @override
  void dispose() {
    _nama.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;

    final berhasil = await _auth.ubahNama(_nama.text.trim());
    if (!mounted) return;

    if (!berhasil) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_auth.pesanGagal.value ?? 'Gagal menyimpan perubahan.'),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profil berhasil diperbarui.')),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final email = _auth.pengguna.value?.email ?? '-';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text(
          'Ubah Profil',
          style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.ink),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
          children: [
            _field('Nama Tampilan', _nama, 'Nama yang muncul di aplikasi'),
            const SizedBox(height: 4),

            // Email hanya bisa dibaca. Ditampilkan supaya pengguna tahu
            // identitas mana yang sedang dipakai, bukan sebagai kolom isian.
            const Text('Email / Nama Pengguna',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            const SizedBox(height: 8),
            NeoCard(
              color: AppColors.surfaceBlue,
              child: Row(
                children: [
                  const Icon(Icons.lock_outline, size: 18, color: AppColors.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(email, style: const TextStyle(color: AppColors.muted)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Email dipakai untuk masuk, jadi belum bisa diubah dari sini.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),

            const SizedBox(height: 24),
            Obx(() {
              final sibuk = _auth.sedangProses.value;

              return SizedBox(
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: AppColors.ink, width: 2),
                    ),
                  ),
                  onPressed: sibuk ? null : _simpan,
                  child: sibuk
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Simpan Perubahan',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                        ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _field(String label, TextEditingController controller, String hint) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              hintText: hint,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.ink, width: 1.5),
              ),
            ),
            validator: (v) {
              final isi = v?.trim() ?? '';
              if (isi.isEmpty) return 'Nama wajib diisi';
              if (isi.length > 100) return 'Nama maksimal 100 karakter';
              return null;
            },
          ),
        ],
      ),
    );
  }
}
