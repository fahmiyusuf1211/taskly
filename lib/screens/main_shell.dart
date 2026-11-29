import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/tugas_controller.dart';
import '../core/app_colors.dart';
import '../core/app_routes.dart';
import '../models/mata_kuliah_model.dart';
import '../models/task_model.dart';
import 'dashboard_screen.dart';
import 'profile_screen.dart';
import 'schedule_screen.dart';
import 'statistics_screen.dart';
import 'tasks_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final TugasController _c = Get.find<TugasController>();
  int _index = 0;

  // Placeholder handler untuk tahap 1; akan disambungkan ke TugasController
  // pada langkah berikutnya sesuai urutan README-MIGRASI.md.
  Future<void> _addMataKuliah(MataKuliahModel mk) => _c.tambahMataKuliah(mk);
  Future<void> _updateMataKuliah(MataKuliahModel updated) =>
      _c.updateMataKuliah(updated);
  Future<void> _deleteMataKuliah(String id) => _c.hapusMataKuliah(id);
  Future<void> _addTask(TaskModel task) => _c.tambahTugas(task);
  Future<void> _updateTask(TaskModel updated) => _c.updateTugas(updated);
  Future<void> _deleteTask(String id) => _c.hapusTugas(id);
  Future<void> _toggleTaskStatus(TaskModel task) => _c.toggleStatusTugas(task);

  void _openMataKuliah() {
    Get.toNamed<void>(
      AppRoutes.mataKuliah,
      arguments: MataKuliahArgs(
        mataKuliahList: List<MataKuliahModel>.of(_c.mataKuliahList),
        tasks: List<TaskModel>.of(_c.tugasList),
        onAddMataKuliah: _addMataKuliah,
        onUpdateMataKuliah: _updateMataKuliah,
        onDeleteMataKuliah: _deleteMataKuliah,
      ),
    );
  }

  Widget _buildBody() {
    if (_c.isLoading.value) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_c.errorMessage.value != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off, size: 48, color: AppColors.muted),
              const SizedBox(height: 12),
              Text(_c.errorMessage.value!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _c.muatDataAwal,
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (_c.tugasList.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.task_alt, size: 48, color: AppColors.muted),
            SizedBox(height: 12),
            Text('Belum ada tugas.'),
            SizedBox(height: 8),
            Text(
              'Tekan tombol Tambah untuk membuat yang pertama.',
              style: TextStyle(color: AppColors.muted),
            ),
          ],
        ),
      );
    }

    final currentTasks = List<TaskModel>.of(_c.tugasList);
    final currentMataKuliah = List<MataKuliahModel>.of(_c.mataKuliahList);

    final pages = [
      DashboardScreen(
        tasks: currentTasks,
        onNavigate: (i) => setState(() => _index = i),
        onTaskChanged: _toggleTaskStatus,
      ),
      TasksScreen(
        tasks: currentTasks,
        mataKuliahList: currentMataKuliah,
        onAdd: _addTask,
        onUpdate: _updateTask,
        onDelete: _deleteTask,
        onTaskChanged: _toggleTaskStatus,
      ),
      ScheduleScreen(
        onManageMataKuliah: _openMataKuliah,
      ),
      StatisticsScreen(tasks: currentTasks),
      const ProfileScreen(),
    ];

    return IndexedStack(index: _index, children: pages);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(child: Obx(_buildBody)),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.ink, width: 2)),
        ),
        child: NavigationBar(
          height: 68,
          selectedIndex: _index,
          backgroundColor: Colors.white,
          indicatorColor: const Color(0xFFDCEAFF),
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.checklist_outlined),
              selectedIcon: Icon(Icons.checklist),
              label: 'Tasks',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: 'Schedule',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart),
              label: 'Stats',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}