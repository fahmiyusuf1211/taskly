# Cara memasang tanda tangan rilis Taskly

Tanpa berkas ini, setiap mesin yang menjalankan `flutter build apk` memakai
**debug keystore bawaannya sendiri**. Akibatnya:

1. APK hasil build di mesin lain **tidak bisa dipasang menimpa** APK lama
   (Android menolak dengan "App not installed as package appears to be invalid").
2. **Login Google gagal** — Google mencocokkan SHA-1 aplikasi dengan yang
   terdaftar di Google Cloud Console, dan SHA-1 tiap mesin berbeda.

Supaya tanda tangannya stabil, pakai satu keystore tetap.

## Keystore yang dipakai proyek ini

Debug keystore dari laptop Mukti, disalin ke `android/keystore/taskly.jks`:

| | |
| --- | --- |
| Alias | `androiddebugkey` |
| Sandi store & key | `android` |
| SHA-1 | `3C:7B:C0:42:18:32:97:D6:6E:DE:49:B3:70:16:3C:50:B3:4E:E4:F3` |
| SHA-256 | `18:4F:11:0A:EC:B4:40:B3:A9:7B:F6:56:6F:A9:93:0B:1C:8B:C3:EA:3D:27:28:55:DE:EB:F8:9B:99:1E:6D:9E` |

SHA-1 itulah yang sudah terdaftar di Google Cloud Console untuk login Google,
dan sama dengan APK yang beredar di GitHub Releases. **Jangan diganti** kecuali
SHA-1 barunya juga didaftarkan ulang di sana.

`android/key.properties`:

```properties
storeFile=keystore/taskly.jks
storePassword=android
keyAlias=androiddebugkey
keyPassword=android
```

## Memasang di mesin lain

```bash
# dari laptop, kalau ingin memakai keystore yang sama
cp ~/.android/debug.keystore <repo>/android/keystore/taskly.jks
```

Lalu buat `android/key.properties` seperti di atas. Verifikasi hasil build:

```bash
apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk | grep SHA-1
# harus 3c7bc042183297d66ede49b370163c50b34ee4f3
```

## Kalau mulai dari nol (tidak disarankan)

```bash
keytool -genkeypair -v \
  -keystore android/keystore/taskly.jks \
  -alias taskly -keyalg RSA -keysize 2048 -validity 10000 \
  -storepass <sandi> -keypass <sandi> \
  -dname "CN=Taskly, OU=Kelompok 4, O=UIN Malang, L=Malang, S=Jawa Timur, C=ID"
```

SHA-1 keystore baru **wajib** didaftarkan di Google Cloud Console
(Credentials → OAuth client tipe Android → tambah SHA-1), kalau tidak login
Google ditolak dengan `DEVELOPER_ERROR`.

## Berkas ini tidak ikut git

`android/key.properties` dan `*.jks` sudah ada di `.gitignore`. Jangan pernah
commit keduanya — keystore yang bocor berarti orang lain bisa membuat APK yang
dianggap resmi sebagai Taskly.
