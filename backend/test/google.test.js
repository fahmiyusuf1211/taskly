// Uji aturan pemeriksaan klaim idToken Google — tanpa jaringan.
//
// Yang diuji hanya bagian yang menentukan "token ini boleh dipercaya atau
// tidak". Pengambilan token ke Google tidak diuji di sini; itu panggilan
// jaringan ke pihak ketiga.
import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { periksaKlaim } from '../src/lib/google.js';

const CLIENT_ID = 'abc.apps.googleusercontent.com';

const klaimSah = {
  aud: CLIENT_ID,
  iss: 'https://accounts.google.com',
  sub: '1234567890',
  email: 'Mukti@Example.com',
  email_verified: 'true',
  name: 'Mukti Baskara',
};

describe('periksaKlaim', () => {
  it('menerima token yang sah dan menormalkan email', () => {
    const hasil = periksaKlaim(klaimSah, CLIENT_ID);
    assert.equal(hasil.email, 'mukti@example.com');
    assert.equal(hasil.sub, '1234567890');
    assert.equal(hasil.nama, 'Mukti Baskara');
  });

  it('menolak token yang ditujukan untuk aplikasi lain', () => {
    assert.throws(() => periksaKlaim({ ...klaimSah, aud: 'lain.apps.googleusercontent.com' }, CLIENT_ID), /bukan untuk Taskly/);
  });

  it('menolak penerbit selain Google', () => {
    assert.throws(() => periksaKlaim({ ...klaimSah, iss: 'evil.example.com' }, CLIENT_ID), /tidak sah/);
  });

  it('menolak email yang belum diverifikasi', () => {
    assert.throws(() => periksaKlaim({ ...klaimSah, email_verified: 'false' }, CLIENT_ID), /belum diverifikasi/);
  });

  it('menolak token tanpa email atau sub', () => {
    const { email, ...tanpaEmail } = klaimSah;
    assert.throws(() => periksaKlaim(tanpaEmail, CLIENT_ID), /tidak memuat identitas/);
  });

  it('memakai bagian lokal email kalau nama tidak dikirim Google', () => {
    const { name, ...tanpaNama } = klaimSah;
    assert.equal(periksaKlaim(tanpaNama, CLIENT_ID).nama, 'Mukti');
  });
});
