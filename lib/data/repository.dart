import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api_client.dart';
import '../models/models.dart';

/// Semua pemanggilan endpoint BookRent API dikumpulkan di sini,
/// sehingga halaman (view) tidak berurusan langsung dengan HTTP.
class BookRentRepository {
  BookRentRepository(this.api);

  final ApiClient api;

  // ---------- 1. Autentikasi ----------
  Future<(User, String)> login(String email, String password) async {
    final d = await api.post('/login', data: {'email': email, 'password': password, 'device_name': 'flutter'});
    return (User.fromJson(d['user']), d['token'] as String);
  }

  Future<(User, String)> register(Map<String, dynamic> body) async {
    final d = await api.post('/register', data: {...body, 'device_name': 'flutter'});
    return (User.fromJson(d['user']), d['token'] as String);
  }

  Future<void> logout() => api.post('/logout');

  Future<User> me() async => User.fromJson(await api.get('/me'));

  // ---------- 2. Dashboard ----------
  Future<Map<String, dynamic>> dashboard() async => Map<String, dynamic>.from(await api.get('/dashboard'));

  // ---------- 3–5. Kategori & buku ----------
  Future<List<Category>> categories() async {
    final list = await api.get('/categories') as List;
    return list.map((c) => Category.fromJson(Map<String, dynamic>.from(c))).toList();
  }

  Future<Category> saveCategory({int? id, required String name, String? description, String? icon}) async {
    final body = {'name': name, 'description': description, 'icon': icon};
    final d = id == null ? await api.post('/categories', data: body) : await api.put('/categories/$id', data: body);
    return Category.fromJson(d);
  }

  Future<void> deleteCategory(int id) => api.delete('/categories/$id');

  Future<Paged<Book>> books({
    int page = 1,
    String? search,
    int? categoryId,
    bool availableOnly = false,
    String sort = 'latest',
    int perPage = 15,
  }) =>
      api.paged('/books', Book.fromJson, query: {
        'page': page,
        'per_page': perPage,
        'search': search,
        'category_id': categoryId,
        'available': availableOnly ? 1 : null,
        'sort': sort,
      });

  Future<Book> book(int id) async => Book.fromJson(await api.get('/books/$id'));

  Future<Book> saveBook(Map<String, dynamic> body, {int? id}) async {
    final d = id == null ? await api.post('/books', data: body) : await api.put('/books/$id', data: body);
    return Book.fromJson(d);
  }

  Future<Book> uploadCover(int id, XFile file) async {
    final form = FormData.fromMap({'cover': await _multipart(file)});
    return Book.fromJson(await api.post('/books/$id/cover', data: form));
  }

  Future<void> deleteBook(int id) => api.delete('/books/$id');

  // ---------- 6–8. Peminjaman ----------
  Future<Paged<Loan>> loans({int page = 1, String? status, String? search}) =>
      api.paged('/loans', Loan.fromJson, query: {'page': page, 'status': status, 'search': search});

  Future<Loan> loan(int id) async => Loan.fromJson(await api.get('/loans/$id'));

  Future<Loan> submitLoan(List<int> bookIds, String? notes) async =>
      Loan.fromJson(await api.post('/loans', data: {'book_ids': bookIds, 'notes': notes}));

  Future<Loan> cancelLoan(int id) async => Loan.fromJson(await api.patch('/loans/$id/cancel'));

  Future<Loan> approveLoan(int id, String? note) async =>
      Loan.fromJson(await api.patch('/loans/$id/approve', data: {'note': note}));

  Future<Loan> rejectLoan(int id, String reason) async =>
      Loan.fromJson(await api.patch('/loans/$id/reject', data: {'reason': reason}));

  Future<Loan> pickupLoan(int id) async => Loan.fromJson(await api.patch('/loans/$id/pickup'));

  /// items: [{item_id, condition: baik|rusak|hilang, damage_fine}]
  Future<Loan> returnLoan(int id, List<Map<String, dynamic>> items) async =>
      Loan.fromJson(await api.post('/loans/$id/return', data: {'items': items}));

  Future<Loan> payFine(int id) async => Loan.fromJson(await api.patch('/loans/$id/pay-fine'));

  // ---------- 9. Notifikasi & riwayat ----------
  Future<Paged<AppNotification>> notifications({int page = 1}) =>
      api.paged('/notifications', AppNotification.fromJson, query: {'page': page});

  Future<int> unreadCount() async => (await api.get('/notifications/unread-count'))['unread'] as int;

  Future<void> markRead(int id) => api.patch('/notifications/$id/read');

  Future<void> markAllRead() => api.patch('/notifications/read-all');

  Future<Paged<Loan>> history({int page = 1, String? status}) =>
      api.paged('/history', Loan.fromJson, query: {'page': page, 'status': status});

  // ---------- 10. Profil ----------
  Future<User> updateProfile(Map<String, dynamic> body) async => User.fromJson(await api.put('/profile', data: body));

  Future<User> uploadPhoto(XFile file) async {
    final form = FormData.fromMap({'photo': await _multipart(file)});
    return User.fromJson(await api.post('/profile/photo', data: form));
  }

  Future<void> changePassword(String current, String password, String confirmation) => api.put('/profile/password', data: {
        'current_password': current,
        'password': password,
        'password_confirmation': confirmation,
      });

  // ---------- Data anggota (admin) ----------
  Future<Paged<User>> users({int page = 1, String? search}) =>
      api.paged('/users', User.fromJson, query: {'page': page, 'search': search, 'role': 'user'});

  Future<(User, Map<String, dynamic>)> userDetail(int id) async {
    final d = await api.get('/users/$id');
    return (User.fromJson(d['user']), Map<String, dynamic>.from(d['summary']));
  }

  Future<User> toggleUser(int id) async => User.fromJson(await api.patch('/users/$id/toggle-active'));

  static Future<MultipartFile> _multipart(XFile file) async =>
      MultipartFile.fromBytes(await file.readAsBytes(), filename: file.name);
}
