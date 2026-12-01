import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';

num _num(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;

class User {
  User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.memberNumber,
    this.phone,
    this.address,
    this.photoUrl,
    this.isActive = true,
    this.createdAt,
  });

  final int id;
  final String name;
  final String email;
  final String role;
  final String? memberNumber;
  final String? phone;
  final String? address;
  final String? photoUrl;
  final bool isActive;
  final DateTime? createdAt;

  bool get isAdmin => role == 'admin';

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts[1][0] : '')).toUpperCase();
  }

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: j['id'],
        name: j['name'] ?? '',
        email: j['email'] ?? '',
        role: j['role'] ?? 'user',
        memberNumber: j['member_number'],
        phone: j['phone'],
        address: j['address'],
        photoUrl: j['photo_url'],
        isActive: j['is_active'] ?? true,
        createdAt: Fmt.parse(j['created_at']),
      );
}

class Category {
  Category({required this.id, required this.name, this.description, this.icon, this.booksCount});

  final int id;
  final String name;
  final String? description;
  final String? icon;
  final int? booksCount;

  factory Category.fromJson(Map<String, dynamic> j) => Category(
        id: j['id'],
        name: j['name'] ?? '',
        description: j['description'],
        icon: j['icon'],
        booksCount: j['books_count'],
      );

  IconData get iconData => switch (icon) {
        'science' || 'sains' => Icons.science_outlined,
        'computer' || 'teknologi' || 'code' => Icons.computer_outlined,
        'history' || 'sejarah' => Icons.account_balance_outlined,
        'religion' || 'agama' || 'mosque' => Icons.mosque_outlined,
        'child' || 'anak' => Icons.child_care_outlined,
        'business' || 'bisnis' => Icons.business_center_outlined,
        'self' => Icons.self_improvement,
        _ => Icons.menu_book_outlined,
      };
}

class Book {
  Book({
    required this.id,
    required this.code,
    required this.title,
    required this.author,
    this.isbn,
    this.publisher,
    this.publishYear,
    this.pages,
    this.description,
    this.coverUrl,
    this.stock = 0,
    this.availableStock = 0,
    this.isAvailable = false,
    this.shelfLocation,
    this.isActive = true,
    this.category,
  });

  final int id;
  final String code;
  final String title;
  final String author;
  final String? isbn;
  final String? publisher;
  final int? publishYear;
  final int? pages;
  final String? description;
  final String? coverUrl;
  final int stock;
  final int availableStock;
  final bool isAvailable;
  final String? shelfLocation;
  final bool isActive;
  final Category? category;

  /// Warna sampul pengganti (stabil per buku).
  Color get coverColor => AppColors.covers[id % AppColors.covers.length];

  factory Book.fromJson(Map<String, dynamic> j) => Book(
        id: j['id'],
        code: j['code'] ?? '',
        title: j['title'] ?? '',
        author: j['author'] ?? '',
        isbn: j['isbn'],
        publisher: j['publisher'],
        publishYear: j['publish_year'],
        pages: j['pages'],
        description: j['description'],
        coverUrl: j['cover_url'],
        stock: j['stock'] ?? 0,
        availableStock: j['available_stock'] ?? 0,
        isAvailable: j['is_available'] ?? false,
        shelfLocation: j['shelf_location'],
        isActive: j['is_active'] ?? true,
        category: j['category'] is Map ? Category.fromJson(Map<String, dynamic>.from(j['category'])) : null,
      );

  /// Bentuk ringkas yang dikirim di detail peminjaman.
  factory Book.brief(Map<String, dynamic> j) => Book(
        id: j['id'],
        code: j['code'] ?? '',
        title: j['title'] ?? '',
        author: j['author'] ?? '',
        coverUrl: j['cover_url'],
      );
}

/// Status transaksi peminjaman (sama dengan enum di tabel transactions).
enum LoanStatus {
  pending('Menunggu', AppColors.orange, Icons.hourglass_top_rounded),
  approved('Disetujui', AppColors.blue, Icons.thumb_up_alt_outlined),
  borrowed('Dipinjam', AppColors.green, Icons.menu_book_rounded),
  overdue('Terlambat', AppColors.red, Icons.warning_amber_rounded),
  returned('Dikembalikan', AppColors.navy, Icons.assignment_turned_in_outlined),
  rejected('Ditolak', AppColors.red, Icons.block),
  cancelled('Dibatalkan', AppColors.textMuted, Icons.cancel_outlined);

  const LoanStatus(this.label, this.color, this.icon);

  final String label;
  final Color color;
  final IconData icon;

  static LoanStatus parse(String? v) => LoanStatus.values.firstWhere((s) => s.name == v, orElse: () => pending);

