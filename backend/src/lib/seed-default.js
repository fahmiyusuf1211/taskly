// Katalog mata kuliah bawaan untuk setiap pengguna baru.
//
// Isinya sengaja sama dengan tool/seed.dart (seed resmi): satu tempat yang
// menentukan "mata kuliah apa yang muncul begitu orang mendaftar". Kalau salah
// satu diubah, ubah juga yang lain.
//
// Pendaftaran menyisipkan daftar ini dalam SATU transaksi bersama pembuatan
// user, supaya tidak mungkin ada akun yang jadi tanpa mata kuliah.

export const MATA_KULIAH_DEFAULT = [
  { nama: 'Pemrograman Mobile', sks: 3 },
  { nama: 'Basis Data', sks: 3 },
  { nama: 'Rekayasa Perangkat Lunak', sks: 2 },
  { nama: 'Kecerdasan Buatan', sks: 4 },
];

/// Menyisipkan katalog bawaan untuk `userId` memakai client transaksi `db`.
/// Tidak memakai helper `query()` karena harus ikut transaksi pendaftaran.
export async function sisipkanMataKuliahDefault(db, userId) {
  for (const mk of MATA_KULIAH_DEFAULT) {
    await db.query(
      'INSERT INTO mata_kuliah (user_id, nama, sks) VALUES ($1, $2, $3)',
      [userId, mk.nama, mk.sks],
    );
  }
}
