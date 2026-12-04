import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../controllers/tugas_controller.dart';
import '../core/app_colors.dart';
import '../core/app_routes.dart';
import '../core/config.dart';
import '../services/google_auth.dart';
import '../services/google_web.dart';
import '../widgets/neo_card.dart';

/// Layar masuk dan daftar.
///
/// Sengaja satu layar dengan dua mode, bukan dua halaman terpisah: isiannya
/// hampir sama (identitas + kata sandi; daftar menambah nama), sehingga
/// memisahkannya cuma menggandakan tata letak yang sama.
///
/// Setelah berhasil, [MainShell] dibuka dengan `Get.offAllNamed` supaya tombol
/// kembali tidak mengembalikan pengguna ke layar masuk.
class MasukScreen extends StatefulWidget {
  const MasukScreen({super.key});

  @override
  State<MasukScreen> createState() => _MasukScreenState();
}

class _MasukScreenState extends State<MasukScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identitas = TextEditingController();
  final _nama = TextEditingController();
  final _sandi = TextEditingController();

  final _auth = Get.find<AuthController>();

  /// false = mode masuk, true = mode daftar.
  bool _modeDaftar = false;
  bool _sandiTerlihat = false;

  /// Di web, tombolnya digambar Google Identity Services sendiri dan idToken
  /// dikirim balik lewat callback (lihat `services/google_web.dart`). Di
  /// Android null, dan layar memakai tombol biasa + [GoogleAuth.ambilIdToken].
  Widget? _tombolGoogleWeb;

  @override
  void initState() {
    super.initState();
    if (!ApiConfig.googleAktif) return;
    _tombolGoogleWeb = tombolGoogleBawaan(saatIdToken: _masukDenganIdToken);
  }

  @override
  void dispose() {
    _identitas.dispose();
    _nama.dispose();
    _sandi.dispose();
    super.dispose();
  }

  void _gantiMode(bool daftar) {
    setState(() => _modeDaftar = daftar);
    _auth.bersihkanPesan();
  }

  void _kirim() {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    final identitas = _identitas.text.trim();
    final sandi = _sandi.text;

    Future<bool> aksi = _modeDaftar
        ? _auth.daftar(email: identitas, nama: _nama.text.trim(), password: sandi)
        : _auth.masuk(email: identitas, password: sandi);

    aksi.then((berhasil) => _masukKeAplikasi(berhasil));
  }

  Future<void> _masukDemo() async {
    FocusScope.of(context).unfocus();
    _masukKeAplikasi(await _auth.masukSebagaiDemo());
  }

  /// Setelah masuk, data tugas milik pengguna dimuat lebih dulu, baru layar
  /// utama dibuka — supaya tidak ada sekejap daftar kosong yang menyesatkan.
  Future<void> _masukKeAplikasi(bool berhasil) async {
    if (!berhasil || !mounted) return;
    await Get.find<TugasController>().muatUntukPenggunaBaru();
    if (!mounted) return;
    Get.offAllNamed<void>(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
            child: ConstrainedBox(
              // Di layar lebar (versi web) kolomnya jangan melar selebar jendela.
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _kepala(),
                    const SizedBox(height: 26),
                    _pilihanMode(),
                    const SizedBox(height: 18),
                    _isian(),
                    const SizedBox(height: 22),
                    _tombolUtama(),
                    if (ApiConfig.googleAktif) ...[
                      const SizedBox(height: 12),
                      _tombolGoogle(),
                    ],
                    const SizedBox(height: 14),
                    _pemisah(),
                    const SizedBox(height: 14),
                    _tombolDemo(),
                    const SizedBox(height: 20),
                    _catatanDemo(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _kepala() => Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.ink, width: 2.5),
              boxShadow: const [BoxShadow(color: AppColors.ink, offset: Offset(3, 3))],
            ),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 38),
          ),
          const SizedBox(height: 16),
          const Text(
            'Taskly',
            style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: AppColors.ink),
          ),
          const SizedBox(height: 6),
          Text(
            _modeDaftar
                ? 'Buat akun untuk mulai mencatat tugasmu.'
                : 'Masuk untuk melanjutkan mencatat tugasmu.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
        ],
      );

  Widget _pilihanMode() => SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('Masuk')),
          ButtonSegment(value: true, label: Text('Daftar')),
        ],
        selected: {_modeDaftar},
        showSelectedIcon: false,
        style: ButtonStyle(
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
          ),
          side: const WidgetStatePropertyAll(BorderSide(color: AppColors.ink, width: 2)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        onSelectionChanged: _auth.sedangProses.value
            ? null
            : (pilihan) => _gantiMode(pilihan.first),
      );

  Widget _isian() => NeoCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_modeDaftar) ...[
              _label('Nama'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _nama,
                textInputAction: TextInputAction.next,
                decoration: _gayaIsian('Nama yang ditampilkan di beranda'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
              ),
              const SizedBox(height: 18),
            ],
            _label('Email atau nama pengguna'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _identitas,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              decoration: _gayaIsian('contoh@kampus.ac.id atau fahmi'),
              validator: (v) {
                final isi = v?.trim() ?? '';
                if (isi.isEmpty) return 'Wajib diisi';
                if (isi.length < 3) return 'Minimal 3 karakter';
                // Pesan ini mengikuti aturan server: kalau ada '@', bentuknya
                // harus seperti email; kalau tidak, dianggap nama pengguna.
                if (isi.contains('@') && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(isi)) {
                  return 'Format email tidak valid';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),
            _label('Kata Sandi'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _sandi,
              obscureText: !_sandiTerlihat,
              onFieldSubmitted: (_) => _kirim(),
              decoration: _gayaIsian('Minimal 6 karakter').copyWith(
                suffixIcon: IconButton(
                  tooltip: _sandiTerlihat ? 'Sembunyikan' : 'Tampilkan',
                  icon: Icon(
                    _sandiTerlihat ? Icons.visibility_off : Icons.visibility,
                    color: AppColors.muted,
                  ),
                  onPressed: () => setState(() => _sandiTerlihat = !_sandiTerlihat),
                ),
              ),
              validator: (v) {
                final isi = v ?? '';
                if (isi.isEmpty) return 'Wajib diisi';
                if (_modeDaftar && isi.length < 6) return 'Minimal 6 karakter';
                return null;
              },
            ),
            const SizedBox(height: 14),
            _pesanGagal(),
          ],
        ),
      );

  Widget _label(String teks) => Text(
        teks,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
      );

  InputDecoration _gayaIsian(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.muted, fontSize: 13),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.ink, width: 1.5),
        ),
      );

  /// Pesan kegagalan dari server — mis. "Email atau kata sandi salah".
  Widget _pesanGagal() => Obx(() {
        final pesan = _auth.pesanGagal.value;
        if (pesan == null) return const SizedBox.shrink();

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.coral,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.ink, width: 1.5),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_outline, size: 18, color: AppColors.ink),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  pesan,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
            ],
          ),
        );
      });

  Widget _tombolUtama() => Obx(() {
        final sibuk = _auth.sedangProses.value;

        return SizedBox(
          height: 54,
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
            onPressed: sibuk ? null : _kirim,
            child: sibuk
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                  )
                : Text(
                    _modeDaftar ? 'Buat Akun' : 'Masuk',
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  ),
          ),
        );
      });

  /// Tombol masuk lewat Google.
  ///
  /// Di web, tombolnya digambar Google Identity Services sendiri — bentuk dan
  /// teksnya diatur Google, tidak bisa ditiru dengan widget biasa, dan wajib
  /// begitu karena `authenticate()` tidak ada di browser.
  ///
  /// Di Android/iOS tetap tombol biasa yang membuka pemilih akun.
  Widget _tombolGoogle() {
    // Di web tombolnya digambar Google sendiri; tidak ada observable yang perlu
    // dipantau, dan membungkusnya dengan Obx justru membuat GetX melempar
    // "improper use of a GetX" lalu menggantinya dengan kotak error.
    final web = _tombolGoogleWeb;
    if (web != null) return web;

    return Obx(() {
      final sibuk = _auth.sedangProses.value;

      return SizedBox(
        height: 52,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: AppColors.ink,
            side: const BorderSide(color: AppColors.ink, width: 2),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: sibuk ? null : _masukGoogle,
          icon: const Icon(Icons.g_mobiledata_rounded, size: 30),
          label: const Text(
            'Masuk dengan Google',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
          ),
        ),
      );
    });
  }

  Future<void> _masukGoogle() async {
    FocusScope.of(context).unfocus();
    _masukKeAplikasi(await _auth.masukGoogle());
  }

  /// Dipakai hanya di web: token datang dari tombol Google, bukan dari
  /// [GoogleAuth.ambilIdToken].
  Future<void> _masukDenganIdToken(String idToken) async {
    FocusScope.of(context).unfocus();
    _masukKeAplikasi(await _auth.masukGoogleDenganToken(idToken));
  }

  Widget _pemisah() => Row(
        children: [
          const Expanded(child: Divider(color: AppColors.ink, thickness: 1.2)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'atau',
              style: TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
          const Expanded(child: Divider(color: AppColors.ink, thickness: 1.2)),
        ],
      );

  /// Satu tombol untuk masuk sebagai akun demo — supaya mencoba aplikasi tidak
  /// perlu mengisi formulir dulu.
  Widget _tombolDemo() => Obx(() {
        final sibuk = _auth.sedangProses.value;

        return SizedBox(
          height: 52,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              backgroundColor: AppColors.yellow,
              foregroundColor: AppColors.ink,
              side: const BorderSide(color: AppColors.ink, width: 2),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: sibuk ? null : _masukDemo,
            icon: const Icon(Icons.bolt_rounded, size: 20),
            label: const Text(
              'Masuk sebagai akun demo',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
            ),
          ),
        );
      });

  Widget _catatanDemo() => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 16, color: AppColors.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Akun demo sudah berisi contoh mata kuliah dan tugas. '
              'Data akunmu sendiri terpisah dari akun lain.',
              style: const TextStyle(color: AppColors.muted, fontSize: 11, height: 1.4),
            ),
          ),
        ],
      );
}
