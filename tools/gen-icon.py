#!/usr/bin/env python3
"""Buat ikon Taskly (Android + web) dari satu bentuk: centang putih di kotak
biru bergaris hitam — sama dengan logo di layar masuk.

Jalankan dari akar repo:  python3 tools/gen-icon.py
Butuh Pillow. Hasilnya ditulis langsung ke mipmap-*/ dan web/icons/.
"""
from pathlib import Path
from PIL import Image, ImageDraw

AKAR = Path(__file__).resolve().parent.parent
BIRU = (0x00, 0x52, 0xCC, 255)
TINTA = (0x11, 0x18, 0x27, 255)
PUTIH = (255, 255, 255, 255)

# Titik centang dalam koordinat 0..1, mengikuti Icons.check_rounded.
CENTANG = [(0.26, 0.52), (0.43, 0.70), (0.75, 0.32)]


def gambar(ukuran: int, *, sudut: float = 0.22, garis: float = 0.045) -> Image.Image:
    """Ikon persegi `ukuran` px. `sudut` = radius sudut relatif, `garis` = tebal
    garis tepi relatif. Skala 4x lalu diperkecil supaya tepinya halus."""
    s = ukuran * 4
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    tepi = max(1, round(s * garis))
    d.rounded_rectangle(
        [tepi // 2, tepi // 2, s - 1 - tepi // 2, s - 1 - tepi // 2],
        radius=round(s * sudut),
        fill=BIRU,
        outline=TINTA,
        width=tepi,
    )

    titik = [(x * s, y * s) for x, y in CENTANG]
    tebal = round(s * 0.115)
    d.line(titik, fill=PUTIH, width=tebal, joint="curve")
    # Ujung membulat: Icons.check_rounded tidak bersudut tajam.
    for x, y in (titik[0], titik[-1]):
        r = tebal / 2
        d.ellipse([x - r, y - r, x + r, y + r], fill=PUTIH)

    return im.resize((ukuran, ukuran), Image.LANCZOS)


def tulis(path: Path, im: Image.Image) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path)
    print(f"{path.relative_to(AKAR)}  {im.size[0]}px")


def main() -> None:
    # Android: launcher sendiri yang membulatkan sudutnya, jadi digambar penuh.
    for densitas, px in [
        ("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
        ("xxhdpi", 144), ("xxxhdpi", 192),
    ]:
        tulis(AKAR / f"android/app/src/main/res/mipmap-{densitas}/ic_launcher.png",
              gambar(px, sudut=0.20, garis=0.035))

    # Web: favicon kecil butuh bentuk lebih sederhana agar tetap terbaca.
    tulis(AKAR / "web/favicon.png", gambar(32, sudut=0.18, garis=0.05))
    tulis(AKAR / "web/icons/Icon-192.png", gambar(192))
    tulis(AKAR / "web/icons/Icon-512.png", gambar(512))
    # Maskable: isi diletakkan di dalam "safe zone" 80% tengah.
    for px in (192, 512):
        kanvas = Image.new("RGBA", (px, px), BIRU)
        kecil = gambar(round(px * 0.78), sudut=0.22, garis=0.045)
        ofs = (px - kecil.size[0]) // 2
        kanvas.paste(kecil, (ofs, ofs), kecil)
        tulis(AKAR / f"web/icons/Icon-maskable-{px}.png", kanvas)


if __name__ == "__main__":
    main()
