import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';

/// Form tambah / ubah data buku (admin), termasuk unggah sampul.
class BookFormPage extends ConsumerStatefulWidget {
  const BookFormPage({super.key, this.book});

  final Book? book;

  @override
  ConsumerState<BookFormPage> createState() => _BookFormPageState();
}

class _BookFormPageState extends ConsumerState<BookFormPage> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.book?.title);
  late final _author = TextEditingController(text: widget.book?.author);
  late final _isbn = TextEditingController(text: widget.book?.isbn);
  late final _publisher = TextEditingController(text: widget.book?.publisher);
  late final _year = TextEditingController(text: widget.book?.publishYear?.toString());
  late final _pages = TextEditingController(text: widget.book?.pages?.toString());
  late final _stock = TextEditingController(text: widget.book?.stock.toString() ?? '1');
  late final _shelf = TextEditingController(text: widget.book?.shelfLocation);
  late final _description = TextEditingController(text: widget.book?.description);
  late int? _categoryId = widget.book?.category?.id;
  late bool _active = widget.book?.isActive ?? true;
  XFile? _cover;
  Uint8List? _coverBytes;
  bool _saving = false;
  ApiException? _error;

  bool get _editing => widget.book != null;

  @override
  void dispose() {
    for (final c in [_title, _author, _isbn, _publisher, _year, _pages, _stock, _shelf, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickCover() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1200, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > 2 * 1024 * 1024) {
      if (mounted) showSnack(context, 'Ukuran gambar maksimal 2 MB.', error: true);
      return;
    }
    setState(() {
      _cover = file;
      _coverBytes = bytes;
    });
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final repo = ref.read(repositoryProvider);
    try {
      var book = await repo.saveBook({
        'category_id': _categoryId,
        'title': _title.text.trim(),
        'author': _author.text.trim(),
        'isbn': _isbn.text.trim().isEmpty ? null : _isbn.text.trim(),
        'publisher': _publisher.text.trim().isEmpty ? null : _publisher.text.trim(),
        'publish_year': int.tryParse(_year.text.trim()),
        'pages': int.tryParse(_pages.text.trim()),
        'stock': int.parse(_stock.text.trim()),
        'shelf_location': _shelf.text.trim().isEmpty ? null : _shelf.text.trim(),
        'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
        'is_active': _active,
      }, id: widget.book?.id);
      if (_cover != null) book = await repo.uploadCover(book.id, _cover!);
      if (!mounted) return;
      showSnack(context, _editing ? 'Data buku berhasil diperbarui.' : 'Buku baru berhasil ditambahkan.');
      Navigator.pop(context, book);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
      _form.currentState!.validate();
      showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? v, String label) => (v == null || v.trim().isEmpty) ? '$label wajib diisi.' : null;

  String? _intRange(String? v, String label, int min, int max, {bool required = false}) {
    if (v == null || v.trim().isEmpty) return required ? '$label wajib diisi.' : null;
    final n = int.tryParse(v.trim());
    if (n == null) return '$label harus berupa angka.';
    if (n < min || n > max) return '$label harus antara $min dan $max.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider);
    final thisYear = DateTime.now().year;

    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Ubah Buku' : 'Tambah Buku')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                : const Icon(Icons.save_outlined),
            label: Text(_editing ? 'Simpan Perubahan' : 'Simpan Buku'),
          ),
        ),
      ),
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Center(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _pickCover,
              child: Column(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _coverBytes != null
                      ? Image.memory(_coverBytes!, width: 110, height: 150, fit: BoxFit.cover)
                      : widget.book != null
                          ? BookCover(book: widget.book!, width: 110, height: 150)
                          : Container(
                              width: 110,
                              height: 150,
                              color: AppColors.navy.withValues(alpha: 0.06),
                              child: const Icon(Icons.image_outlined, size: 40, color: AppColors.textMuted),
                            ),
                ),
                const SizedBox(height: 6),
                Text(_cover == null ? 'Pilih gambar sampul' : _cover!.name,
                    style: const TextStyle(color: AppColors.blue, fontWeight: FontWeight.w600)),
                const Text('JPG/PNG/WEBP, maks. 2 MB', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
              ]),
            ),
          ),
          const SizedBox(height: 18),
          categories.when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text('Gagal memuat kategori: $e', style: const TextStyle(color: AppColors.red)),
            data: (list) => DropdownButtonFormField<int>(
              initialValue: list.any((c) => c.id == _categoryId) ? _categoryId : null,
              decoration: const InputDecoration(labelText: 'Kategori *', prefixIcon: Icon(Icons.category_outlined)),
              items: [for (final c in list) DropdownMenuItem(value: c.id, child: Text(c.name))],
              onChanged: (v) => setState(() => _categoryId = v),
              validator: (v) => v == null ? 'Kategori wajib dipilih.' : _error?.field('category_id'),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Judul buku *'),
            validator: (v) => _required(v, 'Judul') ?? (v!.length > 200 ? 'Judul maksimal 200 karakter.' : _error?.field('title')),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _author,
            decoration: const InputDecoration(labelText: 'Penulis *'),
            validator: (v) => _required(v, 'Penulis') ?? _error?.field('author'),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextFormField(
                controller: _isbn,
                decoration: const InputDecoration(labelText: 'ISBN'),
                validator: (v) => (v != null && v.length > 20) ? 'ISBN maksimal 20 karakter.' : _error?.field('isbn'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _publisher,
                decoration: const InputDecoration(labelText: 'Penerbit'),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextFormField(
                controller: _year,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Tahun terbit'),
                validator: (v) => _intRange(v, 'Tahun terbit', 1900, thisYear) ?? _error?.field('publish_year'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _pages,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Halaman'),
                validator: (v) => _intRange(v, 'Halaman', 1, 65000) ?? _error?.field('pages'),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextFormField(
                controller: _stock,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Stok *'),
                validator: (v) => _intRange(v, 'Stok', 0, 9999, required: true) ?? _error?.field('stock'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _shelf,
                decoration: const InputDecoration(labelText: 'Lokasi rak'),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          TextFormField(
            controller: _description,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Deskripsi', alignLabelWithHint: true),
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Buku aktif'),
            subtitle: const Text('Buku nonaktif tidak dapat dipinjam anggota.'),
            value: _active,
            onChanged: (v) => setState(() => _active = v),
          ),
        ]),
      ),
    );
  }
}
