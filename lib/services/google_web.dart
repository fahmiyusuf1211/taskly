// Bagian Google Sign-In yang hanya ada di web. Isi aslinya dipilih saat
// kompilasi: `google_web_impl.dart` untuk build web, `google_web_stub.dart`
// untuk Android/iOS.
//
// Dipisah begini karena `package:google_sign_in_web` mengimpor `dart:ui_web`
// dan `dart:js_interop`, yang tidak ada di build non-web.
export 'google_web_stub.dart' if (dart.library.js_interop) 'google_web_impl.dart';
