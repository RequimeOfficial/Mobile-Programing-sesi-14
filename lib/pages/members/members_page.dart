import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';

/// Data anggota (admin): cari, lihat ringkasan, aktif/nonaktifkan akun.
class MembersPage extends ConsumerStatefulWidget {
  const MembersPage({super.key});

  @override
  ConsumerState<MembersPage> createState() => _MembersPageState();
}

class _MembersPageState extends ConsumerState<MembersPage> {
  Timer? _debounce;
  String _query = '';
  int _version = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _showDetail(User u) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _MemberSheet(user: u),
    );
    if (changed == true) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(repositoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Data Anggota')),
      body: Column(children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(16),
          child: TextField(
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 500), () => setState(() => _query = v.trim()));
            },
            decoration: const InputDecoration(hintText: 'Cari nama, email, atau no. anggota…', prefixIcon: Icon(Icons.search)),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: PagedList<User>(
            key: ValueKey('$_query|$_version'),
            fetch: (page) => repo.users(page: page, search: _query),
            separator: 8,
            empty: const EmptyView(icon: Icons.people_outline, title: 'Anggota tidak ditemukan'),
            itemBuilder: (ctx, u, _) => Card(
              child: ListTile(
                onTap: () => _showDetail(u),
                leading: UserAvatar(user: u, radius: 22),
                title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${u.memberNumber ?? '-'} · ${u.email}', maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Pill(label: u.isActive ? 'Aktif' : 'Nonaktif', color: u.isActive ? AppColors.green : AppColors.red),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _MemberSheet extends ConsumerStatefulWidget {
  const _MemberSheet({required this.user});

  final User user;

  @override
  ConsumerState<_MemberSheet> createState() => _MemberSheetState();
}

class _MemberSheetState extends ConsumerState<_MemberSheet> {
  late Future<(User, Map<String, dynamic>)> _future = ref.read(repositoryProvider).userDetail(widget.user.id);

  Future<void> _toggle(User u) async {
    final ok = await confirmDialog(context,
        title: u.isActive ? 'Nonaktifkan akun?' : 'Aktifkan akun?',
        message: u.isActive
            ? '${u.name} tidak akan bisa login sampai akun diaktifkan kembali.'
            : '${u.name} dapat login dan meminjam buku kembali.',
        confirm: u.isActive ? 'Nonaktifkan' : 'Aktifkan',
        danger: u.isActive);
    if (!ok || !mounted) return;
    final res = await runAction(context, () => ref.read(repositoryProvider).toggleUser(u.id),
        success: u.isActive ? 'Akun dinonaktifkan.' : 'Akun diaktifkan.');
    if (res != null && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(User, Map<String, dynamic>)>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const SizedBox(height: 260, child: LoadingView());
        if (snap.hasError) {
          return SizedBox(
            height: 300,
            child: ErrorView(
              error: snap.error!,
              onRetry: () => setState(() => _future = ref.read(repositoryProvider).userDetail(widget.user.id)),
            ),
          );
        }
        final (u, s) = snap.data!;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              UserAvatar(user: u, radius: 34),
              const SizedBox(height: 10),
              Text(u.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Text(u.memberNumber ?? '-', style: const TextStyle(color: AppColors.textMuted)),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: StatCard(value: '${s['total_loans']}', label: 'Total transaksi', color: AppColors.navy)),
                const SizedBox(width: 8),
                Expanded(child: StatCard(value: '${s['active_loans']}', label: 'Aktif', color: AppColors.green)),
                const SizedBox(width: 8),
                Expanded(child: StatCard(value: Fmt.rupiah(s['unpaid_fine'] ?? 0), label: 'Denda', color: AppColors.red)),
              ]),
              const SizedBox(height: 10),
              InfoRow('Email', u.email),
              InfoRow('No. HP', u.phone ?? '-'),
              InfoRow('Alamat', u.address ?? '-'),
              InfoRow('Status akun', u.isActive ? 'Aktif' : 'Nonaktif', valueColor: u.isActive ? AppColors.green : AppColors.red),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: u.isActive
                    ? OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(foregroundColor: AppColors.red, side: const BorderSide(color: AppColors.red)),
                        onPressed: () => _toggle(u),
                        icon: const Icon(Icons.block),
                        label: const Text('Nonaktifkan Akun'),
                      )
                    : FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: AppColors.green),
                        onPressed: () => _toggle(u),
                        icon: const Icon(Icons.check_circle_outline),
                        label: const Text('Aktifkan Akun'),
                      ),
              ),
            ]),
          ),
        );
      },
    );
  }
}
