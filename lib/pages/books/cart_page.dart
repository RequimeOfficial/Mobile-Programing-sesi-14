import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../widgets/common.dart';
import '../loans/loan_detail_page.dart';

/// Daftar Pinjam: buku yang dipilih anggota lalu diajukan sekaligus.
class CartPage extends ConsumerStatefulWidget {
  const CartPage({super.key});

  @override
  ConsumerState<CartPage> createState() => _CartPageState();
}

class _CartPageState extends ConsumerState<CartPage> {
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final books = ref.read(cartProvider);
    final ok = await confirmDialog(context,
        title: 'Ajukan peminjaman?',
        message: '${books.length} buku akan diajukan. Admin akan memeriksa pengajuan Anda.',
        confirm: 'Ajukan');
    if (!ok || !mounted) return;
    final loan = await runAction(
      context,
      () => ref.read(repositoryProvider).submitLoan(books.map((b) => b.id).toList(), _notes.text.trim()),
      success: 'Pengajuan peminjaman berhasil dikirim.',
    );
    if (loan == null || !mounted) return;
    ref.read(cartProvider.notifier).clear();
    refreshAfterChange(ref);
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => LoanDetailPage(loanId: loan.id)));
  }

  @override
  Widget build(BuildContext context) {
    final books = ref.watch(cartProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Daftar Pinjam')),
      bottomNavigationBar: books.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.send),
                  label: Text('Ajukan Peminjaman (${books.length} buku)'),
                ),
              ),
            ),
      body: books.isEmpty
          ? EmptyView(
              icon: Icons.shopping_bag_outlined,
              title: 'Daftar pinjam kosong',
              message: 'Tambahkan buku dari katalog terlebih dahulu.',
              action: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Kembali ke katalog')),
            )
          : ListView(padding: const EdgeInsets.all(16), children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: AppColors.blue.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
                child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.info_outline, color: AppColors.blue),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Maksimal ${AppConfig.maxBooks} buku aktif per anggota. Lama pinjam ${AppConfig.loanDays} hari sejak buku diambil; '
                      'keterlambatan dikenakan denda Rp1.000 per buku per hari.',
                      style: TextStyle(color: AppColors.blue, height: 1.4),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              for (final b in books)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                      leading: BookCover(book: b, width: 44, height: 62, radius: 6),
                      title: Text(b.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(b.author),
                      trailing: IconButton(
                        tooltip: 'Hapus ${b.title}',
                        icon: const Icon(Icons.delete_outline, color: AppColors.red),
                        onPressed: () => ref.read(cartProvider.notifier).remove(b),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              TextField(
                controller: _notes,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(labelText: 'Catatan untuk admin (opsional)', alignLabelWithHint: true),
              ),
            ]),
    );
  }
}
