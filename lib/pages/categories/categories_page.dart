import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';

/// Kelola kategori buku (admin): tambah, ubah, hapus.
class CategoriesPage extends ConsumerWidget {
  const CategoriesPage({super.key});

  static const icons = {
    'book': 'Buku umum',
    'code': 'Teknologi',
    'science': 'Sains',
    'history': 'Sejarah',
    'mosque': 'Agama',
    'self': 'Pengembangan diri',
    'child': 'Anak',
    'business': 'Bisnis',
  };

  Future<void> _openForm(BuildContext context, WidgetRef ref, [Category? c]) async {
    final saved = await showDialog<Category>(context: context, builder: (_) => _CategoryDialog(category: c));
    if (saved != null && context.mounted) {
      showSnack(context, c == null ? 'Kategori "${saved.name}" ditambahkan.' : 'Kategori diperbarui.');
      ref.invalidate(categoriesProvider);
      refreshAfterChange(ref);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Category c) async {
    final ok = await confirmDialog(context,
        title: 'Hapus kategori?', message: 'Kategori "${c.name}" akan dihapus.', confirm: 'Hapus', danger: true);
    if (!ok || !context.mounted) return;
    final res = await runAction(context, () async {
      await ref.read(repositoryProvider).deleteCategory(c.id);
      return true;
    }, success: 'Kategori dihapus.');
    if (res == true) ref.invalidate(categoriesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Kategori')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Kategori'),
      ),
      body: categories.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(categoriesProvider)),
        data: (list) => list.isEmpty
            ? const EmptyView(icon: Icons.category_outlined, title: 'Belum ada kategori')
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(categoriesProvider),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final c = list[i];
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                        leading: CircleAvatar(
                          backgroundColor: AppColors.navy.withValues(alpha: 0.08),
                          child: Icon(c.iconData, color: AppColors.navy),
                        ),
                        title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${c.booksCount ?? 0} buku${c.description == null ? '' : ' · ${c.description}'}',
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(tooltip: 'Ubah ${c.name}', icon: const Icon(Icons.edit_outlined), onPressed: () => _openForm(context, ref, c)),
                          IconButton(
                            tooltip: 'Hapus ${c.name}',
                            icon: const Icon(Icons.delete_outline, color: AppColors.red),
                            onPressed: () => _delete(context, ref, c),
                          ),
                        ]),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}

class _CategoryDialog extends ConsumerStatefulWidget {
  const _CategoryDialog({this.category});

  final Category? category;

  @override
  ConsumerState<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends ConsumerState<_CategoryDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.category?.name);
  late final _description = TextEditingController(text: widget.category?.description);
  late String _icon = CategoriesPage.icons.containsKey(widget.category?.icon) ? widget.category!.icon! : 'book';
  bool _saving = false;
  ApiException? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final c = await ref.read(repositoryProvider).saveCategory(
            id: widget.category?.id,
            name: _name.text.trim(),
            description: _description.text.trim().isEmpty ? null : _description.text.trim(),
            icon: _icon,
          );
      if (mounted) Navigator.pop(context, c);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
      _form.currentState!.validate();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.category == null ? 'Tambah Kategori' : 'Ubah Kategori'),
      content: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nama kategori'),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Nama kategori wajib diisi.';
                if (v.trim().length > 100) return 'Nama maksimal 100 karakter.';
                return _error?.field('name');
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Deskripsi (opsional)'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _icon,
              decoration: const InputDecoration(labelText: 'Ikon'),
              items: [
                for (final e in CategoriesPage.icons.entries)
                  DropdownMenuItem(
                    value: e.key,
                    child: Row(children: [
                      Icon(Category(id: 0, name: '', icon: e.key).iconData, size: 20),
                      const SizedBox(width: 8),
                      Text(e.value),
                    ]),
                  ),
              ],
              onChanged: (v) => setState(() => _icon = v ?? 'book'),
            ),
            if (_error != null && _error!.errors.isEmpty) ...[
              const SizedBox(height: 10),
              Text(_error!.message, style: const TextStyle(color: AppColors.red)),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: _saving ? null : _save, child: const Text('Simpan')),
      ],
    );
  }
}
