import 'package:flutter/widgets.dart';

/// Versi non-web dari `google_web_impl.dart`.
///
/// Di Android/iOS pemilih akun dibuka lewat `GoogleSignIn.authenticate()`, jadi
/// tidak ada tombol bawaan Google yang perlu digambar.

/// Null = layar masuk memakai tombolnya sendiri.
Widget? tombolGoogleBawaan({required void Function(String idToken) saatIdToken}) =>
    null;
