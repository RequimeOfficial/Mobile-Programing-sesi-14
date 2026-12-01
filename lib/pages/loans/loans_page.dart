import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import '../history_page.dart';
import '../home_shell.dart';
import 'loan_detail_page.dart';

/// Daftar peminjaman. Anggota melihat miliknya sendiri; admin melihat semua
/// transaksi untuk diverifikasi (setujui/tolak, pengambilan, pengembalian).
class LoansPage extends ConsumerStatefulWidget {
  const LoansPage({super.key, this.admin = false});

  final bool admin;

  @override
  ConsumerState<LoansPage> createState() => _LoansPageState();
}

class _LoansPageState extends ConsumerState<LoansPage> {
  static const _filters = <String, String?>{
    'Semua': null,
    'Menunggu': 'pending',
    'Disetujui': 'approved',
    'Dipinjam': 'borrowed',
    'Terlambat': 'overdue',
    'Selesai': 'returned,rejected,cancelled',
  };

  late String _filter = widget.admin ? 'Menunggu' : 'Semua';
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final version = ref.watch(dataVersionProvider);
    final repo = ref.read(repositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.admin ? 'Transaksi Peminjaman' : 'Peminjaman Saya'),
        actions: [
          IconButton(
            tooltip: 'Riwayat',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HistoryPage())),
          ),
          const NotificationBell(),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(children: [
            if (widget.admin) ...[
              TextField(
                controller: _search,
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 500), () => setState(() => _query = v.trim()));
                },
                decoration: const InputDecoration(
                  hintText: 'Cari kode transaksi / nama / no. anggota…',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 10),
            ],
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _filters.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final label = _filters.keys.elementAt(i);
                  return ChoiceChip(
                    label: Text(label),
                    selected: _filter == label,
                    selectedColor: AppColors.orange,
                    labelStyle: TextStyle(
                      color: _filter == label ? Colors.white : AppColors.navy,
                      fontWeight: FontWeight.w600,
                    ),
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _filter = label),
                  );
                },
              ),
            ),
          ]),
        ),
        const Divider(height: 1),
        Expanded(
          child: PagedList<Loan>(
            key: ValueKey('$_filter|$_query|$version'),
            fetch: (page) => repo.loans(page: page, status: _filters[_filter], search: _query),
            empty: EmptyView(
              icon: Icons.receipt_long_outlined,
              title: 'Belum ada transaksi',
              message: widget.admin
                  ? 'Tidak ada transaksi dengan status "$_filter".'
                  : 'Pinjam buku dari katalog, pengajuan Anda akan tampil di sini.',
              action: widget.admin
                  ? null
                  : OutlinedButton(
                      onPressed: () => ref.read(homeTabProvider.notifier).go(1),
                      child: const Text('Buka katalog'),
                    ),
            ),
            itemBuilder: (ctx, loan, reload) => LoanTile(
              loan: loan,
              showMember: widget.admin,
              onTap: () async {
                await Navigator.push(ctx, MaterialPageRoute(builder: (_) => LoanDetailPage(loanId: loan.id)));
                reload();
              },
            ),
          ),
        ),
      ]),
    );
  }
}

/// Kartu ringkas satu transaksi peminjaman.
class LoanTile extends StatelessWidget {
  const LoanTile({super.key, required this.loan, this.onTap, this.showMember = false});

  final Loan loan;
  final VoidCallback? onTap;
  final bool showMember;

  @override
  Widget build(BuildContext context) {
    String info;
    switch (loan.status) {
      case LoanStatus.pending:
        info = 'Diajukan ${Fmt.dateTime(loan.requestDate)}';
      case LoanStatus.approved:
        info = 'Ambil sebelum ${Fmt.dateTime(loan.pickupDeadline)}';
      case LoanStatus.borrowed:
      case LoanStatus.overdue:
        info = 'Jatuh tempo ${Fmt.date(loan.dueDate)}';
      case LoanStatus.returned:
        info = 'Dikembalikan ${Fmt.date(loan.returnDate)}';
      default:
        info = 'Diajukan ${Fmt.date(loan.requestDate)}';
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(loan.code, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
              StatusChip(loan.status),
            ]),
            if (showMember && loan.member != null) ...[
              const SizedBox(height: 6),
              Row(children: [
                const Icon(Icons.person_outline, size: 16, color: AppColors.textMuted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text('${loan.member!.name} · ${loan.member!.memberNumber ?? '-'}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ]),
            ],
            const SizedBox(height: 6),
            Text(loan.bookTitles, maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
            Row(children: [
              Icon(loan.status.icon, size: 15, color: loan.status.color),
              const SizedBox(width: 6),
              Expanded(child: Text(info, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted))),
              Text('${loan.totalItems} buku', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              if (loan.totalFine > 0) ...[
                const SizedBox(width: 8),
                Pill(
                  label: Fmt.rupiah(loan.totalFine),
                  color: loan.hasUnpaidFine ? AppColors.red : AppColors.green,
                ),
              ],
            ]),
          ]),
        ),
      ),
    );
  }
}
