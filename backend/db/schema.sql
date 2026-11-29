-- Taskly — skema database (PostgreSQL 17)
-- Idempoten: aman dijalankan berulang kali.
--
-- Mengikuti model yang ada di lib/models/ pada repo nailulgh/taskly:
--
--   MataKuliahModel { id, nama, sks }
--   TaskModel { id, title, mataKuliah, deadline, description, pemahaman, status }
--
-- Catatan penting: TIDAK ada kolom priority.
-- Prioritas dihitung di sisi Flutter (TaskModel.skorPrioritas) dengan rumus
--   skor = (sks * (6 - pemahaman)) / sisa_hari
-- jadi yang perlu disimpan hanya input-nya: sks (ada di mata_kuliah) dan
-- pemahaman. Menyimpan hasil hitungan di DB akan bikin dua sumber kebenaran
-- yang bisa berbeda begitu tanggal berganti.
--
-- Sejak multi-user, `mata_kuliah` dan `tugas` punya `user_id`. Setiap query di
-- routes/ WAJIB memfilternya; nilai user_id selalu diambil dari token sesi,
-- tidak pernah dari body permintaan.
--
-- Urutan perintah di file ini penting: `users` harus ada sebelum kolom yang
-- mereferensikannya.

-- =============================================================================
-- Pengguna & sesi
-- =============================================================================

-- `email` sengaja menerima nama pengguna biasa juga (tanpa '@'), supaya orang
-- bisa mendaftar tanpa alamat surel. Validasi bentuknya ada di routes/auth.js.
CREATE TABLE IF NOT EXISTS users (
  id            uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  email         text        NOT NULL CHECK (length(btrim(email)) BETWEEN 3 AND 100),
  nama          text        NOT NULL CHECK (length(btrim(nama)) BETWEEN 1 AND 100),
  password_hash text        NOT NULL,
  created_at    timestamptz NOT NULL DEFAULT now(),
  updated_at    timestamptz NOT NULL DEFAULT now()
);

-- Satu email = satu akun; dibandingkan tanpa peduli huruf besar/kecil.
CREATE UNIQUE INDEX IF NOT EXISTS users_email_key ON users (lower(btrim(email)));

-- Sesi disimpan di database, bukan JWT, supaya bisa dicabut (logout) dan
-- gampang diperiksa waktu demo: SELECT * FROM sessions.
--
-- Token disimpan apa adanya, bukan di-hash: isinya 256 bit acak buatan server
-- (bukan kata sandi pilihan orang), jadi tidak ada yang bisa ditebak.
CREATE TABLE IF NOT EXISTS sessions (
  token      text        PRIMARY KEY,
  user_id    uuid        NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL
);

-- Logout menghapus per user, dan setiap request memeriksa masa berlaku.
CREATE INDEX IF NOT EXISTS sessions_user_idx    ON sessions (user_id);
CREATE INDEX IF NOT EXISTS sessions_expires_idx ON sessions (expires_at);

-- =============================================================================
-- Mata kuliah
-- =============================================================================

CREATE TABLE IF NOT EXISTS mata_kuliah (
  id         uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    uuid        NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  nama       text        NOT NULL CHECK (length(btrim(nama)) BETWEEN 1 AND 100),
  sks        smallint    NOT NULL CHECK (sks BETWEEN 0 AND 12),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Database yang sudah jalan sebelum multi-user belum punya kolom ini. ALTER
-- di bawah menambahkannya (nullable); migrate-multiuser.sql yang mengisinya
-- untuk data lama lalu menjadikannya NOT NULL. Pada database baru baris ini
-- tidak melakukan apa-apa karena kolomnya sudah ada dari CREATE TABLE.
ALTER TABLE mata_kuliah
  ADD COLUMN IF NOT EXISTS user_id uuid REFERENCES users(id) ON DELETE CASCADE;

-- Sebelumnya nama mata kuliah unik secara global. Sekarang cukup unik per
-- pengguna: dua orang boleh sama-sama punya "Basis Data".
DROP INDEX IF EXISTS mata_kuliah_nama_key;
CREATE UNIQUE INDEX IF NOT EXISTS mata_kuliah_user_nama_key
  ON mata_kuliah (user_id, lower(btrim(nama)));

-- Semua daftar mata kuliah difilter per pengguna.
CREATE INDEX IF NOT EXISTS mata_kuliah_user_idx ON mata_kuliah (user_id);

-- =============================================================================
-- Tugas
-- =============================================================================

CREATE TABLE IF NOT EXISTS tugas (
  id             uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id        uuid        NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title          text        NOT NULL CHECK (length(btrim(title)) BETWEEN 1 AND 200),
  mata_kuliah_id uuid        NOT NULL REFERENCES mata_kuliah (id) ON DELETE CASCADE,
  description    text        NOT NULL DEFAULT '',
  deadline       timestamptz NOT NULL,
  -- Skala 1-5, jangkar labelnya ada di lib/models/pemahaman.dart
  pemahaman      smallint    NOT NULL DEFAULT 3 CHECK (pemahaman BETWEEN 1 AND 5),
  status         text        NOT NULL DEFAULT 'todo'
                 CHECK (status IN ('todo', 'inProgress', 'completed')),
  created_at     timestamptz NOT NULL DEFAULT now(),
  updated_at     timestamptz NOT NULL DEFAULT now()
);

-- Alasan yang sama seperti di mata_kuliah: dipakai untuk penyesuaian
-- database lama, no-op pada database baru.
ALTER TABLE tugas
  ADD COLUMN IF NOT EXISTS user_id uuid REFERENCES users(id) ON DELETE CASCADE;

-- Daftar tugas hampir selalu diambil urut deadline dan difilter per matkul.
CREATE INDEX IF NOT EXISTS tugas_deadline_idx       ON tugas (deadline);
CREATE INDEX IF NOT EXISTS tugas_mata_kuliah_idx    ON tugas (mata_kuliah_id);
CREATE INDEX IF NOT EXISTS tugas_status_idx         ON tugas (status);
CREATE INDEX IF NOT EXISTS tugas_user_idx           ON tugas (user_id);

-- updated_at diurus database, bukan aplikasi, supaya tidak bisa lupa di-set.
CREATE OR REPLACE FUNCTION set_updated_at() RETURNS trigger AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS tugas_set_updated_at ON tugas;
CREATE TRIGGER tugas_set_updated_at
  BEFORE UPDATE ON tugas
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS mata_kuliah_set_updated_at ON mata_kuliah;
CREATE TRIGGER mata_kuliah_set_updated_at
  BEFORE UPDATE ON mata_kuliah
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS users_set_updated_at ON users;
CREATE TRIGGER users_set_updated_at
  BEFORE UPDATE ON users
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();
