import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../models/models.dart';
import 'repository.dart';

/// Navigator utama, dipakai untuk kembali ke halaman awal saat sesi berakhir.
final navigatorKey = GlobalKey<NavigatorState>();

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

final repositoryProvider = Provider<BookRentRepository>((ref) => BookRentRepository(ref.watch(apiClientProvider)));

// ======================= Sesi login =======================

const _tokenKey = 'bookrent_token';

/// State sesi: `null` = belum login, berisi [User] = sudah login.
class SessionNotifier extends AsyncNotifier<User?> {
  BookRentRepository get _repo => ref.read(repositoryProvider);
  ApiClient get _api => ref.read(apiClientProvider);

  @override
  Future<User?> build() async {
    _api.onUnauthorized = () => _clear(expired: true);
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    if (token == null) return null;
    _api.token = token;
    try {
      return await _repo.me();
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await prefs.remove(_tokenKey);
        _api.token = null;
        return null;
      }
      rethrow;
    }
  }

  Future<void> login(String email, String password) async {
    final (user, token) = await _repo.login(email, password);
    await _save(token);
    ref.read(sessionExpiredProvider.notifier).set(false);
    state = AsyncData(user);
  }

  Future<void> register(Map<String, dynamic> body) async {
    final (user, token) = await _repo.register(body);
    await _save(token);
    ref.read(sessionExpiredProvider.notifier).set(false);
    state = AsyncData(user);
  }

  Future<void> logout() async {
    try {
      await _repo.logout();
    } catch (_) {
      // token tetap dihapus dari perangkat walaupun server tidak terjangkau
    }
    await _clear();
  }

  /// Dipakai setelah profil/foto diubah.
  void setUser(User user) => state = AsyncData(user);

  Future<void> _save(String token) async {
    _api.token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  Future<void> _clear({bool expired = false}) async {
    _api.token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    ref.read(cartProvider.notifier).clear();
    ref.read(homeTabProvider.notifier).go(0);
    ref.read(catalogCategoryProvider.notifier).set(null);
    // Halaman login menampilkan pemberitahuan berdasarkan state ini. SnackBar
    // tidak dipakai karena bisa menempel pada Scaffold beranda yang sedang
    // dibuang sehingga pesannya hilang sebelum terlihat.
    ref.read(sessionExpiredProvider.notifier).set(expired);
    navigatorKey.currentState?.popUntil((r) => r.isFirst);
    state = const AsyncData(null);
  }
}

/// `true` bila pengguna dikeluarkan karena token tidak berlaku lagi.
class SessionExpired extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final sessionExpiredProvider = NotifierProvider<SessionExpired, bool>(SessionExpired.new);

final sessionProvider = AsyncNotifierProvider<SessionNotifier, User?>(SessionNotifier.new);

// ======================= Daftar pinjam (keranjang) =======================

/// Buku yang dipilih anggota sebelum mengajukan peminjaman (maks. 3).
class CartNotifier extends Notifier<List<Book>> {
  @override
  List<Book> build() => [];

  bool contains(Book b) => state.any((x) => x.id == b.id);

  /// Mengembalikan pesan kesalahan bila buku tidak bisa ditambahkan.
  String? add(Book b) {
    if (contains(b)) return 'Buku sudah ada di daftar pinjam.';
    if (!b.isAvailable) return 'Stok buku sedang habis.';
    if (state.length >= AppConfig.maxBooks) return 'Maksimal ${AppConfig.maxBooks} buku per pengajuan.';
    state = [...state, b];
    return null;
  }

  void remove(Book b) => state = state.where((x) => x.id != b.id).toList();

  void clear() => state = [];
}

final cartProvider = NotifierProvider<CartNotifier, List<Book>>(CartNotifier.new);

// ======================= Data bersama =======================

final dashboardProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(repositoryProvider).dashboard(),
);

final categoriesProvider = FutureProvider.autoDispose<List<Category>>(
  (ref) => ref.watch(repositoryProvider).categories(),
);

final unreadCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.watch(repositoryProvider).unreadCount(),
);

/// Dipanggil setelah ada perubahan transaksi agar dashboard,
/// badge notifikasi, dan daftar terkait dimuat ulang.
void refreshAfterChange(WidgetRef ref) {
  ref.invalidate(dashboardProvider);
  ref.invalidate(unreadCountProvider);
  ref.read(dataVersionProvider.notifier).bump();
}

/// Penanda versi data; halaman daftar memuat ulang ketika nilainya berubah.
class DataVersion extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final dataVersionProvider = NotifierProvider<DataVersion, int>(DataVersion.new);

// ======================= Navigasi beranda =======================

/// Tab aktif pada navigasi bawah.
class HomeTab extends Notifier<int> {
  @override
  int build() => 0;

  void go(int index) => state = index;
}

final homeTabProvider = NotifierProvider<HomeTab, int>(HomeTab.new);

/// Kategori yang dipilih dari beranda untuk langsung membuka katalog.
class CatalogCategory extends Notifier<int?> {
  @override
  int? build() => null;

  void set(int? id) => state = id;
}

final catalogCategoryProvider = NotifierProvider<CatalogCategory, int?>(CatalogCategory.new);
