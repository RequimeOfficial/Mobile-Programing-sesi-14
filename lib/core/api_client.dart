import 'package:dio/dio.dart';

import 'config.dart';

/// Kesalahan dari API dalam bentuk yang mudah ditampilkan ke pengguna.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.errors = const {}});

  final String message;
  final int? statusCode;

  /// Pesan validasi per field, contoh: {'email': ['Email sudah dipakai.']}
  final Map<String, List<String>> errors;

  bool get isUnauthorized => statusCode == 401;

  /// Pesan validasi pertama untuk satu field (dipakai di form).
  String? field(String name) {
    final list = errors[name];
    return (list == null || list.isEmpty) ? null : list.first;
  }

  @override
  String toString() => message;
}

/// Hasil daftar berhalaman ({ data, meta }).
class Paged<T> {
  Paged(this.items, {required this.page, required this.lastPage, required this.total});

  final List<T> items;
  final int page;
  final int lastPage;
  final int total;

  bool get hasMore => page < lastPage;
}

/// Pembungkus Dio: menambahkan token Bearer, header JSON, dan
/// mengubah semua error menjadi [ApiException].
class ApiClient {
  ApiClient({String? baseUrl, this.onUnauthorized})
      : dio = Dio(BaseOptions(
          baseUrl: baseUrl ?? AppConfig.apiBaseUrl,
          connectTimeout: AppConfig.timeout,
          receiveTimeout: AppConfig.timeout,
          headers: {'Accept': 'application/json'},
        )) {
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
      handler.next(options);
    }));
  }

  final Dio dio;
  String? token;

  /// Dipanggil ketika server menjawab 401 (token kedaluwarsa / dicabut).
  void Function()? onUnauthorized;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => dio.get(path, queryParameters: _clean(query)));

  Future<dynamic> post(String path, {Object? data}) => _send(() => dio.post(path, data: data));

  Future<dynamic> put(String path, {Object? data}) => _send(() => dio.put(path, data: data));

  Future<dynamic> patch(String path, {Object? data}) => _send(() => dio.patch(path, data: data));

  Future<dynamic> delete(String path) => _send(() => dio.delete(path));

  /// GET daftar berhalaman lalu ubah tiap item dengan [fromJson].
  Future<Paged<T>> paged<T>(String path, T Function(Map<String, dynamic>) fromJson,
      {Map<String, dynamic>? query}) async {
    final body = await _sendRaw(() => dio.get(path, queryParameters: _clean(query)));
    final list = (body['data'] as List).cast<Map<String, dynamic>>().map(fromJson).toList();
    final meta = (body['meta'] as Map?) ?? {};
    return Paged(list,
        page: meta['current_page'] ?? 1, lastPage: meta['last_page'] ?? 1, total: meta['total'] ?? list.length);
  }

  /// Mengembalikan field `data` dari respons { success, message, data }.
  Future<dynamic> _send(Future<Response> Function() call) async => (await _sendRaw(call))['data'];

  Future<Map<String, dynamic>> _sendRaw(Future<Response> Function() call) async {
    try {
      final res = await call();
      final body = res.data;
      if (body is Map<String, dynamic>) return body;
      throw ApiException('Respons server tidak dikenali.');
    } on DioException catch (e) {
      throw _toException(e);
    }
  }

  ApiException _toException(DioException e) {
    final res = e.response;
    if (res == null) {
      final timeout = e.type == DioExceptionType.connectionTimeout || e.type == DioExceptionType.receiveTimeout;
      return ApiException(timeout
          ? 'Server tidak merespons. Periksa koneksi lalu coba lagi.'
          : 'Tidak dapat terhubung ke server BookRent. Pastikan server API berjalan.');
    }
    final body = res.data;
    var message = 'Terjadi kesalahan (${res.statusCode}).';
    final errors = <String, List<String>>{};
    if (body is Map) {
      message = (body['message'] as String?) ?? message;
      final raw = body['errors'];
      if (raw is Map) {
        raw.forEach((k, v) => errors['$k'] = (v as List).map((x) => '$x').toList());
      }
    }
    if (res.statusCode == 401 && token != null) onUnauthorized?.call();
    return ApiException(message, statusCode: res.statusCode, errors: errors);
  }

  static Map<String, dynamic>? _clean(Map<String, dynamic>? q) {
    if (q == null) return null;
    return Map.of(q)..removeWhere((_, v) => v == null || (v is String && v.trim().isEmpty));
  }
}