  bool get isActive => this == pending || this == approved || this == borrowed || this == overdue;
}

class LoanDetail {
  LoanDetail({
    required this.id,
    this.book,
    this.returnedAt,
    this.condition,
    this.lateDays = 0,
    this.lateFine = 0,
    this.damageFine = 0,
    this.subtotalFine = 0,
  });

  final int id;
  final Book? book;
  final DateTime? returnedAt;
  final String? condition;
  final int lateDays;
  final num lateFine;
  final num damageFine;
  final num subtotalFine;

  factory LoanDetail.fromJson(Map<String, dynamic> j) => LoanDetail(
        id: j['id'],
        book: j['book'] is Map ? Book.brief(Map<String, dynamic>.from(j['book'])) : null,
        returnedAt: Fmt.parse(j['returned_at']),
        condition: j['return_condition'],
        lateDays: j['late_days'] ?? 0,
        lateFine: _num(j['late_fine']),
        damageFine: _num(j['damage_fine']),
        subtotalFine: _num(j['subtotal_fine']),
      );
}

class Loan {
  Loan({
    required this.id,
    required this.code,
    required this.status,
    this.requestDate,
    this.approvedAt,
    this.pickupDeadline,
    this.borrowDate,
    this.dueDate,
    this.returnDate,
    this.totalItems = 0,
    this.totalFine = 0,
    this.fineStatus = 'none',
    this.notes,
    this.adminNote,
    this.member,
    this.approvedBy,
    this.details = const [],
  });

  final int id;
  final String code;
  final LoanStatus status;
  final DateTime? requestDate;
  final DateTime? approvedAt;
  final DateTime? pickupDeadline;
  final DateTime? borrowDate;
  final DateTime? dueDate;
  final DateTime? returnDate;
  final int totalItems;
  final num totalFine;
  final String fineStatus;
  final String? notes;
  final String? adminNote;
  final User? member;
  final String? approvedBy;
  final List<LoanDetail> details;

  bool get hasUnpaidFine => fineStatus == 'unpaid' && totalFine > 0;

  String get bookTitles => details.map((d) => d.book?.title ?? '-').join(', ');

  factory Loan.fromJson(Map<String, dynamic> j) => Loan(
        id: j['id'],
        code: j['code'] ?? '',
        status: LoanStatus.parse(j['status']),
        requestDate: Fmt.parse(j['request_date']),
        approvedAt: Fmt.parse(j['approved_at']),
        pickupDeadline: Fmt.parse(j['pickup_deadline']),
        borrowDate: Fmt.parse(j['borrow_date']),
        dueDate: Fmt.parse(j['due_date']),
        returnDate: Fmt.parse(j['return_date']),
        totalItems: j['total_items'] ?? 0,
        totalFine: _num(j['total_fine']),
        fineStatus: j['fine_status'] ?? 'none',
        notes: j['notes'],
        adminNote: j['admin_note'],
        member: j['member'] is Map ? User.fromJson(Map<String, dynamic>.from(j['member'])) : null,
        approvedBy: j['approved_by'] is Map ? j['approved_by']['name'] : null,
        details: (j['details'] as List? ?? [])
            .map((d) => LoanDetail.fromJson(Map<String, dynamic>.from(d)))
            .toList(),
      );
}

class AppNotification {
  AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.isRead,
    this.transactionId,
    this.transactionCode,
    this.createdAt,
  });

  final int id;
  final String type;
  final String title;
  final String message;
  final bool isRead;
  final int? transactionId;
  final String? transactionCode;
  final DateTime? createdAt;

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id'],
        type: j['type'] ?? '',
        title: j['title'] ?? '',
        message: j['message'] ?? '',
        isRead: j['is_read'] ?? false,
        transactionId: j['transaction_id'],
        transactionCode: j['transaction_code'],
        createdAt: Fmt.parse(j['created_at']),
      );

  IconData get icon => switch (type) {
        'loan_request' => Icons.move_to_inbox_outlined,
        'loan_approved' => Icons.check_circle_outline,
        'loan_rejected' => Icons.cancel_outlined,
        'loan_borrowed' || 'pickup' => Icons.menu_book_outlined,
        'loan_returned' => Icons.assignment_turned_in_outlined,
        'due_reminder' => Icons.alarm,
        'overdue' => Icons.warning_amber_rounded,
        'fine' || 'fine_paid' => Icons.payments_outlined,
        _ => Icons.notifications_none,
      };

  Color get color => switch (type) {
        'loan_approved' || 'loan_returned' || 'fine_paid' => AppColors.green,
        'loan_rejected' || 'overdue' => AppColors.red,
        'due_reminder' || 'loan_request' => AppColors.orange,
        _ => AppColors.blue,
      };
}
