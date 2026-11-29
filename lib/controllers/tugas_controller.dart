import 'package:get/get.dart';

import '../models/mata_kuliah_model.dart';
import '../models/task_model.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';

class TugasController extends GetxController {
  TugasController({ApiService? apiService}) : _api = apiService ?? ApiService();

  final ApiService _api;

  final RxList<TaskModel> tugasList = <TaskModel>[].obs;
  final RxList<MataKuliahModel> mataKuliahList = <MataKuliahModel>[].obs;

  final RxBool isLoading = true.obs;
  final RxnString errorMessage = RxnString();

  /// Daftar tugas yang belum selesai, diurutkan dari skor prioritas tertinggi.
  List<TaskModel> get tugasPrioritas {
    final aktif = tugasList
        .where((t) => t.status != TaskStatus.completed)
        .toList();
    aktif.sort((a, b) => b.skorPrioritas.compareTo(a.skorPrioritas));
    return aktif;
  }

  @override
  void onInit() {
    super.onInit();
    muatDataAwal();
  }

  @override
  void onClose() {
    _api.close();
    super.onClose();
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
    } on ApiException catch (e) {
      errorMessage.value = e.message;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan tak terduga saat memuat data.';
    } finally {
      isLoading.value = false;
    }
  }

  String _statusToString(TaskStatus status) {
    switch (status) {
      case TaskStatus.todo:
        return 'todo';
      case TaskStatus.inProgress:
        return 'inProgress';
      case TaskStatus.completed:
        return 'completed';
    }
  }

  Future<void> toggleStatusTugas(TaskModel task) async {
    final statusLama = task.status;
    final statusBaruEnum = statusLama == TaskStatus.completed
        ? TaskStatus.todo
        : TaskStatus.completed;
    final statusBaruStr = _statusToString(statusBaruEnum);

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