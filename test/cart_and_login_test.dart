import 'package:bookrent_app/data/providers.dart';
import 'package:bookrent_app/models/models.dart';
import 'package:bookrent_app/pages/auth/login_page.dart';
import 'package:bookrent_app/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Book _book(int id, {bool available = true}) => Book(
      id: id,
      code: 'BK-000$id',
      title: 'Buku $id',
      author: 'Penulis',
      stock: 2,
      availableStock: available ? 2 : 0,
      isAvailable: available,
    );

void main() {
  group('Daftar pinjam (CartNotifier)', () {
    test('maksimal 3 buku, tanpa duplikat, stok habis ditolak', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final cart = c.read(cartProvider.notifier);

      expect(cart.add(_book(1)), isNull);
      expect(cart.add(_book(1)), 'Buku sudah ada di daftar pinjam.');
      expect(cart.add(_book(2, available: false)), 'Stok buku sedang habis.');
      expect(cart.add(_book(3)), isNull);
      expect(cart.add(_book(4)), isNull);
      expect(cart.add(_book(5)), 'Maksimal 3 buku per pengajuan.');
      expect(c.read(cartProvider).map((b) => b.id), [1, 3, 4]);

      cart.remove(_book(3));
      expect(c.read(cartProvider).length, 2);
      cart.clear();
      expect(c.read(cartProvider), isEmpty);
    });
  });

  group('Validasi email', () {
    test('kosong, format salah, dan format benar', () {
      expect(validateEmail(''), 'Email wajib diisi.');
      expect(validateEmail('anggota-bookrent.test'), 'Format email tidak valid.');
      expect(validateEmail('anggota@bookrent.test'), isNull);
    });
  });

  testWidgets('Form login menampilkan pesan wajib diisi', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginPage())));
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pump();
    expect(find.text('Email wajib diisi.'), findsOneWidget);
    expect(find.text('Password wajib diisi.'), findsOneWidget);
  });

  testWidgets('Tombol tampilkan password mengubah obscureText', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginPage())));
    EditableText pw() => tester.widgetList<EditableText>(find.byType(EditableText)).last;
    expect(pw().obscureText, isTrue);
    await tester.tap(find.byTooltip('Tampilkan password'));
    await tester.pump();
    expect(pw().obscureText, isFalse);
  });

  testWidgets('Banner sesi berakhir tampil di halaman login', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(sessionExpiredProvider.notifier).set(true);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const MaterialApp(home: LoginPage())));
    expect(find.text('Sesi berakhir. Silakan login kembali.'), findsOneWidget);
  });

  testWidgets('Pesan error hilang setelah isian diperbaiki', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginPage())));
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pump();
    expect(find.text('Email wajib diisi.'), findsOneWidget);

    await tester.enterText(find.byType(EditableText).first, 'anggota@bookrent.test');
    await tester.pump();
    expect(find.text('Email wajib diisi.'), findsNothing);
    // isian password masih kosong sehingga pesannya tetap tampil
    expect(find.text('Password wajib diisi.'), findsOneWidget);
  });

  testWidgets('Sampul kecil tidak memotong judul buku', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Row(children: [
          BookCover(book: _book(1), width: 44, height: 60),
          BookCover(book: _book(2)),
        ]),
      ),
    ));
    expect(find.text('Buku 1'), findsNothing);
    expect(find.text('Buku 2'), findsOneWidget);
  });
}
