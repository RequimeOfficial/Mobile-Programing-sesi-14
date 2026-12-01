import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import '../home_shell.dart';
import '../loans/loan_detail_page.dart';
import '../loans/loans_page.dart';
import 'member_dashboard_page.dart';

class AdminDashboardPage extends ConsumerWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dash = ref.watch(dashboardProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard Admin'),
        actions: const [
          Padding(padding: EdgeInsets.only(right: 4), child: Center(child: RoleBadge('ADMIN'))),
          NotificationBell(),
          SizedBox(width: 4),
        ],
      ),
      body: dash.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(dashboardProvider)),
        data: (d) {
          final s = Map<String, dynamic>.from(d['stats']);
          final pending = (d['pending_requests'] as List).map((x) => Loan.fromJson(Map<String, dynamic>.from(x))).toList();
          final popular = (d['popular_books'] as List).cast<Map>();

          Widget stat(String key, String label, Color color, IconData icon, {int? tab}) => InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: tab == null ? null : () => ref.read(homeTabProvider.notifier).go(tab),
                child: StatCard(value: '${s[key]}', label: label, color: color, icon: icon),
              );

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(dashboardProvider);
              await ref.read(dashboardProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.98,
                  children: [
                    stat('pending_requests', 'Menunggu persetujuan', AppColors.orange, Icons.hourglass_top_rounded, tab: 2),
                    stat('waiting_pickup', 'Menunggu diambil', AppColors.blue, Icons.thumb_up_alt_outlined, tab: 2),
                    stat('borrowed', 'Sedang dipinjam', AppColors.green, Icons.menu_book, tab: 2),
                    stat('overdue', 'Terlambat', AppColors.red, Icons.warning_amber_rounded, tab: 2),
                    stat('returned', 'Dikembalikan', AppColors.navy, Icons.assignment_turned_in_outlined),
                    stat('total_members', 'Anggota', AppColors.purple, Icons.people_outline),
                  ],
                ),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(children: [
                      _Mini(label: 'Judul buku', value: '${s['total_titles']}'),
                      _Mini(label: 'Stok tersedia', value: '${s['available_stock']}/${s['total_stock']}'),
                      _Mini(label: 'Kategori', value: '${s['total_categories']}'),
                      _Mini(label: 'Denda belum lunas', value: Fmt.rupiah(s['unpaid_fine_total'] ?? 0), color: AppColors.red),
                    ]),
                  ),
                ),
                SectionTitle('Pengajuan Menunggu',
                    action: pending.isEmpty ? null : 'Semua', onAction: () => ref.read(homeTabProvider.notifier).go(2)),
                if (pending.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Row(children: [
                        Icon(Icons.task_alt, color: AppColors.green),
                        SizedBox(width: 12),
                        Expanded(child: Text('Tidak ada pengajuan yang menunggu persetujuan.')),
                      ]),
                    ),
                  )
                else
                  ...pending.map((l) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: LoanTile(
                          loan: l,
                          showMember: true,
                          onTap: () async {
                            await Navigator.push(context, MaterialPageRoute(builder: (_) => LoanDetailPage(loanId: l.id)));
                            refreshAfterChange(ref);
                          },
                        ),
                      )),
                const SectionTitle('Buku Terpopuler'),
                Card(
                  child: Column(children: [
                    for (var i = 0; i < popular.length; i++)
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: i == 0 ? AppColors.orange : AppColors.navy.withValues(alpha: 0.08),
                          foregroundColor: i == 0 ? Colors.white : AppColors.navy,
                          child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        title: Text('${popular[i]['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${popular[i]['author']}'),
                        trailing: Text('${popular[i]['times_borrowed']}x', style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                  ]),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.label, required this.value, this.color = AppColors.navy});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          FittedBox(child: Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: color))),
          const SizedBox(height: 2),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
        ]),
      );
}
