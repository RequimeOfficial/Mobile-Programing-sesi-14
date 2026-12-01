import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/providers.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'loans/loan_detail_page.dart';

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  int _version = 0;

  Future<void> _readAll() async {
    final res = await runAction(context, () async {
      await ref.read(repositoryProvider).markAllRead();
      return true;
    }, success: 'Semua notifikasi ditandai sudah dibaca.');
    if (res == true) {
      ref.invalidate(unreadCountProvider);
      setState(() => _version++);
    }
  }

  Future<void> _open(AppNotification n, VoidCallback reload) async {
    final repo = ref.read(repositoryProvider);
    if (!n.isRead) {
      try {
        await repo.markRead(n.id);
      } catch (_) {}
      ref.invalidate(unreadCountProvider);
    }
    if (!mounted) return;
    if (n.transactionId != null) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => LoanDetailPage(loanId: n.transactionId!)));
    }
    reload();
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(repositoryProvider);
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          if (unread > 0)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: _readAll,
              icon: const Icon(Icons.done_all),
              label: const Text('Tandai semua'),
            ),
        ],
      ),
      body: PagedList<AppNotification>(
        key: ValueKey(_version),
        fetch: (page) => repo.notifications(page: page),
        separator: 8,
        empty: const EmptyView(
          icon: Icons.notifications_off_outlined,
          title: 'Belum ada notifikasi',
          message: 'Informasi status peminjaman akan muncul di sini.',
        ),
        itemBuilder: (ctx, n, reload) => Card(
          color: n.isRead ? Colors.white : const Color(0xFFFFF8EC),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _open(n, reload),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CircleAvatar(
                  backgroundColor: n.color.withValues(alpha: 0.12),
                  child: Icon(n.icon, color: n.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Text(n.title,
                            style: TextStyle(fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w800)),
                      ),
                      if (!n.isRead)
                        Container(width: 9, height: 9, decoration: const BoxDecoration(color: AppColors.orange, shape: BoxShape.circle)),
                    ]),
                    const SizedBox(height: 4),
                    Text(n.message, style: const TextStyle(height: 1.35)),
                    const SizedBox(height: 6),
                    Text(
                      [Fmt.relative(n.createdAt), if (n.transactionCode != null) n.transactionCode!].join(' · '),
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
