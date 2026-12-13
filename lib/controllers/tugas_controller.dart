import 'package:get/get.dart';

import '../core/app_routes.dart';
import '../models/mata_kuliah_model.dart';
import '../models/task_model.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../services/notif_service.dart';
import 'auth_controller.dart';

class TugasController extends GetxController {
  TugasController({ApiService? apiService, NotifService? notifService})
      : _api = apiService ?? ApiService(),
        _notif = notifService ?? NotifService.instance;

  final ApiService _api;
  final NotifService _notif;

  final RxList<TaskModel> tugasList = <TaskModel>[].obs;
  final RxList<MataKuliahModel> mataKuliahList = <MataKuliahModel>[].obs;

  final RxBool isLoading = true.obs;
  final RxnString errorMessage = RxnString();

  @override
  void onInit() {
    super.onInit();

    // Data baru boleh dimuat kalau sudah masuk. Tanpa penjagaan ini, controller
    // menembak /api/tugas sebelum pengguna login dan dijawab 401 — dan karena
    // controller ini dibuat sekali di main(), pemuatannya juga jadi terlalu
    // dini untuk pengguna yang baru masuk kemudian.
    //
    // Kalau sudah masuk (mis. aplikasi dibuka kembali dengan sesi tersimpan),
    // pemuatannya dijalankan seperti biasa.
    if (Get.isRegistered<AuthController>() && Get.find<AuthController>().sudahMasuk) {
      muatDataAwal();
    } else {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    _api.close();
    super.onClose();
  }

  /// Membersihkan data yang dipegang lalu memuat ulang dari server.
  ///
  /// Dipanggil setelah berhasil masuk. Wajib, karena [TugasController] dibuat
  /// sekali saat aplikasi dijalankan dan [onInit] sengaja tidak memuat apa pun
  /// selama pengguna belum masuk.
  ///
  /// `isLoading` di-set true lebih dulu supaya layar menampilkan indikator,
  /// bukan daftar kosong — kalau tidak, pengguna melihat "Belum ada tugas"
  /// sekejap padahal datanya masih dalam perjalanan.
  Future<void> muatUntukPenggunaBaru() async {
    isLoading.value = true;
    tugasList.clear();
    mataKuliahList.clear();
    errorMessage.value = null;
    await muatDataAwal();
  }

  Future<void> muatDataAwal() async {
    isLoading.value = true;
    errorMessage.value = null;

    try {
      final hasil = await Future.wait([
        _api.getMataKuliah(),
        _api.getTugas(),
      ]);

      mataKuliahList.assignAll(hasil[0] as List<MataKuliahModel>);
      tugasList.assignAll(hasil[1] as List<TaskModel>);
      await _notif.sinkronkanSemua(tugasList);
    } on ApiException catch (e) {
      // 401 = sesi tidak berlaku lagi (kedaluwarsa atau dicabut dari perangkat
      // lain). Tidak ada gunanya menampilkan pesan error di layar data —
      // pengguna dikembalikan ke layar masuk untuk memasukkan sandi lagi.
      if (e.isUnauthorized) {
        await Get.find<AuthController>().sesiHabis();
        Get.offAllNamed<void>(AppRoutes.masuk);
        return;
      }
      errorMessage.value = e.message;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan tak terduga saat memuat data.';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> toggleStatusTugas(TaskModel task) async {
    final statusLama = task.status;
    final statusBaruEnum = statusLama == TaskStatus.completed
        ? TaskStatus.todo
        : TaskStatus.completed;
    final statusBaruStr = TaskModel.statusToString(statusBaruEnum);

    // Optimistic update: perbarui UI lebih dulu agar terasa responsif
    final index = tugasList.indexWhere((t) => t.id == task.id);
    if (index != -1) {
      tugasList[index] = tugasList[index].copyWith(status: statusBaruEnum);
    }

    try {
      final terbaru = await _api.patchTugas(task.id, status: statusBaruStr);
      final idxTerbaru = tugasList.indexWhere((t) => t.id == terbaru.id);
      if (idxTerbaru != -1) {
        tugasList[idxTerbaru] = terbaru;
      }
      await _notif.jadwalkanUntukTugas(terbaru);
    } on ApiException catch (e) {
      // Kembalikan status semula jika server gagal
      final idxGagal = tugasList.indexWhere((t) => t.id == task.id);
      if (idxGagal != -1) {
        tugasList[idxGagal] = tugasList[idxGagal].copyWith(status: statusLama);
      }
      Get.snackbar('Gagal', e.message);
    } catch (_) {
      final idxGagal = tugasList.indexWhere((t) => t.id == task.id);
      if (idxGagal != -1) {
        tugasList[idxGagal] = tugasList[idxGagal].copyWith(status: statusLama);
      }
      Get.snackbar('Gagal', 'Tidak dapat memperbarui status tugas.');
    }
  }

  Future<void> tambahTugas(TaskModel task) async {
    try {
      final baru = await _api.createTugas(task);
      tugasList.insert(0, baru);
      await _notif.jadwalkanUntukTugas(baru);
    } on ApiException catch (e) {
      Get.snackbar('Gagal Menambah Tugas', e.message);
      rethrow;
    } catch (_) {
      Get.snackbar('Gagal Menambah Tugas', 'Terjadi kesalahan saat menyimpan tugas baru.');
      rethrow;
    }
  }

  Future<void> updateTugas(TaskModel updated) async {
    try {
      final hasil = await _api.updateTugas(updated);
      final index = tugasList.indexWhere((t) => t.id == hasil.id);
      if (index != -1) {
        tugasList[index] = hasil;
      }
      await _notif.jadwalkanUntukTugas(hasil);
    } on ApiException catch (e) {
      Get.snackbar('Gagal Mengubah Tugas', e.message);
      rethrow;
    } catch (_) {
      Get.snackbar('Gagal Mengubah Tugas', 'Terjadi kesalahan saat memperbarui tugas.');
      rethrow;
    }
  }

  Future<void> hapusTugas(String id) async {
    try {
      await _api.deleteTugas(id);
      tugasList.removeWhere((t) => t.id == id);
      await _notif.batalkanUntukTugas(id);
    } on ApiException catch (e) {
      Get.snackbar('Gagal Menghapus Tugas', e.message);
      rethrow;
    } catch (_) {
      Get.snackbar('Gagal Menghapus Tugas', 'Terjadi kesalahan saat menghapus tugas.');
      rethrow;
    }
  }

  Future<void> tambahMataKuliah(MataKuliahModel mk) async {
    try {
      final baru = await _api.createMataKuliah(nama: mk.nama, sks: mk.sks);
      mataKuliahList.add(baru);
    } on ApiException catch (e) {
      Get.snackbar('Gagal Menambah Mata Kuliah', e.message);
      rethrow;
    } catch (_) {
      Get.snackbar('Gagal Menambah Mata Kuliah', 'Terjadi kesalahan saat menyimpan mata kuliah.');
      rethrow;
    }
  }

  Future<void> updateMataKuliah(MataKuliahModel updated) async {
    try {
      final hasil = await _api.updateMataKuliah(updated);
      final index = mataKuliahList.indexWhere((mk) => mk.id == hasil.id);
      if (index != -1) {
        mataKuliahList[index] = hasil;
        for (var i = 0; i < tugasList.length; i++) {
          if (tugasList[i].mataKuliah.id == hasil.id) {
            tugasList[i] = tugasList[i].copyWith(mataKuliah: hasil);
          }
        }
      }
    } on ApiException catch (e) {
      Get.snackbar('Gagal Mengubah Mata Kuliah', e.message);
      rethrow;
    } catch (_) {
      Get.snackbar('Gagal Mengubah Mata Kuliah', 'Terjadi kesalahan saat memperbarui mata kuliah.');
      rethrow;
    }
  }

  Future<void> hapusMataKuliah(String id) async {
    try {
      final jumlahTugasTerhapus = await _api.deleteMataKuliah(id);
      mataKuliahList.removeWhere((mk) => mk.id == id);
      tugasList.removeWhere((t) => t.mataKuliah.id == id);
      await _notif.sinkronkanSemua(tugasList);
      if (jumlahTugasTerhapus > 0) {
        Get.snackbar(
          'Mata Kuliah Dihapus',
          '$jumlahTugasTerhapus tugas terkait ikut terhapus.',
        );
      }
    } on ApiException catch (e) {
      Get.snackbar('Gagal Menghapus Mata Kuliah', e.message);
      rethrow;
    } catch (_) {
      Get.snackbar('Gagal Menghapus Mata Kuliah', 'Terjadi kesalahan saat menghapus mata kuliah.');
      rethrow;
    }
  }
}