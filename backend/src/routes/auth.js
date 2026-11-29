import { Router } from 'express';
import { pool, query } from '../db.js';
import { buatSesi, hapusSesi, requireAuth } from '../lib/auth.js';
import { hashPassword, verifyPassword } from '../lib/password.js';
import { sisipkanMataKuliahDefault } from '../lib/seed-default.js';
import { asyncRoute, badRequest, requireString } from '../lib/validate.js';

const router = Router();

/// Panjang minimum kata sandi. Cukup untuk mencegah "123", tidak menyiksa.
const MIN_PANJANG_SANDI = 6;

/// Email diperiksa hanya kalau memang berbentuk email.
///
/// `email` sengaja boleh diisi nama pengguna biasa (tanpa '@') supaya orang
/// bisa mendaftar tanpa alamat surel. Pemeriksaannya longgar: satu '@', ada
/// teks di kiri dan kanan, dan ada titik setelah '@'. Yang dicek adalah
/// bentuknya, bukan apakah alamatnya benar-benar ada.
const POLA_EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function periksaIdentitas(raw) {
  const identitas = requireString(raw, 'email', { min: 3, max: 100 }).toLowerCase();
  if (identitas.includes('@') && !POLA_EMAIL.test(identitas)) {
    throw badRequest('Format email tidak valid');
  }
  return identitas;
}

// POST /api/auth/register
// Body: { email, nama, password }
//
// Membuat akun, menyalin katalog mata kuliah bawaan, lalu langsung
// mengeluarkan token supaya pengguna tidak perlu login dua kali.
router.post(
  '/register',
  asyncRoute(async (req, res) => {
    const body = req.body ?? {};
    const email = periksaIdentitas(body.email);
    const nama = requireString(body.nama, 'nama', { max: 100 });
    const password = requireString(body.password, 'password', {
      min: MIN_PANJANG_SANDI,
      max: 200,
    });

    const passwordHash = await hashPassword(password);

    const db = await pool.connect();
    let user;
    try {
      await db.query('BEGIN');

      // 23505 = unique_violation: email sudah dipakai. Dicek lewat constraint,
      // bukan SELECT lebih dulu, supaya tidak ada celah dua pendaftaran
      // bersamaan yang sama-sama lolos.
      ({ rows: [user] } = await db.query(
        `INSERT INTO users (email, nama, password_hash)
         VALUES ($1, $2, $3)
         RETURNING id, email, nama`,
        [email, nama, passwordHash],
      ));

      await sisipkanMataKuliahDefault(db, user.id);

      await db.query('COMMIT');
    } catch (err) {
      await db.query('ROLLBACK');
      if (err.code === '23505') throw badRequest(`"${email}" sudah terdaftar`);
      throw err;
    } finally {
      db.release();
    }

    const token = await buatSesi(user.id);
    res.status(201).json({ data: { token, user } });
  }),
);

// POST /api/auth/login
// Body: { email, password }
router.post(
  '/login',
  asyncRoute(async (req, res) => {
    const body = req.body ?? {};
    const email = requireString(body.email, 'email', { max: 100 }).toLowerCase();
    const password = requireString(body.password, 'password', { max: 200 });

    const { rows } = await query(
      'SELECT id, email, nama, password_hash FROM users WHERE lower(btrim(email)) = $1',
      [email],
    );

    // Pesan sengaja sama untuk "email tidak terdaftar" dan "kata sandi salah",
    // supaya tidak bisa dipakai menebak email siapa saja yang punya akun.
    const gagal = () => badRequest('Email atau kata sandi salah');

    if (!rows[0]) throw gagal();

    const cocok = await verifyPassword(password, rows[0].password_hash);
    if (!cocok) throw gagal();

    const token = await buatSesi(rows[0].id);
    res.json({
      data: {
        token,
        user: { id: rows[0].id, email: rows[0].email, nama: rows[0].nama },
      },
    });
  }),
);

// POST /api/auth/logout — mencabut token yang sedang dipakai.
router.post(
  '/logout',
  requireAuth,
  asyncRoute(async (req, res) => {
    await hapusSesi(req.token);
    res.status(204).end();
  }),
);

// GET /api/auth/me — dipakai aplikasi untuk memastikan token masih sah saat
// dibuka kembali, sekaligus mengambil nama untuk ditampilkan.
router.get(
  '/me',
  requireAuth,
  asyncRoute(async (req, res) => {
    res.json({ data: { user: req.user } });
  }),
);

export default router;
