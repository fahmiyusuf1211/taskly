import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'controllers/auth_controller.dart';
import 'controllers/tugas_controller.dart';
import 'core/app_routes.dart';
import 'services/notif_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inisialisasi notifikasi lokal lebih awal (otomatis dilewati di Web).
  await NotifService.instance.inisialisasi();

  // AuthController lebih dulu: PintuMasuk (layar pertama) memakainya untuk
  // memutuskan apakah pengguna langsung masuk atau harus login.
  Get.put(AuthController());
  Get.put(TugasController());

  runApp(const TasklyApp());
}

class TasklyApp extends StatelessWidget {
  const TasklyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // GetMaterialApp dipakai supaya seluruh navigasi bisa lewat GetX
    // (rute terdaftar di lib/core/app_routes.dart). Tema dan konfigurasi
    // lain tetap sama persis dengan MaterialApp sebelumnya, jadi tampilan
    // tidak berubah sedikit pun.
    return GetMaterialApp(
      title: 'Taskly',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFFAF7F2),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0052CC),
          primary: const Color(0xFF0052CC),
          surface: const Color(0xFFFAF7F2),
        ),
        fontFamily: 'Roboto',
      ),
      // Halaman pertama adalah PintuMasuk: menentukan MainShell atau layar
      // masuk sesuai sesi yang tersimpan.
      initialRoute: AppRoutes.pembuka,
      getPages: AppRoutes.routes,
      // Fallback: kalau ada rute tak dikenal, tampilkan PintuMasuk
      // (bukan layar error), supaya deep-link yang salah tidak mematikan app.
      unknownRoute: GetPage<dynamic>(
        name: '/not-found',
        page: () => const PintuMasuk(),
      ),
    );
  }
}
