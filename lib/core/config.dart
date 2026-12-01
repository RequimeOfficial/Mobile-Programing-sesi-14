/// Konfigurasi alamat backend BookRent API (Laravel, Sesi 13).
///
/// Bisa diganti saat build/run tanpa mengubah kode:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api
///
/// Nilai bawaan `10.0.2.2` adalah alamat komputer host bila aplikasi
/// dijalankan di emulator Android.
class AppConfig {
  AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api',
  );

  static const Duration timeout = Duration(seconds: 20);

  // Aturan bisnis (sama dengan konstanta di backend)
  static const int maxBooks = 3;
  static const int loanDays = 7;
  static const int finePerDay = 1000;
}
