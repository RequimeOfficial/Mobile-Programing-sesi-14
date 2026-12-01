import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import '../books/book_detail_page.dart';
import '../home_shell.dart';
import '../loans/loan_detail_page.dart';
import '../loans/loans_page.dart';

class MemberDashboardPage extends ConsumerWidget {
  const MemberDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).value!;
    final dash = ref.watch(dashboardProvider);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Halo, ${user.name.split(' ').first}'),
          Text(user.memberNumber ?? 'Anggota', style: const TextStyle(fontSize: 12, color: Colors.white70, fontWeight: FontWeight.w500)),
        ]),
        actions: const [
          Padding(padding: EdgeInsets.only(right: 4), child: Center(child: RoleBadge('ANGGOTA'))),
          NotificationBell(),
          SizedBox(width: 4),
        ],
      ),
      body: dash.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(dashboardProvider)),
        data: (d) {
          final s = Map<String, dynamic>.from(d['stats']);
          final active = (d['active_loans'] as List).map((x) => Loan.fromJson(Map<String, dynamic>.from(x))).toList();
          final categories = (d['categories'] as List).map((x) => Category.fromJson(Map<String, dynamic>.from(x))).toList();
          final latest = (d['latest_books'] as List).map((x) => Book.fromJson(Map<String, dynamic>.from(x))).toList();
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(dashboardProvider);
              ref.invalidate(unreadCountProvider);
              await ref.read(dashboardProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                Row(children: [
                  Expanded(child: StatCard(value: '${s['borrowed_books']}', label: 'Buku dipinjam', color: AppColors.navy, icon: Icons.menu_book)),
                  const SizedBox(width: 10),
                  Expanded(child: StatCard(value: '${s['remaining_quota']}', label: 'Sisa kuota', color: AppColors.orange, icon: Icons.inventory_2_outlined)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatCard(
                      value: Fmt.rupiah(s['unpaid_fine'] ?? 0),
                      label: 'Denda',
                      color: (s['unpaid_fine'] ?? 0) > 0 ? AppColors.red : AppColors.green,
                      icon: Icons.payments_outlined,
                    ),
                  ),
                ]),
                _Reminder(stats: s),
                SectionTitle('Kategori',
                    action: 'Lihat katalog', onAction: () => ref.read(homeTabProvider.notifier).go(1)),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final c = categories[i];
                      return ActionChip(
                        avatar: Icon(c.iconData, size: 18, color: AppColors.navy),
                        label: Text('${c.name} (${c.booksCount ?? 0})'),
                        onPressed: () {
                          ref.read(catalogCategoryProvider.notifier).set(c.id);
                          ref.read(homeTabProvider.notifier).go(1);
                        },
                      );
                    },
                  ),
                ),
                const SectionTitle('Buku Terbaru'),
                SizedBox(
                  height: 205,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: latest.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) {
                      final b = latest[i];
                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BookDetailPage(bookId: b.id))),
                        child: SizedBox(
                          width: 104,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            BookCover(book: b, width: 104, height: 146),
                            const SizedBox(height: 6),
                            Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                            Text(b.author, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                          ]),
                        ),
                      );
                    },
                  ),
                ),
                SectionTitle('Peminjaman Aktif',
                    action: active.isEmpty ? null : 'Semua', onAction: () => ref.read(homeTabProvider.notifier).go(2)),
                if (active.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(children: [
                        const Icon(Icons.inbox_outlined, color: AppColors.textMuted),
                        const SizedBox(width: 12),
                        const Expanded(child: Text('Belum ada peminjaman aktif. Pilih buku di katalog untuk mulai meminjam.')),
                        TextButton(onPressed: () => ref.read(homeTabProvider.notifier).go(1), child: const Text('Katalog')),
                      ]),
                    ),
                  )
                else
                  ...active.map((l) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: LoanTile(
                          loan: l,
                          onTap: () async {
                            await Navigator.push(context, MaterialPageRoute(builder: (_) => LoanDetailPage(loanId: l.id)));
                            ref.invalidate(dashboardProvider);
                          },
                        ),
                      )),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Reminder extends StatelessWidget {
  const _Reminder({required this.stats});

  final Map<String, dynamic> stats;

  @override
  Widget build(BuildContext context) {
    final overdue = (stats['overdue_loans'] ?? 0) as int;
    final pending = (stats['pending_requests'] ?? 0) as int;
    final due = Fmt.parse(stats['nearest_due_date']);
    String? text;
    var color = AppColors.orange;
    var icon = Icons.alarm;
    if (overdue > 0) {
      text = 'Ada $overdue peminjaman terlambat. Segera kembalikan buku untuk menghindari denda bertambah.';
      color = AppColors.red;
      icon = Icons.warning_amber_rounded;
    } else if (due != null) {
      final days = Fmt.daysFromToday(due);
      text = days == 0
          ? 'Jatuh tempo pengembalian hari ini (${Fmt.date(due)}).'
          : 'Jatuh tempo terdekat ${Fmt.date(due)} ($days hari lagi).';
    } else if (pending > 0) {
      text = '$pending pengajuan menunggu persetujuan admin.';
      color = AppColors.blue;
      icon = Icons.hourglass_top_rounded;
    }
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w600))),
        ]),
      ),
    );
  }
}

class RoleBadge extends StatelessWidget {
  const RoleBadge(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(20)),
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
      );
}
