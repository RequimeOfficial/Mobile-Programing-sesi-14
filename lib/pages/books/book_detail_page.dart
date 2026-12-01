import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import 'book_form_page.dart';
import 'cart_page.dart';

class BookDetailPage extends ConsumerStatefulWidget {
  const BookDetailPage({super.key, required this.bookId});

  final int bookId;

  @override
  ConsumerState<BookDetailPage> createState() => _BookDetailPageState();
}

class _BookDetailPageState extends ConsumerState<BookDetailPage> {
  late Future<Book> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _future = ref.read(repositoryProvider).book(widget.bookId);

  Future<void> _edit(Book book) async {
    final saved = await Navigator.push<Book>(context, MaterialPageRoute(builder: (_) => BookFormPage(book: book)));
    if (saved != null) {
      refreshAfterChange(ref);
      setState(_load);
    }
  }

  Future<void> _uploadCover(Book book) async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1200, imageQuality: 85);
    if (file == null || !mounted) return;
    final res = await runAction(context, () => ref.read(repositoryProvider).uploadCover(book.id, file),
        success: 'Sampul buku berhasil diunggah.');
    if (res != null) {
      refreshAfterChange(ref);
      setState(_load);
    }
  }

  Future<void> _delete(Book book) async {
    final ok = await confirmDialog(context,
        title: 'Hapus buku?',
        message: '"${book.title}" akan dihapus dari katalog. Buku yang sedang dipinjam atau diajukan tidak dapat dihapus.',
        confirm: 'Hapus',
        danger: true);
    if (!ok || !mounted) return;
    final res = await runAction(context, () async {
      await ref.read(repositoryProvider).deleteBook(book.id);
      return true;
    }, success: 'Buku berhasil dihapus.');
    if (res == true && mounted) {
      refreshAfterChange(ref);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(sessionProvider).value?.isAdmin ?? false;
    return FutureBuilder<Book>(
      future: _future,
      builder: (context, snap) {
        final book = snap.data;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Detail Buku'),
            actions: [
              if (admin && book != null) ...[
                IconButton(tooltip: 'Edit buku', icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(book)),
                IconButton(tooltip: 'Unggah sampul', icon: const Icon(Icons.add_photo_alternate_outlined), onPressed: () => _uploadCover(book)),
                IconButton(tooltip: 'Hapus buku', icon: const Icon(Icons.delete_outline), onPressed: () => _delete(book)),
              ],
            ],
          ),
          bottomNavigationBar: (!admin && book != null) ? _MemberActions(book: book) : null,
          body: snap.connectionState != ConnectionState.done
              ? const LoadingView()
              : snap.hasError
                  ? ErrorView(error: snap.error!, onRetry: () => setState(_load))
                  : _Body(book: book!),
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            BookCover(book: book, width: 112, height: 160, radius: 12),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(book.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.2)),
                const SizedBox(height: 6),
                Text(book.author, style: const TextStyle(color: AppColors.textMuted, fontSize: 15)),
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  StockPill(book),
                  if (book.category != null) Pill(label: book.category!.name, color: AppColors.navy, icon: book.category!.iconData),
                ]),
                const SizedBox(height: 10),
                Text('Tersedia ${book.availableStock} dari ${book.stock} eksemplar',
                    style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
              ]),
            ),
          ]),
        ),
      ),
      const SectionTitle('Informasi Buku'),
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(children: [
            InfoRow('Kode buku', book.code),
            InfoRow('ISBN', book.isbn ?? '-'),
            InfoRow('Penerbit', book.publisher ?? '-'),
            InfoRow('Tahun terbit', book.publishYear?.toString() ?? '-'),
            InfoRow('Jumlah halaman', book.pages?.toString() ?? '-'),
            InfoRow('Lokasi rak', book.shelfLocation ?? '-'),
            InfoRow('Status', book.isActive ? 'Aktif' : 'Nonaktif', valueColor: book.isActive ? AppColors.green : AppColors.red),
          ]),
        ),
      ),
      const SectionTitle('Deskripsi'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            (book.description?.trim().isNotEmpty ?? false) ? book.description! : 'Belum ada deskripsi.',
            style: const TextStyle(height: 1.5),
          ),
        ),
      ),
    ]);
  }
}

class _MemberActions extends ConsumerWidget {
  const _MemberActions({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inCart = ref.watch(cartProvider).any((b) => b.id == book.id);
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.border))),
        child: Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: !book.isAvailable && !inCart
                  ? null
                  : () {
                      final cart = ref.read(cartProvider.notifier);
                      if (inCart) {
                        cart.remove(book);
                        showSnack(context, 'Dihapus dari daftar pinjam.');
                      } else {
                        final err = cart.add(book);
                        showSnack(context, err ?? 'Ditambahkan ke daftar pinjam.', error: err != null);
                      }
                    },
              icon: Icon(inCart ? Icons.remove_circle_outline : Icons.add_circle_outline),
              label: Text(inCart ? 'Batal pilih' : 'Daftar pinjam'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: !book.isAvailable && !inCart
                  ? null
                  : () {
                      if (!inCart) {
                        final err = ref.read(cartProvider.notifier).add(book);
                        if (err != null) {
                          showSnack(context, err, error: true);
                          return;
                        }
                      }
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const CartPage()));
                    },
              icon: const Icon(Icons.send_outlined),
              label: Text(book.isAvailable || inCart ? 'Pinjam' : 'Stok habis'),
            ),
          ),
        ]),
      ),
    );
  }
}
