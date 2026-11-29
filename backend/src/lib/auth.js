// Autentikasi: token sesi + middleware.
//
// Kenapa token opaque di database, bukan JWT:
//   - JWT tidak bisa dicabut. Kalau perangkat hilang atau orang logout,
//     tokennya tetap sah sampai kedaluwarsa.
//   - Verifikasi JWT butuh rahasia tambahan (JWT_SECRET) yang harus dijaga;
//     tabel `sessions` cukup memakai database yang sudah ada.
//   - Bisa langsung diperiksa waktu demo: SELECT * FROM sessions.
// Biayanya satu query per request — untuk skala tugas kuliah ini tidak terasa.

import { randomBytes } from 'node:crypto';
import { query } from '../db.js';
import { HttpError } from './validate.js';

/// Berapa lama satu sesi berlaku. Setelah ini pengguna harus login lagi.
const UMUR_SESI_HARI = 30;

export const unauthorized = (message = 'Sesi tidak valid, silakan masuk lagi') =>
  new HttpError(401, message);

/// Membuat sesi baru dan mengembalikan tokennya (256 bit acak).
export async function buatSesi(userId) {
  const token = randomBytes(32).toString('base64url');
  await query(
    `INSERT INTO sessions (token, user_id, expires_at)
     VALUES ($1, $2, now() + ($3 || ' days')::interval)`,
    [token, userId, String(UMUR_SESI_HARI)],
  );
  return token;
}

/// Menghapus satu sesi (logout dari perangkat ini saja).
export async function hapusSesi(token) {
  await query('DELETE FROM sessions WHERE token = $1', [token]);
}

/// Membersihkan sesi kedaluwarsa. Dipanggil berkala, bukan tiap request,
/// supaya tabel tidak menumpuk baris mati.
export async function bersihkanSesiKedaluwarsa() {
  const { rowCount } = await query('DELETE FROM sessions WHERE expires_at < now()');
  return rowCount;
}

/// Membaca token dari header `Authorization: Bearer <token>`.
function ambilToken(req) {
  const header = req.get('authorization') ?? '';
  const [skema, token] = header.split(' ');
  if (skema?.toLowerCase() !== 'bearer' || !token) return null;
  return token.trim();
}

/// Middleware: menolak permintaan tanpa sesi yang sah.
///
/// Setelah ini `req.user` berisi { id, email, nama }, dan `req.token` dipakai
/// endpoint logout. Semua route data WAJIB memakai middleware ini — tanpa itu
/// pengguna bisa membaca data orang lain.
export async function requireAuth(req, _res, next) {
  try {
    const token = ambilToken(req);
    if (!token) throw unauthorized('Header Authorization: Bearer <token> wajib ada');

    const { rows } = await query(
      `SELECT s.token, u.id, u.email, u.nama
       FROM sessions s
       JOIN users u ON u.id = s.user_id
       WHERE s.token = $1 AND s.expires_at > now()`,
      [token],
    );

    if (!rows[0]) throw unauthorized();

    req.user = { id: rows[0].id, email: rows[0].email, nama: rows[0].nama };
    req.token = rows[0].token;
    next();
  } catch (err) {
    next(err);
  }
}
