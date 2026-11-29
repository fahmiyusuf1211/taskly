-- Migrasi database yang sudah berisi data (sebelum multi-user) ke skema
-- multi-user.
--
--   psql -h 127.0.0.1 -U taskly -d taskly -f backend/db/migrate-multiuser.sql
--
-- BEDA dengan schema.sql: file itu idempoten dan boleh dijalankan tiap deploy,
-- sedangkan file INI dijalankan SATU KALI saat beralih ke multi-user, karena
-- mengubah kolom jadi NOT NULL pada tabel yang sudah berisi.
--
-- Jalankan `pg_dump` dulu. Kalau langkah 2 di bawah salah akun, datanya cuma
-- bisa kembali dari dump.
--
-- Aman dijalankan pada database kosong (tidak melakukan apa-apa).

BEGIN;

-- 1. Pastikan kolomnya ada. Pada database baru petunjuk ini no-op.
ALTER TABLE mata_kuliah
  ADD COLUMN IF NOT EXISTS user_id uuid REFERENCES users(id) ON DELETE CASCADE;
ALTER TABLE tugas
  ADD COLUMN IF NOT EXISTS user_id uuid REFERENCES users(id) ON DELETE CASCADE;

DO $$
DECLARE
  akun_demo  uuid;
  yatim      int;
BEGIN
  -- 2. Semua data yang belum berpemilik dikumpulkan ke satu akun demo.
  --    Akun ini yang dipakai untuk tangkapan layar laporan, jadi datanya
  --    sengaja dibiarkan utuh.
  SELECT count(*) INTO yatim FROM mata_kuliah WHERE user_id IS NULL;

  IF yatim > 0 THEN
    INSERT INTO users (email, nama, password_hash)
    VALUES (
      'demo@taskly.test',
      'Akun Demo',
      -- Kata sandi: 'demo-taskly'. Hash dibuat dengan skrip Node, bukan
      -- ditulis tangan: lihat catatan di bawah berkas ini.
      'scrypt$16384$jStEt+NNuts9RbCrGFuvvg==$G+DAJTkpL0vI6R4tZy4rvYw2FBA9unpCaJfxzrpaYTHH5IrRoHmtxp9A2bBNpiAMwZlEtRcTVJoscgiG8fdMAw=='
    )
    ON CONFLICT DO NOTHING
    RETURNING id INTO akun_demo;

    -- Kalau akunnya sudah ada dari percobaan sebelumnya, ambil idnya.
    -- Emailnya harus sama dengan yang di INSERT di atas — kalau berbeda,
    -- pencarian ini tidak menemukan apa pun dan kolom user_id malah terisi
    -- NULL (yang langsung ditolak oleh NOT NULL di langkah 4).
    IF akun_demo IS NULL THEN
      SELECT id INTO akun_demo FROM users WHERE lower(btrim(email)) = 'demo@taskly.test';
    END IF;

    UPDATE mata_kuliah SET user_id = akun_demo WHERE user_id IS NULL;
    UPDATE tugas      SET user_id = akun_demo WHERE user_id IS NULL;

    RAISE NOTICE 'Data lama (%) mata kuliah dialihkan ke akun demo %.', yatim, akun_demo;
  ELSE
    RAISE NOTICE 'Tidak ada data tanpa pemilik; langkah 2 dilewati.';
  END IF;

  -- 3. Tugas yang mata kuliahnya tidak punya pemilik (seharusnya tidak ada)
  --    tetap dibiarkan: kalau ada, itu tanda data sudah rusak sebelum migrasi
  --    dan lebih baik diketahui sekarang daripada disembunyikan.
  SELECT count(*) INTO yatim
  FROM tugas t JOIN mata_kuliah mk ON mk.id = t.mata_kuliah_id
  WHERE t.user_id IS DISTINCT FROM mk.user_id;
  IF yatim > 0 THEN
    RAISE EXCEPTION
      'Ada % tugas yang pemiliknya beda dengan mata kuliahnya; periksa manual sebelum lanjut.', yatim;
  END IF;
END $$;

-- 4. Baru setelah tidak ada yang kosong, kolomnya dijadikan wajib.
--    Kalau langkah 2 gagal, ALTER ini yang menahannya: tidak mungkin ada
--    baris yang lolos tanpa pemilik.
ALTER TABLE mata_kuliah ALTER COLUMN user_id SET NOT NULL;
ALTER TABLE tugas      ALTER COLUMN user_id SET NOT NULL;

COMMIT;

-- ---------------------------------------------------------------------------
-- Kalau perlu membuat ulang hash kata sandi akun demo (mis. setelah ganti
-- kata sandi), jalankan dari folder backend/:
--
--   node -e 'import("./src/lib/password.js").then(async m => \
--     console.log(await m.hashPassword("KATA_SANDI_BARU")))'
--
-- lalu tempel hasilnya ke kolom password_hash akun yang bersangkutan.
-- ---------------------------------------------------------------------------
