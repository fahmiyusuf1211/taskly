// Uji API Taskly end-to-end terhadap server yang benar-benar jalan.
//
//   BASE_URL=http://127.0.0.1:3100 npm test
//
// Tidak memakai library uji tambahan — `node --test` sudah ada di Node.
// Yang diuji adalah hal yang TIDAK terlihat dari tampilan: apakah satu pengguna
// bisa membaca atau mengubah data pengguna lain. Kalau uji ini hijau, isolasi
// data sudah benar sebelum UI-nya digarap.
//
// Server yang dipakai harus menunjuk database uji, bukan database produksi —
// uji ini membuat dan menghapus baris sungguhan.
import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';

const BASE = process.env.BASE_URL ?? 'http://127.0.0.1:3100';

// Akhir acak supaya uji bisa dijalankan berkali-kali tanpa bentrok email.
const CAP = `t${Date.now().toString(36)}`;

const api = async (method, path, { token, body } = {}) => {
  const res = await fetch(`${BASE}${path}`, {
    method,
    headers: {
      ...(body ? { 'content-type': 'application/json' } : {}),
      ...(token ? { authorization: `Bearer ${token}` } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const teks = await res.text();
  return { status: res.status, body: teks ? JSON.parse(teks) : null };
};

/// Mendaftar akun baru dan mengembalikan { token, user }.
///
/// Domainnya sengaja `uji.test` — bentuk yang lolos validasi email
/// (ada teks, '@', teks, lalu titik) tapi bukan domain sungguhan.
const daftar = async (nama) => {
  const email = `${nama}-${CAP}@uji.test`;
  const { status, body } = await api('POST', '/api/auth/register', {
    body: { email, nama, password: 'rahasia123' },
  });
  assert.equal(status, 201, `pendaftaran ${email} gagal: ${JSON.stringify(body)}`);
  return { email, token: body.data.token, user: body.data.user };
};

let a;
let b;

describe('auth', () => {
  before(async () => {
    a = await daftar('andi');
    b = await daftar('budi');
  });

  it('pendaftaran mengembalikan token dan user', () => {
    assert.equal(a.user.nama, 'andi');
    assert.ok(a.token.length > 20);
  });

  it('pendaftaran menyalin katalog mata kuliah bawaan', async () => {
    const { status, body } = await api('GET', '/api/mata-kuliah', { token: a.token });
    assert.equal(status, 200);
    assert.equal(body.data.length, 4);
    assert.deepEqual(
      body.data.map((m) => m.nama).sort(),
      ['Basis Data', 'Kecerdasan Buatan', 'Pemrograman Mobile', 'Rekayasa Perangkat Lunak'],
    );
  });

  it('email yang sama tidak bisa dipakai dua kali', async () => {
    const { status, body } = await api('POST', '/api/auth/register', {
      body: { email: a.email, nama: 'Andi Lagi', password: 'rahasia123' },
    });
    assert.equal(status, 400);
    assert.match(body.error, /sudah terdaftar/);
  });

  it('nama pengguna tanpa "@" boleh dipakai sebagai identitas', async () => {
    const { status, body } = await api('POST', '/api/auth/register', {
      body: { email: `bukan-email-${CAP}`, nama: 'Tanpa Surel', password: 'rahasia123' },
    });
    assert.equal(status, 201);
    assert.equal(body.data.user.email, `bukan-email-${CAP}`);
  });

  it('login dengan kata sandi salah ditolak', async () => {
    const { status } = await api('POST', '/api/auth/login', {
      body: { email: a.email, password: 'salah-banget' },
    });
    assert.equal(status, 400);
  });

  it('login dengan kata sandi benar mengeluarkan token baru', async () => {
    const { status, body } = await api('POST', '/api/auth/login', {
      body: { email: a.email, password: 'rahasia123' },
    });
    assert.equal(status, 200);
    assert.ok(body.data.token.length > 20);
  });

  it('me mengembalikan pemilik token', async () => {
    const { status, body } = await api('GET', '/api/auth/me', { token: a.token });
    assert.equal(status, 200);
    assert.equal(body.data.user.id, a.user.id);
  });

  it('me tanpa token ditolak 401', async () => {
    const { status } = await api('GET', '/api/auth/me');
    assert.equal(status, 401);
  });

  it('PUT me mengubah nama dan nama baru terbaca lagi', async () => {
    const baru = 'Nama Diubah Uji';

    const ubah = await api('PUT', '/api/auth/me', {
      token: a.token,
      body: { nama: baru },
    });
    assert.equal(ubah.status, 200);
    assert.equal(ubah.body.data.user.nama, baru);
    // Email tidak boleh berubah: bukan bagian data profil.
    assert.equal(ubah.body.data.user.email, a.user.email);

    const lagi = await api('GET', '/api/auth/me', { token: a.token });
    assert.equal(lagi.body.data.user.nama, baru);
  });

  it('PUT me menolak nama kosong', async () => {
    const { status } = await api('PUT', '/api/auth/me', {
      token: a.token,
      body: { nama: '   ' },
    });
    assert.equal(status, 400);
  });

  it('PUT me tanpa token ditolak 401', async () => {
    const { status } = await api('PUT', '/api/auth/me', {
      body: { nama: 'Tanpa Token' },
    });
    assert.equal(status, 401);
  });

  it('PUT me tidak bisa mengubah pengguna lain', async () => {
    // Endpoint ini tidak menerima id sama sekali — id selalu dari token.
    // Dikirim id milik A, nama harus tetap berubah untuk pemilik token (b).
    const sebelum = await api('GET', '/api/auth/me', { token: b.token });

    const ubah = await api('PUT', '/api/auth/me', {
      token: b.token,
      body: { nama: 'Punya B', id: a.user.id },
    });
    assert.equal(ubah.status, 200);
    assert.equal(ubah.body.data.user.id, b.user.id);

    // A tidak boleh ikut berubah.
    const aLagi = await api('GET', '/api/auth/me', { token: a.token });
    assert.notEqual(aLagi.body.data.user.nama, 'Punya B');
    assert.equal(aLagi.body.data.user.id, a.user.id);

    // kembalikan nama B seperti semula supaya tes lain tidak terganggu
    await api('PUT', '/api/auth/me', {
      token: b.token,
      body: { nama: sebelum.body.data.user.nama },
    });
  });
});

describe('isolasi antar pengguna', () => {
  let tugasA;
  let matkulA;

  before(async () => {
    const mk = await api('GET', '/api/mata-kuliah', { token: a.token });
    matkulA = mk.body.data[0];

    const { body } = await api('POST', '/api/tugas', {
      token: a.token,
      body: {
        title: 'Tugas rahasia Andi',
        mataKuliahId: matkulA.id,
        deadline: new Date(Date.now() + 86_400_000).toISOString(),
        pemahaman: 2,
      },
    });
    tugasA = body.data;
  });

  it('data tanpa token ditolak 401', async () => {
    for (const path of ['/api/tugas', '/api/mata-kuliah', '/api/tugas/stats/summary']) {
      const { status } = await api('GET', path);
      assert.equal(status, 401, `${path} seharusnya 401`);
    }
  });

  it('daftar tugas hanya berisi milik sendiri', async () => {
    const { body } = await api('GET', '/api/tugas', { token: b.token });
    assert.equal(body.data.length, 0);
  });

  it('tugas milik orang lain tidak bisa dibuka lewat id', async () => {
    const { status } = await api('GET', `/api/tugas/${tugasA.id}`, { token: b.token });
    assert.equal(status, 404);
  });

  it('tugas milik orang lain tidak bisa diubah', async () => {
    const { status } = await api('PATCH', `/api/tugas/${tugasA.id}`, {
      token: b.token,
      body: { status: 'completed' },
    });
    assert.equal(status, 404);
  });

  it('tugas milik orang lain tidak bisa dihapus', async () => {
    const { status } = await api('DELETE', `/api/tugas/${tugasA.id}`, { token: b.token });
    assert.equal(status, 404);

    // Dan benar-benar masih ada bagi pemiliknya.
    const punyaA = await api('GET', `/api/tugas/${tugasA.id}`, { token: a.token });
    assert.equal(punyaA.status, 200);
  });

  it('tidak bisa menempelkan tugas ke mata kuliah milik orang lain', async () => {
    const { status, body } = await api('POST', '/api/tugas', {
      token: b.token,
      body: {
        title: 'Tugas numpang',
        mataKuliahId: matkulA.id,
        deadline: new Date(Date.now() + 86_400_000).toISOString(),
      },
    });
    assert.equal(status, 400);
    assert.match(body.error, /Mata kuliah tidak ditemukan/);
  });

  it('mata kuliah milik orang lain tidak bisa diubah atau dihapus', async () => {
    const ubah = await api('PUT', `/api/mata-kuliah/${matkulA.id}`, {
      token: b.token,
      body: { nama: 'Dibajak', sks: 1 },
    });
    assert.equal(ubah.status, 404);

    const hapus = await api('DELETE', `/api/mata-kuliah/${matkulA.id}`, { token: b.token });
    assert.equal(hapus.status, 404);
  });

  it('statistik hanya menghitung tugas sendiri', async () => {
    const punyaA = await api('GET', '/api/tugas/stats/summary', { token: a.token });
    const punyaB = await api('GET', '/api/tugas/stats/summary', { token: b.token });
    assert.equal(punyaA.body.data.total, 1);
    assert.equal(punyaB.body.data.total, 0);
  });

  it('dua pengguna boleh punya mata kuliah bernama sama', async () => {
    // Nama sengaja yang tidak ada di katalog bawaan, supaya yang diuji benar
    // benar "boleh sama antar pengguna" — bukan kebetulan bentrok dengan
    // mata kuliah bawaan.
    const nama = `Statistika ${CAP}`;

    const buatA = await api('POST', '/api/mata-kuliah', {
      token: a.token,
      body: { nama, sks: 3 },
    });
    assert.equal(buatA.status, 201);

    const buatB = await api('POST', '/api/mata-kuliah', {
      token: b.token,
      body: { nama, sks: 3 },
    });
    assert.equal(buatB.status, 201, 'nama sama antar pengguna seharusnya boleh');
  });

  it('tapi nama yang sama tidak boleh dobel dalam satu akun', async () => {
    const nama = `Statistika ${CAP}`;
    const { status, body } = await api('POST', '/api/mata-kuliah', {
      token: b.token,
      body: { nama, sks: 3 },
    });
    assert.equal(status, 400);
    assert.match(body.error, /sudah ada/);
  });
});

describe('logout', () => {
  it('token tidak lagi berlaku setelah logout', async () => {
    const c = await daftar('citra');

    const keluar = await api('POST', '/api/auth/logout', { token: c.token });
    assert.equal(keluar.status, 204);

    const lagi = await api('GET', '/api/auth/me', { token: c.token });
    assert.equal(lagi.status, 401);
  });
});

after(() => {
  // Tidak ada yang dibersihkan di sisi klien: baris uji memakai email berakhiran
  // @uji dengan cap waktu, jadi tidak pernah bentrok dengan data sungguhan.
  // Membersihkannya adalah tugas pemilik database uji (DROP DATABASE).
});
