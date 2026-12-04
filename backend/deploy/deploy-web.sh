#!/usr/bin/env bash
# Build Flutter web lalu unggah ke server. Dijalankan DARI laptop:
#   ./backend/deploy/deploy-web.sh
#
# API_BASE_URL di-*bake* saat build (bukan dibaca runtime), jadi alamatnya
# ditentukan di sini. Default memakai domain, bukan IP: halaman yang dibuka
# lewat domain tapi memanggil API lewat IP akan ditolak browser sebagai
# campur-origin, dan Google juga menolak origin berupa alamat IP.
#
# Berkas build lama tidak dihapus, hanya ditimpa. Sisa bundel ber-hash dari
# build sebelumnya tidak dirujuk index.html mana pun, jadi tidak berbahaya.

set -euo pipefail

HOST=${HOST:-taskly}
DOMAIN=${DOMAIN:-taskly.mugtea.my.id}
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

echo "==> flutter build web (API: https://$DOMAIN)"
flutter build web --web-content-hash --dart-define=API_BASE_URL="https://$DOMAIN"

echo "==> unggah ke $HOST:/var/www/taskly"
tar -C build/web -czf - . \
  | ssh "$HOST" 'sudo -n tar -C /var/www/taskly -xzf - && sudo -n chown -R www-data:www-data /var/www/taskly'

echo "==> verifikasi"
ssh "$HOST" "curl -s -o /dev/null -w 'halaman=%{http_code}\n' https://$DOMAIN/ ; \
  curl -s -m 8 https://$DOMAIN/api/health; echo"
