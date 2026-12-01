import 'package:bookrent_app/core/api_client.dart';
import 'package:bookrent_app/core/format.dart';
import 'package:bookrent_app/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Model dari JSON API', () {
    test('Book.fromJson membaca stok, ketersediaan, dan kategori', () {
      final b = Book.fromJson({
        'id': 5,
        'code': 'BK-0005',
        'title': 'Clean Code',
        'author': 'Robert C. Martin',
        'stock': 3,
        'available_stock': 0,
        'is_available': false,
        'category': {'id': 2, 'name': 'Teknologi & Pemrograman', 'icon': 'code'},
      });
      expect(b.code, 'BK-0005');
      expect(b.isAvailable, isFalse);
      expect(b.category!.name, 'Teknologi & Pemrograman');
      expect(b.coverUrl, isNull);
    });

    test('Loan.fromJson membaca status, denda (string/angka), dan detail buku', () {
      final l = Loan.fromJson({
        'id': 1,
        'code': 'BR-20261201-0001',
        'status': 'returned',
        'total_items': 2,
        'total_fine': '21000.00',
        'fine_status': 'unpaid',
        'due_date': '2026-12-08',
        'member': {'id': 3, 'name': 'Siti Rahmawati', 'email': 'siti@bookrent.test', 'role': 'user'},
        'details': [
          {
            'id': 9,
            'late_days': 3,
            'late_fine': 3000,
            'damage_fine': 15000,
            'subtotal_fine': 18000,
            'return_condition': 'rusak',
            'book': {'id': 5, 'code': 'BK-0005', 'title': 'Clean Code', 'author': 'Robert C. Martin'},
          },
        ],
      });
      expect(l.status, LoanStatus.returned);
      expect(l.totalFine, 21000);
      expect(l.hasUnpaidFine, isTrue);
      expect(l.details.single.book!.title, 'Clean Code');
      expect(l.bookTitles, 'Clean Code');
      expect(l.member!.isAdmin, isFalse);
    });

    test('LoanStatus.parse dan status aktif', () {
      expect(LoanStatus.parse('overdue').label, 'Terlambat');
      expect(LoanStatus.parse('tidak-dikenal'), LoanStatus.pending);
      expect(LoanStatus.borrowed.isActive, isTrue);
      expect(LoanStatus.cancelled.isActive, isFalse);
    });

    test('User.initials dari nama', () {
      User u(String n) => User(id: 1, name: n, email: 'a@b.c', role: 'user');
      expect(u('Ahmad Mofidur Robbiyal').initials, 'AM');
      expect(u('Budi').initials, 'B');
      expect(u('  ').initials, '?');
    });
  });

  group('Format tampilan', () {
    test('rupiah tanpa desimal', () {
      expect(Fmt.rupiah(21000), 'Rp21.000');
      expect(Fmt.rupiah(0), 'Rp0');
    });

    test('tanggal Indonesia', () {
      expect(Fmt.date(DateTime(2026, 12, 8)), '8 Des 2026');
      expect(Fmt.date(null), '-');
    });

    test('selisih hari dari hari ini (jatuh tempo)', () {
      final now = DateTime(2026, 12, 1, 15, 30);
      expect(Fmt.daysFromToday(DateTime(2026, 12, 8), now: now), 7);
      expect(Fmt.daysFromToday(DateTime(2026, 11, 28), now: now), -3);
    });

    test('waktu relatif', () {
      final now = DateTime(2026, 12, 1, 12);
      expect(Fmt.relative(now.subtract(const Duration(minutes: 5)), now: now), '5 menit lalu');
      expect(Fmt.relative(now.subtract(const Duration(days: 2)), now: now), '2 hari lalu');
    });
  });

  group('ApiException', () {
    test('mengambil pesan validasi per field', () {
      final e = ApiException('Data yang dikirim tidak valid.', statusCode: 422, errors: {
        'email': ['Email sudah digunakan.'],
      });
      expect(e.field('email'), 'Email sudah digunakan.');
      expect(e.field('name'), isNull);
      expect(e.isUnauthorized, isFalse);
    });
  });
}
