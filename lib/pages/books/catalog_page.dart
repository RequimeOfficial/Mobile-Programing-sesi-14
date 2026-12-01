import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import '../categories/categories_page.dart';
import '../home_shell.dart';
import 'book_detail_page.dart';
import 'book_form_page.dart';
import 'cart_page.dart';

/// Katalog buku (anggota) sekaligus daftar Kelola Buku (admin):
/// pencarian, filter ketersediaan & kategori, serta urutan.
class CatalogPage extends ConsumerStatefulWidget {
  const CatalogPage({super.key, this.admin = false});

  final bool admin;

  @override
  ConsumerState<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends ConsumerState<CatalogPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  bool _availableOnly = false;
  String _sort = 'latest';

  static const _sorts = {'latest': 'Terbaru', 'title': 'Judul A–Z', 'popular': 'Terpopuler'};

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () => setState(() => _query = v.trim()));
  }

  Future<void> _openBook(Book b) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => BookDetailPage(bookId: b.id)));
  }

  @override
  Widget build(BuildContext context) {
    final categoryId = ref.watch(catalogCategoryProvider);
    final version = ref.watch(dataVersionProvider);
    final categories = ref.watch(categoriesProvider).value ?? const <Category>[];
    final cart = ref.watch(cartProvider);
    final repo = ref.read(repositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.admin ? 'Kelola Buku' : 'Katalog Buku'),
        actions: [
          if (widget.admin)
            IconButton(
              tooltip: 'Kelola kategori',
              icon: const Icon(Icons.category_outlined),
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoriesPage()));
                ref.invalidate(categoriesProvider);
              },
            ),
          const NotificationBell(),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: widget.admin
          ? FloatingActionButton.extended(
              onPressed: () async {
                final saved = await Navigator.push<Book>(context, MaterialPageRoute(builder: (_) => const BookFormPage()));
                if (saved != null) refreshAfterChange(ref);
              },
              icon: const Icon(Icons.add),
              label: const Text('Tambah Buku'),
            )
          : cart.isEmpty
              ? null
              : FloatingActionButton.extended(
                  backgroundColor: AppColors.orange,
                  foregroundColor: Colors.white,
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CartPage())),
                  icon: Badge(label: Text('${cart.length}'), child: const Icon(Icons.shopping_bag_outlined)),
                  label: const Text('Daftar Pinjam'),
                ),
      body: Column(children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Column(children: [
            TextField(
              controller: _search,
              onChanged: _onSearch,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cari judul, penulis, ISBN, atau kode…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Hapus pencarian',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                FilterChip(
                  label: const Text('Tersedia'),
                  selected: _availableOnly,
                  onSelected: (v) => setState(() => _availableOnly = v),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Semua kategori'),
                  selected: categoryId == null,
                  onSelected: (_) => ref.read(catalogCategoryProvider.notifier).set(null),
                ),
                for (final c in categories) ...[
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(c.name),
                    selected: categoryId == c.id,
                    onSelected: (_) => ref.read(catalogCategoryProvider.notifier).set(categoryId == c.id ? null : c.id),
                  ),
                ],
              ]),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: PopupMenuButton<String>(
                tooltip: 'Urutkan',
                initialValue: _sort,
                onSelected: (v) => setState(() => _sort = v),
                itemBuilder: (_) => [for (final e in _sorts.entries) PopupMenuItem(value: e.key, child: Text(e.value))],
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.sort, size: 18, color: AppColors.textMuted),
                    const SizedBox(width: 4),
                    Text('Urutkan: ${_sorts[_sort]}', style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            ),
          ]),
        ),
        const Divider(height: 1),
        Expanded(
          child: PagedList<Book>(
            key: ValueKey('$_query|$_availableOnly|$categoryId|$_sort|$version'),
            fetch: (page) => repo.books(
              page: page,
              search: _query,
              categoryId: categoryId,
              availableOnly: _availableOnly,
              sort: _sort,
            ),
            empty: EmptyView(
              icon: Icons.search_off,
              title: 'Buku tidak ditemukan',
              message: _query.isEmpty ? 'Belum ada buku pada filter ini.' : 'Tidak ada buku yang cocok dengan "$_query".',
            ),
            itemBuilder: (ctx, book, _) => BookTile(
              book: book,
              onTap: () => _openBook(book),
              trailing: widget.admin ? null : _CartButton(book: book),
            ),
          ),
        ),
      ]),
    );
  }
}

class _CartButton extends ConsumerWidget {
  const _CartButton({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inCart = ref.watch(cartProvider).any((b) => b.id == book.id);
    return IconButton(
      tooltip: inCart ? 'Hapus dari daftar pinjam' : 'Tambah ke daftar pinjam',
      onPressed: !book.isAvailable && !inCart
          ? null
          : () {
              final cart = ref.read(cartProvider.notifier);
              if (inCart) {
                cart.remove(book);
                showSnack(context, '"${book.title}" dihapus dari daftar pinjam.');
              } else {
                final err = cart.add(book);
                showSnack(context, err ?? '"${book.title}" ditambahkan ke daftar pinjam.', error: err != null);
              }
            },
      icon: Icon(
        inCart ? Icons.check_circle : Icons.add_circle_outline,
        color: inCart ? AppColors.green : (book.isAvailable ? AppColors.navy : AppColors.border),
        size: 28,
      ),
    );
  }
}

class BookTile extends StatelessWidget {
  const BookTile({super.key, required this.book, this.onTap, this.trailing});

  final Book book;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            BookCover(book: book),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 2),
                Text(book.author, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.textMuted)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  StockPill(book),
                  if (book.category != null)
                    Text(book.category!.name, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                ]),
              ]),
            ),
            ?trailing,
          ]),
        ),
      ),
    );
  }
}
