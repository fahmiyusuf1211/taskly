# Taskly

Aplikasi mobile Flutter untuk memantau dan memprioritaskan tugas perkuliahan
berdasarkan bobot mata kuliah (SKS), tingkat pemahaman materi, dan sisa waktu menuju deadline.

> **Masalah yang diselesaikan:** Mahasiswa tidak kekurangan daftar tugas. Yang tidak ada
> adalah cara menentukan mana yang harus dikerjakan lebih dulu — karena deadline terdekat
> belum tentu yang paling penting.

Dibuat untuk memenuhi **Ujian Akhir Semester (UAS) Praktikum Mobile Programming (Kelompok 4)**.

---

## 🔗 Coba Langsung

| | |
| --- | --- |
| **Versi web** | <https://taskly.mugtea.my.id> — buka di browser, tidak perlu install |
| **Unduh APK** | [Halaman Releases](https://github.com/mug31/taskly/releases/latest) — pilih `taskly_v1.0.0_arm64-v8a.apk` untuk HP Android modern |

Keduanya tersambung ke backend yang sama, jadi akun yang dibuat di web bisa dipakai di APK.

**Akun demo** (sudah berisi contoh mata kuliah dan tugas):

```
email    : demo@taskly.test
password : demo-taskly
```

Atau pakai tombol **Masuk sebagai akun demo**. Tersedia juga **login Google** di
Android maupun web — data tiap akun terpisah.

### 📥 Cara mengunduh APK

APK-nya tidak disimpan di dalam repo, tapi di tab **Releases**:

1. Buka **[halaman Releases](https://github.com/mug31/taskly/releases/latest)**
   (atau klik tab **Releases** di sidebar kanan halaman repo ini).
2. Pada rilis terbaru, buka bagian **Assets**.
3. Unduh **`taskly_v1.0.0_arm64-v8a.apk`** — itu yang dipakai hampir semua HP Android
   sekarang. Kalau HP-nya sudah tua (32-bit), pakai `taskly_v1.0.0_armeabi-v7a.apk`.
4. Buka berkas yang sudah diunduh, lalu izinkan **"Install unknown apps"** saat diminta.

Tidak perlu akun GitHub untuk mengunduh — tombolnya langsung bisa diklik.



---

## 👥 Tim Pengembang (Kelompok 4)

1. **Muhammad Nailul Ghufron Majid** (240605110160) — *Halaman Tulis, Validasi Form, & Operasi CRUD (Mata Kuliah & Form Tugas)*
2. **Mukti Baskara** (240605110182) — *Fondasi Sistem, Data Layer, REST API/Supabase, Model JSON & Routing*
3. **Fahmi Yusuf** (240605110072) — *Halaman Baca, TugasController & Logika Prioritas*

Detail pembagian tugas dapat dilihat pada [`jobdesk.md`](jobdesk.md).

---

## 💡 Masalah & Landasan Kebutuhan

Tugas dari beberapa mata kuliah datang hampir bersamaan dengan deadline yang berdekatan.
Aplikasi to-do list biasa hanya menampilkan daftar itu apa adanya, urut sesuai waktu
ditambahkan atau sesuai tanggal deadline. Akibatnya:

- **Deadline terdekat belum tentu yang paling penting.** Tugas ringan dari mata kuliah
  2 SKS bisa menutupi tugas berat dari mata kuliah 4 SKS yang sebenarnya lebih menentukan nilai.
- **Yang paling mendesak justru sering terlewat**, karena yang paling dekat tanggalnya
  belum tentu yang paling besar bobotnya.
- **Mahasiswa mengerjakan berdasarkan urutan yang terasa mendesak**, bukan yang terukur.
  Keputusan diambil pakai perasaan, bukan angka objektif.

### Sasaran Pengguna

| Aspek | Keterangan |
| --- | --- |
| **Siapa** | Mahasiswa aktif yang mengambil 5–8 mata kuliah per semester |
| **Kondisi** | Menerima tugas dari banyak mata kuliah dengan deadline berdekatan |
| **Kebiasaan sekarang** | Mencatat di buku, Google Tasks, atau grup WhatsApp — semuanya berupa daftar tanpa bobot |
| **Yang dibutuhkan** | Urutan pengerjaan yang bisa dipertanggungjawabkan, bukan sekadar daftar |
| **Kemampuan teknis** | Terbiasa aplikasi mobile sehari-hari, tidak perlu dipandu |

---

## 🧮 Solusi & Formula Prioritas Terukur

Aplikasi ini tidak sekadar menambah daftar tugas baru. Yang ditambahkan adalah **satu angka terukur yang menjawab "kerjakan yang mana dulu"**, dihitung dari tiga hal yang menentukan mendesak atau tidaknya sebuah tugas:

$$\text{skor} = \frac{\text{sks} \times (6 - \text{pemahaman})}{\text{sisa\_hari}}$$

| Masalah | Variabel Rumus | Akibatnya pada Daftar Tugas |
| --- | --- | --- |
| Deadline terdekat belum tentu paling penting | `sks` (bobot mata kuliah 1–6) | Tugas dari mata kuliah berbobot besar naik peringkat, tidak tenggelam oleh tugas ringan |
| Tugas berat justru yang belum dipahami | `pemahaman` (skala 1–5) | Tugas yang materinya belum dikuasai naik peringkat (makin rendah pemahaman, makin mendesak) |
| Yang mendesak sering terlewat | `sisa_hari` (pembagi) | Semakin dekat deadline, skor naik eksponensial. Sisa 1 hari mengalahkan sisa 14 hari |
| Urutan ditentukan perasaan | Diurutkan menurun berdasarkan skor | Urutan bisa dipertanggungjawabkan secara logis dan matematis |

### Jangkar Kognitif Pemahaman (Skala 1–5)

Tiap angka memiliki definisi tetap yang ditampilkan langsung di formulir aplikasi saat pengguna memilih tombol pemahaman:

| Nilai | Label Tombol | Arti Lengkap di Aplikasi |
| :---: | :--- | :--- |
| **1** | Belum tersentuh | Belum buka materi atau baca soalnya sama sekali |
| **2** | Masih bingung | Sudah baca sekilas, tapi belum menangkap intinya |
| **3** | Paham konsep | Mengerti teorinya, belum bisa mengerjakan sendiri |
| **4** | Bisa, perlu contekan | Bisa mengerjakan, masih perlu buka referensi |
| **5** | Sudah lancar | Bisa mengerjakan tanpa bantuan |

### Badge Urgensi Real-Time

Setiap tugas menampilkan lencana urgensi dinamis berbasis ambang batas:
* 🟥 **KRITIS** — Sisa hari $\le 1$ atau $\text{skor} \ge 6.0$ (Mengerjakan hal lain lebih dulu berisiko kehilangan nilai besar).
* 🟨 **DEKAT** — Sisa hari 2–3 hari atau $\text{skor} \ge 3.0$ (Perlu masuk rencana pengerjaan minggu ini).
* 🟩 **SANTAI** — Sisa hari aman dengan skor terkontrol (Masih aman, tetap dalam pemantauan).

---

## 🔔 Pengingat Notifikasi Lokal

Taskly mendukung pengingat deadline lokal menggunakan `flutter_local_notifications` + `timezone` (tanpa Firebase dan tanpa membebani backend):

- **Jadwal default:** pengingat **H-3**, **H-1**, dan **Hari-H** pukul **08:00** waktu lokal perangkat, khusus untuk tugas yang statusnya belum `completed`.
- **Tetap berjalan saat offline & aplikasi tertutup:** di Android dijadwalkan lewat `AlarmManager` (`inexactAllowWhileIdle`) lengkap dengan receiver `BOOT_COMPLETED` agar tetap aktif setelah HP di-restart.
- **Pengaturan di aplikasi:** dapat diakses dari **Profile → Notification Settings** atau **ikon lonceng di Dashboard** (`/profil/notifikasi`) untuk mengaktifkan/menonaktifkan pengingat, memilih H-3 / H-1 / Hari-H, mengatur jam pengingat, dan mengirim **Notifikasi Tes**.
- **Sinkronisasi otomatis:** jadwal diperbarui saat tugas dimuat, ditambah, diubah, dihapus, atau ditandai selesai, serta dibatalkan seluruhnya saat **logout / sesi habis (401)**.
- **Catatan platform:** fitur alarm latar belakang aktif di **Android & iOS**. Pada **versi Web**, panggilan notifikasi latar belakang dilewati secara aman agar build web tetap berjalan normal.

---

## 📱 Tangkapan Layar Aplikasi

Bukan sekadar rancangan: potret aplikasi yang benar-benar berjalan (dibangun dari
`main.dart` versi terbaru, dijalankan di emulator Android, terhubung ke backend
produksi).

### Versi web

<img src="docs/screenshots/web_login.jpg" width="620" alt="Layar masuk versi web">

Halaman masuk di <https://taskly.mugtea.my.id> — kode Flutter yang sama, dirender ke
browser. Tombol **Lanjutkan dengan Google** memakai Google Identity Services resmi.

### Versi Android

<table>
<tr>
<td align="center" width="25%"><img src="docs/screenshots/0_login.jpg" width="200" alt="Layar masuk"><br><b>Masuk / Daftar</b><br><sub>Email atau nama pengguna, sesi tersimpan</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/1_home.jpg" width="200" alt="Beranda"><br><b>Beranda</b><br><sub>Progres penyelesaian &amp; tugas mendesak</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/2_tasks.jpg" width="200" alt="Daftar tugas"><br><b>Daftar Tugas</b><br><sub>Terurut skor + chip filter status</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/3_detail.jpg" width="200" alt="Detail tugas"><br><b>Detail Tugas</b><br><sub>Countdown, breakdown skor, status</sub></td>
</tr>
<tr>
<td align="center" width="25%"><img src="docs/screenshots/4_form.jpg" width="200" alt="Form tambah tugas"><br><b>Tambah / Ubah Tugas</b><br><sub>Matkul, deadline, skala pemahaman 1–5</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/5_schedule.jpg" width="200" alt="Jadwal"><br><b>Jadwal &amp; Mata Kuliah</b><br><sub>Preview agenda + kelola bobot SKS</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/6_stats.jpg" width="200" alt="Statistik"><br><b>Statistik</b><br><sub>Rasio penyelesaian tugas</sub></td>
<td align="center" width="25%"><img src="docs/screenshots/7_profile.jpg" width="200" alt="Profil"><br><b>Profil</b><br><sub>Identitas akun &amp; keluar</sub></td>
</tr>
</table>

> Tangkapan layar memakai akun demo (`demo@taskly.test`). Semua gambar diambil
> dari aplikasi berjalan, bukan mockup.

---

## 🎨 Rancangan Antarmuka (Wireframe & Desain Neo-Brutalism)

Aplikasi mengadopsi estetika antarmuka **Neo-Brutalism** (`NeoCard`, border tebal kontras `2px`, solid offset shadow `Offset(3,3)`, dan palet warna energetik) yang mengadaptasi rancangan wireframe 4 halaman utama:

<table>
<tr>
<td width="300" valign="top"><img src="design/p1.png" width="280" alt="Wireframe Halaman Daftar Tugas"></td>
<td valign="top">

### 1. Daftar Tugas (`/` & `/tasks`)
Halaman utama yang langsung menjawab pertanyaan *"kerjain yang mana dulu?"*.
- Kartu tugas diurutkan menurun secara otomatis berdasarkan `skorPrioritas`.
- Tiap kartu memuat nama mata kuliah, bobot SKS, sisa hari, label pemahaman, dan badge urgensi (**KRITIS**, **DEKAT**, **SANTAI**).
- Tombol `+` membuka form penambahan tugas.

</td>
</tr>

<tr>
<td width="300" valign="top"><img src="design/p2.png" width="280" alt="Wireframe Form Tugas"></td>
<td valign="top">

### 2. Tambah / Ubah Tugas (`/form`)
Formulir ganda untuk membuat tugas baru maupun memperbarui tugas yang sudah ada.
- Mata kuliah dipilih dari *Dropdown* daftar mata kuliah tersimpan (agar bobot SKS terikat pasti).
- Pemilih tanggal deadline via *DatePicker*.
- Pemilih skala pemahaman interaktif dengan 5 tombol angka `[1] [2] [3] [4] [5]` disertai teks penjelasan dinamis.
- Validasi form ketat dan tombol hapus tugas (pada mode edit).

</td>
</tr>

<tr>
<td width="300" valign="top"><img src="design/p3.png" width="280" alt="Wireframe Detail Tugas"></td>
<td valign="top">

### 3. Detail Tugas (`/detail`)
Dibuka saat kartu tugas diketuk.
- Angka besar *countdown* sisa hari menuju deadline.
- Rincian tabel: mata kuliah, bobot SKS, pemahaman materi, skor prioritas, deskripsi lengkap, dan status.
- Aksi ganti status pengerjaan cepat (**Belum / Proses / Selesai** — sama dengan chip filter di daftar tugas) dan tombol edit/hapus.

</td>
</tr>

<tr>
<td width="300" valign="top"><img src="design/p4.png" width="280" alt="Wireframe CRUD Mata Kuliah"></td>
<td valign="top">

### 4. Kelola Mata Kuliah (`/mata-kuliah` atau Tab Matkul)
Halaman pengelola entitas bobot SKS sebagai pembilang rumus prioritas.
- Menampilkan daftar mata kuliah beserta bobot SKS (1–6) dan jumlah tugas terikat.
- Formulir popup tambah dan ubah mata kuliah.
- Fitur hapus mata kuliah dengan konfirmasi bahaya penghapusan berantai (*Cascade Delete*).

</td>
</tr>
</table>

---

## 🏛️ Struktur Arsitektur Berkas

```
lib/
├── core/
│   └── app_colors.dart         // Palet warna resmi Neo-Brutalism
├── models/
│   ├── mata_kuliah_model.dart  // Model entitas Mata Kuliah (id, nama, sks)
│   ├── pemahaman.dart          // Definisi skala 1-5, label, dan fungsi bobot
│   └── task_model.dart         // Model Tugas, getter skorPrioritas, dan urgensi
├── screens/
│   ├── main_shell.dart         // Navigasi bawah shell utama (Home, Tasks, Matkul, Stats, Profile)
│   ├── dashboard_screen.dart   // Ringkasan progres harian & tugas mendesak
│   ├── tasks_screen.dart       // Daftar tugas terurut prioritas
│   ├── add_task_screen.dart    // Form Tambah / Edit Tugas & selector 1-5
│   ├── mata_kuliah_screen.dart // Layar CRUD Mata Kuliah
│   ├── statistics_screen.dart  // Metrik penyelesaian tugas
│   └── profile_screen.dart     // Tampilan profil pengguna
└── widgets/
    ├── neo_card.dart           // Komponen kartu border hitam solid shadow
    └── task_tile.dart          // Item kartu tugas dengan badge urgensi dinamis
```

---

## 🚀 Menjalankan Aplikasi

1. **Pastikan Flutter SDK terpasang:**
   ```bash
   flutter --version
   ```
2. **Pasang seluruh dependensi:**
   ```bash
   flutter pub get
   ```
3. **Jalankan pengujian (Unit & Widget Test):**
   ```bash
   flutter test
   ```
4. **Jalankan aplikasi di perangkat / emulator:**
   ```bash
   flutter run
   ```

---

## 📦 Membangun APK Sendiri

```bash
flutter build apk --release --split-per-abi
```

Hasilnya di `build/app/outputs/flutter-apk/`. Flutter selalu memberi nama
berawalan `app-`, jadi sebelum diunggah ke Releases berkasnya diganti nama
supaya yang diunduh orang langsung terbaca sebagai aplikasi Taskly:

| Berkas dari Flutter | Nama di Releases | Untuk perangkat |
| --- | --- | --- |
| `app-arm64-v8a-release.apk` | `taskly_v1.0.0_arm64-v8a.apk` | HP Android 64-bit modern (mayoritas) — **pakai ini** |
| `app-armeabi-v7a-release.apk` | `taskly_v1.0.0_armeabi-v7a.apk` | HP lama 32-bit |
| `app-x86_64-release.apk` | `taskly_v1.0.0_x86_64.apk` | Emulator / tablet Intel |

Ganti nama itu hanya menyentuh nama berkas, bukan isinya — APK-nya tetap
sama dan tetap bisa dipasang.

Untuk memasang di HP: buka berkas APK-nya, lalu izinkan **"Install unknown apps"**
saat diminta. APK ini ditandatangani dengan debug key, jadi cukup untuk dibagikan
dan dipasang manual — tapi tidak bisa diunggah ke Play Store.

---

## 🌐 Menjalankan Versi Web

```bash
flutter build web --release
```

Hasilnya di `build/web/`. Backend, nginx, dan sertifikat TLS diatur oleh skrip di
[`backend/deploy/`](backend/deploy/) — lihat [`backend/README.md`](backend/README.md)
untuk urutan pemasangannya.

> Login Google di web memerlukan domain sungguhan (bukan IP), karena Google menolak
> *Authorized JavaScript origin* berupa alamat IP.
