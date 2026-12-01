import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../data/providers.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'loans/loan_detail_page.dart';
import 'loans/loans_page.dart';

/// Riwayat peminjaman yang sudah selesai (dikembalikan, ditolak, dibatalkan).
class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  static const _filters = <String, String?>{
    'Semua': null,
    'Dikembalikan': 'returned',
    'Ditolak': 'rejected',
    'Dibatalkan': 'cancelled',
  };
  String _filter = 'Semua';

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(sessionProvider).value?.isAdmin ?? false;
    final repo = ref.read(repositoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Peminjaman')),
      body: Column(children: [
        Container(
          color: Colors.white,
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final f in _filters.keys)
              ChoiceChip(
                label: Text(f),
                selected: _filter == f,
                showCheckmark: false,
                selectedColor: AppColors.navy,
                labelStyle: TextStyle(color: _filter == f ? Colors.white : AppColors.navy, fontWeight: FontWeight.w600),
                onSelected: (_) => setState(() => _filter = f),
              ),
          ]),
        ),
        const Divider(height: 1),
        Expanded(
          child: PagedList<Loan>(
            key: ValueKey(_filter),
            fetch: (page) => repo.history(page: page, status: _filters[_filter]),
            empty: const EmptyView(
              icon: Icons.history,
              title: 'Riwayat masih kosong',
              message: 'Transaksi yang sudah selesai akan tercatat di sini.',
            ),
            itemBuilder: (ctx, loan, _) => LoanTile(
              loan: loan,
              showMember: admin,
              onTap: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => LoanDetailPage(loanId: loan.id))),
            ),
          ),
        ),
      ]),
    );
  }
}
