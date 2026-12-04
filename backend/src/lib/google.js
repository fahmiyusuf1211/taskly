// Memeriksa idToken yang dikirim aplikasi setelah pengguna memilih akun Google.
//
// Tanda tangannya tidak diperiksa sendiri: tokennya ditanyakan balik ke Google
// lewat endpoint tokeninfo, yang menjawab 400 kalau tanda tangannya tidak sah
// atau tokennya sudah kedaluwarsa. Jadi tidak perlu membawa kunci publik, paket
// JWT, atau google-auth-library — VM produksi hanya 442 MB RAM, alasan yang
// sama dengan password.js yang memakai scrypt bawaan.
//
// ponytail: satu request HTTPS per login Google. Kalau login Google jadi jalur
// utama, ganti ke verifikasi lokal (JWKS + crypto bawaan) supaya tidak
// bergantung pada panggilan itu.

import { HttpError } from './validate.js';

const TOKENINFO = 'https://oauth2.googleapis.com/tokeninfo?id_token=';
const PENERBIT = new Set(['accounts.google.com', 'https://accounts.google.com']);
const BATAS_MS = 8000;

/// Klaim yang sudah lolos pemeriksaan tanda tangan -> identitas yang dipakai
/// server. Dipisah dari pengambilan token supaya aturannya bisa diuji tanpa
/// jaringan (lihat test/google.test.js).
export function periksaKlaim(klaim, clientId) {
  // `aud` yang salah berarti token ini milik aplikasi lain — misalnya punya
  // situs lain di project Google yang sama.
  if (klaim.aud !== clientId) throw new HttpError(400, 'Token Google ini bukan untuk Taskly');
  if (!PENERBIT.has(klaim.iss)) throw new HttpError(400, 'Token Google tidak sah');

  // Email yang belum diverifikasi bisa diklaim siapa saja, jadi tidak boleh
  // dipakai membuat akun.
  if (String(klaim.email_verified) !== 'true') {
    throw new HttpError(400, 'Email akun Google belum diverifikasi');
  }
  if (!klaim.email || !klaim.sub) throw new HttpError(400, 'Token Google tidak memuat identitas');

  return {
    sub: String(klaim.sub),
    email: String(klaim.email).trim().toLowerCase(),
    nama: String(klaim.name || klaim.email.split('@')[0]).trim().slice(0, 100),
  };
}

/// Melempar 400 kalau tokennya tidak bisa dipercaya, 503 kalau Google sendiri
/// tidak terjangkau atau server belum punya client ID.
export async function periksaIdTokenGoogle(idToken) {
  const clientId = process.env.GOOGLE_CLIENT_ID;
  if (!clientId) throw new HttpError(503, 'Login Google belum diaktifkan di server');

  let res;
  try {
    res = await fetch(TOKENINFO + encodeURIComponent(idToken), {
      signal: AbortSignal.timeout(BATAS_MS),
    });
  } catch {
    throw new HttpError(503, 'Tidak bisa memeriksa token ke Google, coba lagi');
  }

  if (!res.ok) throw new HttpError(400, 'Token Google tidak sah atau sudah kedaluwarsa');

  return periksaKlaim(await res.json(), clientId);
}
