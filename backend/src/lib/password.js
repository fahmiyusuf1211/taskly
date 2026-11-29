// Penyimpanan & pemeriksaan kata sandi.
//
// Memakai `scrypt` dari Node sendiri, bukan bcrypt/argon2, supaya tidak ada
// dependency baru — VM produksi hanya 442 MB RAM dan setiap paket menambah
// beban install. scrypt sudah dirancang untuk tahan brute-force (mahal di CPU
// dan memori), jadi tidak ada alasan menambah paket untuk ini.
//
// Format yang disimpan: scrypt$<N>$<salt base64>$<key base64>
// Parameter ikut disimpan supaya di masa depan bisa dinaikkan tanpa membuat
// kata sandi lama tidak bisa dibaca.

import { randomBytes, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';

const scryptAsync = promisify(scrypt);

// N = 16384 dengan r=8, p=1 memakai ~16 MB dan selesai di bawah 100 ms di
// mesin kecil — cukup mahal untuk penyerang, cukup ringan untuk VM ini.
const N = 16384;
const R = 8;
const P = 1;
const KEYLEN = 64;
const SALT_BYTES = 16;

export async function hashPassword(plain) {
  const salt = randomBytes(SALT_BYTES);
  const key = await scryptAsync(plain, salt, KEYLEN, { N, r: R, p: P });
  return `scrypt$${N}$${salt.toString('base64')}$${key.toString('base64')}`;
}

/// Mengembalikan true/false, tidak pernah melempar.
///
/// Login yang gagal harus terlihat sama saja entah emailnya tidak ada atau
/// kata sandinya salah; karena itu hash yang rusak pun cukup dijawab `false`
/// alih-alih melempar error yang membocorkan keadaan akun.
export async function verifyPassword(plain, stored) {
  const bagian = String(stored ?? '').split('$');
  if (bagian.length !== 4 || bagian[0] !== 'scrypt') return false;

  const n = Number(bagian[1]);
  const salt = Buffer.from(bagian[2], 'base64');
  const expected = Buffer.from(bagian[3], 'base64');
  if (!Number.isInteger(n) || salt.length === 0 || expected.length === 0) return false;

  const key = await scryptAsync(plain, salt, expected.length, { N: n, r: R, p: P });
  // timingSafeEqual membandingkan dalam waktu tetap, supaya lama proses tidak
  // membocorkan seberapa banyak karakter yang sudah benar.
  return timingSafeEqual(key, expected);
}
