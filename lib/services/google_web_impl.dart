import 'package:flutter/widgets.dart';
import 'package:google_identity_services_web/id.dart' as gis;
import 'package:web/web.dart' as web;

import '../core/config.dart';
import 'google_auth.dart';

/// Versi web dari `google_web_stub.dart`.
///
/// Plugin `google_sign_in` 7.x tidak mendukung `authenticate()` di browser
/// (`supportsAuthenticate()` false, memanggilnya melempar UnimplementedError).
/// Yang benar di web: tombolnya digambar Google Identity Services lewat
/// `renderButton`, lalu idToken datang lewat callback — bukan return value.
///
/// Tidak memakai `renderButton` bawaan `google_sign_in_web` karena widget itu
/// menetapkan ukurannya sendiri dari ukuran induk, yang di sini tidak ada.
Widget? tombolGoogleBawaan({required void Function(String idToken) saatIdToken}) =>
    _TombolGoogle(saatIdToken: saatIdToken);

class _TombolGoogle extends StatelessWidget {
  const _TombolGoogle({required this.saatIdToken});

  final void Function(String idToken) saatIdToken;

  void _gambar(Object element, int lebar) {
    // Skrip GIS dimuat plugin saat aplikasi mulai; renderButton tidak boleh
    // dipanggil sebelum muatannya selesai.
    GoogleAuth.siapkan().then((_) {
      gis.id.initialize(
        gis.IdConfiguration(
          client_id: ApiConfig.googleClientId,
          auto_select: false,
          cancel_on_tap_outside: true,
          ux_mode: gis.UxMode.popup,
          callback: (gis.CredentialResponse r) {
            final token = r.credential;
            if (token != null && token.isNotEmpty) saatIdToken(token);
          },
        ),
      );

      gis.id.renderButton(
        element as web.HTMLDivElement,
        gis.GsiButtonConfiguration(
          type: gis.ButtonType.standard,
          theme: gis.ButtonTheme.outline,
          size: gis.ButtonSize.large,
          text: gis.ButtonText.continue_with,
          // Pill + lebar bawaan Google bikin tombol ini beda sendiri dari
          // tombol lain di layar. Rectangular + lebar penuh kolom menyamakannya.
          shape: gis.ButtonShape.rectangular,
          logo_alignment: gis.ButtonLogoAlignment.center,
          width: lebar.toDouble(),
          locale: 'id',
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, batas) {
          // Google membatasi lebar tombolnya 400 px.
          final lebar = batas.maxWidth.clamp(200.0, 400.0).round();
          return SizedBox(
            height: 52,
            child: Center(
              child: SizedBox(
                // Tinggi tombol GIS "large" memang 40 px; kotak 52 hanya untuk
                // menyamakan jarak vertikal dengan tombol lain.
                width: lebar.toDouble(),
                height: 40,
                child: HtmlElementView.fromTagName(
                  tagName: 'div',
                  onElementCreated: (e) => _gambar(e, lebar),
                ),
              ),
            ),
          );
        },
      );
}
