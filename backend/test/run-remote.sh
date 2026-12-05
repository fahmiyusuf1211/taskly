#!/usr/bin/env bash
# Menjalankan uji API Taskly di server, terhadap database uji yang terpisah.
#
#   backend/test/run-remote.sh
#
# Kenapa di server, bukan di laptop:
#   Uji ini butuh PostgreSQL, dan laptop pengembang belum tentu punya. Server
#   sudah menjalankannya, jadi tidak perlu memasang apa pun.
#
# Aman untuk data produksi: memakai database `taskly_test` yang dibuat lalu
# dihapus lagi, port 3100, dan unit systemd `taskly-test` — tidak menyentuh
# `/opt/taskly-api` (port 3000) maupun database `taskly`.
#
# Butuh: host `taskly` di ~/.ssh/config, sudo tanpa sandi di server.

set -euo pipefail

HOST=${HOST:-taskly}
DB=taskly_test
ROLE=taskly_test
SANDI=test-only
PORT=3100
DIR=/opt/taskly-test

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Selalu bereskan, termasuk saat gagal di tengah jalan.
bersihkan() {
  echo "==> membereskan"
  ssh "$HOST" "sudo -n systemctl stop taskly-test 2>/dev/null || true
    sudo -n -u postgres dropdb --if-exists $DB
    sudo -n -u postgres dropuser --if-exists $ROLE
    sudo -n rm -rf $DIR" 2>&1 | tail -2 || true
}
trap bersihkan EXIT

echo "==> siapkan peran + database $DB di $HOST"
ssh "$HOST" "set -e
  sudo -n -u postgres psql -q -c \"DROP DATABASE IF EXISTS $DB;\" -c \"DROP ROLE IF EXISTS $ROLE;\"
  sudo -n -u postgres psql -q -c \"CREATE ROLE $ROLE LOGIN PASSWORD '$SANDI';\"
  sudo -n -u postgres psql -q -c \"CREATE DATABASE $DB OWNER $ROLE;\""

echo "==> kirim kode ke $DIR"
ssh "$HOST" "sudo -n mkdir -p $DIR && sudo -n chown -R admin $DIR"
tar -C "$SRC" -czf - package.json src db test \
  | ssh "$HOST" "tar -C $DIR -xzf -"

echo "==> npm install (di server, bukan di laptop)"
ssh "$HOST" "cd $DIR && npm install --omit=dev --no-audit --no-fund >/dev/null 2>&1 && echo ok"

echo "==> terapkan skema ke $DB"
ssh "$HOST" "cd $DIR && PGPASSWORD=$SANDI psql -q -v ON_ERROR_STOP=1 \
  -h 127.0.0.1 -U $ROLE -d $DB -f db/schema.sql >/dev/null && echo ok"

echo "==> jalankan API uji di port $PORT"
# systemd-run, bukan `node ... &`: proses latar dari ssh tidak terbunuh rapi
# dan tidak meninggalkan log di journalctl.
ssh "$HOST" "sudo -n systemctl stop taskly-test 2>/dev/null || true
  sudo -n systemd-run --unit=taskly-test --collect --working-directory=$DIR \
    --setenv=PORT=$PORT --setenv=DB_NAME=$DB --setenv=DB_USER=$ROLE \
    --setenv=DB_PASSWORD=$SANDI /usr/bin/node src/index.js >/dev/null 2>&1
  sleep 3
  sudo -n systemctl is-active taskly-test"

echo
echo "==> uji"
set +e
ssh "$HOST" "cd $DIR && BASE_URL=http://127.0.0.1:$PORT node --test test/api.test.js" 2>&1 \
  | grep -E "^# (tests|suites|pass|fail|cancelled)|^not ok|^  not ok"
HASIL=${PIPESTATUS[0]}
set -e

if [ "$HASIL" -eq 0 ]; then
  echo
  echo "LULUS"
else
  echo
  echo "GAGAL — log server:"
  ssh "$HOST" "sudo -n journalctl -u taskly-test --no-pager -n 40"
fi
exit "$HASIL"
