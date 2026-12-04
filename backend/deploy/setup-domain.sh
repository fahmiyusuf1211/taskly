#!/usr/bin/env bash
# Aktifkan https://taskly.mugtea.my.id di server: sertifikat + blok nginx.
#
# Dijalankan DARI laptop, SETELAH DNS mengarah ke server:
#   ./backend/deploy/setup-domain.sh
#
# Kenapa perlu domain: Google menolak Authorized JavaScript origin berupa
# alamat IP ("must end with a public top-level domain"), jadi login Google di
# browser hanya bisa lewat nama domain. Aplikasi Android tidak terpengaruh —
# ia tetap memakai alamat IP yang sudah tertanam di APK yang beredar.
#
# Idempoten: sertifikat yang ada dipakai ulang, blok nginx ditulis ulang.
# Tidak mengurus: origin di Google Cloud Console, dan isi /var/www/taskly
# (untuk itu jalankan deploy-web.sh).

set -euo pipefail

HOST=${HOST:-taskly}
DOMAIN=${DOMAIN:-taskly.mugtea.my.id}
SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "==> cek DNS $DOMAIN"
IP_SERVER=$(ssh "$HOST" 'curl -s -m 8 http://169.254.169.254/latest/meta-data/public-ipv4')
# `getent` ada di mana-mana; `dig` tidak selalu terpasang di laptop. `|| true`
# penting: nama yang belum terdaftar membuat getent keluar dengan kode 2, dan
# `set -e` akan menghentikan skrip sebelum pesan bantuannya sempat dicetak.
IP_DNS=$(getent ahostsv4 "$DOMAIN" 2>/dev/null | awk 'NR==1{print $1}' || true)
echo "    server : $IP_SERVER"
echo "    DNS    : ${IP_DNS:-<kosong>}"
if [ "$IP_DNS" != "$IP_SERVER" ]; then
  cat >&2 <<EOF
!! DNS belum mengarah ke server ini. Tambahkan dulu di Cloudflare:
     Type    : A
     Name    : taskly
     Content : $IP_SERVER
     Proxy   : DNS only (awan kelabu)
   Proxy harus mati saat sertifikat diminta: certbot memvalidasi lewat port 80
   langsung, dan Cloudflare yang mem-proxy akan menjawab challenge itu sendiri.
   Setelah sertifikat jadi, awan oranye boleh dinyalakan (SSL mode: Full
   strict) — sertifikatnya sudah ada di server.
   Tunggu 1-2 menit, lalu jalankan ulang skrip ini.
EOF
  exit 1
fi

echo "==> pasang snippet bersama"
ssh "$HOST" "sudo -n mkdir -p /etc/nginx/snippets && sudo -n tee /etc/nginx/snippets/taskly-app.conf >/dev/null" \
  < "$SRC_DIR/nginx-taskly-app.conf"

echo "==> minta sertifikat (webroot, nginx tetap jalan)"
ssh "$HOST" "sudo -n /opt/certbot/bin/certbot certonly --webroot -w /var/www/certbot \
  -d $DOMAIN --cert-name $DOMAIN --keep-until-expiring \
  --non-interactive --agree-tos 2>&1 | tail -8"

echo "==> pasang blok nginx domain"
ssh "$HOST" "sudo -n tee /etc/nginx/sites-available/taskly-domain >/dev/null" \
  < "$SRC_DIR/nginx-taskly-domain.conf"
ssh "$HOST" "sudo -n ln -sf /etc/nginx/sites-available/taskly-domain /etc/nginx/sites-enabled/taskly-domain"

echo "==> uji konfigurasi + reload"
ssh "$HOST" 'sudo -n nginx -t 2>&1 | tail -2 && sudo -n systemctl reload nginx && echo reload-ok'

echo "==> verifikasi"
ssh "$HOST" "curl -s -o /dev/null -w 'halaman=%{http_code}\n' https://$DOMAIN/ ; \
  curl -s -m 8 https://$DOMAIN/api/health; echo"

echo
echo "Selesai. Dua langkah manual yang tersisa:"
echo "  1. Google Cloud Console -> client PEPMD web -> Authorized JavaScript"
echo "     origins -> tambah https://$DOMAIN (baris alamat IP boleh dihapus)."
echo "  2. ./backend/deploy/deploy-web.sh"
echo "     (build web dengan API_BASE_URL=https://$DOMAIN lalu unggah)."
