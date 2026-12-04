import { Router } from 'express';
import { pool, query } from '../db.js';
import { buatSesi, hapusSesi, requireAuth } from '../lib/auth.js';
import { periksaIdTokenGoogle } from '../lib/google.js';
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

// POST /api/auth/google
// Body: { idToken }
//
// Masuk dengan akun Google. idToken diperiksa dulu oleh lib/google.js; baru
// setelah Google menyatakan tokennya sah, isinya dipercaya.
//
// Akun dicari lewat email. Kalau belum ada, dibuatkan — termasuk katalog mata
// kuliah bawaan, sama seperti pendaftaran biasa. Akun lama yang dibuat dengan
// email+sandi tetap memakai akun yang sama: kata sandinya tidak dihapus, hanya
// tidak dipakai di jalur ini.
//
// Akun baru dari Google tidak punya kata sandi. Kolomnya diisi penanda yang
// tidak mungkin cocok dengan hash scrypt mana pun, jadi login biasa untuk akun
// ini selalu ditolak — bukan celah "kata sandi kosong diterima".
const SANDI_TANPA_KATA_SANDI = 'google$tanpa-kata-sandi';

router.post(
  '/google',
  asyncRoute(async (req, res) => {
    const idToken = requireString(req.body?.idToken, 'idToken', { min: 20, max: 4096 });
    const identitas = await periksaIdTokenGoogle(idToken);

    const db = await pool.connect();
    let user;
    try {
      await db.query('BEGIN');

      ({ rows: [user] } = await db.query(
        'SELECT id, email, nama FROM users WHERE lower(btrim(email)) = $1',
        [identitas.email],
      ));

      if (!user) {
        ({ rows: [user] } = await db.query(
          `INSERT INTO users (email, nama, password_hash)
           VALUES ($1, $2, $3)
           RETURNING id, email, nama`,
          [identitas.email, identitas.nama, SANDI_TANPA_KATA_SANDI],
        ));
        await sisipkanMataKuliahDefault(db, user.id);
      }

      await db.query('COMMIT');
    } catch (err) {
      await db.query('ROLLBACK');
      // 23505 = unique_violation: permintaan lain mendaftarkan email yang sama
      // lebih dulu. Yang kalah cukup membaca baris pemenangnya.
      if (err.code !== '23505') throw err;
      ({ rows: [user] } = await db.query(
        'SELECT id, email, nama FROM users WHERE lower(btrim(email)) = $1',
        [identitas.email],
      ));
      if (!user) throw err;
    } finally {
      db.release();
    }

    const token = await buatSesi(user.id);
    res.json({ data: { token, user } });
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

// PUT /api/auth/me — mengubah profil sendiri.
// Body: { nama }
//
// Hanya `nama` yang bisa diubah di sini. Email sengaja tidak: ia dipakai
// sebagai identitas masuk, jadi mengubahnya butuh verifikasi pemilik alamat
// yang belum ada. Mengizinkannya sekarang berarti siapa pun yang memegang
// token bisa memindahkan akun ke alamat lain.
router.put(
  '/me',
  requireAuth,
  asyncRoute(async (req, res) => {
    const body = req.body ?? {};
    const nama = requireString(body.nama, 'nama', { max: 100 });

    const { rows } = await query(
      'UPDATE users SET nama = $1 WHERE id = $2 RETURNING id, email, nama',
      [nama, req.user.id],
    );

    res.json({ data: { user: rows[0] } });
  }),
);

export default router;
