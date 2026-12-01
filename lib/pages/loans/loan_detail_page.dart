import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import 'return_page.dart';

/// Detail transaksi + aksi sesuai status dan role:
/// anggota membatalkan pengajuan; admin menyetujui/menolak,
/// mengonfirmasi pengambilan, mencatat pengembalian, dan pelunasan denda.
class LoanDetailPage extends ConsumerStatefulWidget {
  const LoanDetailPage({super.key, required this.loanId});

  final int loanId;

  @override
  ConsumerState<LoanDetailPage> createState() => _LoanDetailPageState();
}

class _LoanDetailPageState extends ConsumerState<LoanDetailPage> {
  late Future<Loan> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _future = ref.read(repositoryProvider).loan(widget.loanId);

  Future<void> _act(Future<Loan> Function() action, String success) async {
    final res = await runAction(context, action, success: success);
    if (res != null && mounted) {
      refreshAfterChange(ref);
      setState(() => _future = Future.value(res));
    }
  }

  Future<void> _cancel(Loan l) async {
    final ok = await confirmDialog(context,
        title: 'Batalkan pengajuan?', message: 'Pengajuan ${l.code} akan dibatalkan.', confirm: 'Batalkan', danger: true);
    if (ok) await _act(() => ref.read(repositoryProvider).cancelLoan(l.id), 'Pengajuan dibatalkan.');
  }

  Future<void> _approve(Loan l) async {
    final note = await inputDialog(context,
        title: 'Setujui pengajuan', label: 'Catatan untuk anggota (opsional)', hint: 'Contoh: ambil di meja sirkulasi', confirm: 'Setujui');
    if (note != null) {
      await _act(() => ref.read(repositoryProvider).approveLoan(l.id, note.isEmpty ? null : note), 'Pengajuan disetujui.');
    }
  }

  Future<void> _reject(Loan l) async {
    final reason = await inputDialog(context,
        title: 'Tolak pengajuan', label: 'Alasan penolakan', required: true, confirm: 'Tolak', danger: true);
    if (reason != null) await _act(() => ref.read(repositoryProvider).rejectLoan(l.id, reason), 'Pengajuan ditolak.');
  }

  Future<void> _pickup(Loan l) async {
    final ok = await confirmDialog(context,
        title: 'Konfirmasi pengambilan',
        message: 'Anggota sudah mengambil ${l.totalItems} buku? Jatuh tempo diatur ${AppConfig.loanDays} hari dari hari ini.',
        confirm: 'Konfirmasi');
    if (ok) await _act(() => ref.read(repositoryProvider).pickupLoan(l.id), 'Buku tercatat sudah diambil.');
  }

  Future<void> _return(Loan l) async {
    final res = await Navigator.push<Loan>(context, MaterialPageRoute(builder: (_) => ReturnPage(loan: l)));
    if (res != null && mounted) {
      refreshAfterChange(ref);
      setState(() => _future = Future.value(res));
    }
  }

  Future<void> _payFine(Loan l) async {
    final ok = await confirmDialog(context,
        title: 'Konfirmasi pembayaran denda', message: 'Denda ${Fmt.rupiah(l.totalFine)} sudah dibayar anggota?', confirm: 'Lunas');
    if (ok) await _act(() => ref.read(repositoryProvider).payFine(l.id), 'Pembayaran denda dikonfirmasi.');
  }

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(sessionProvider).value?.isAdmin ?? false;
    return FutureBuilder<Loan>(
      future: _future,
      builder: (context, snap) {
        final loan = snap.data;
        return Scaffold(
          appBar: AppBar(title: const Text('Detail Peminjaman')),
          bottomNavigationBar: loan == null ? null : _actions(loan, admin),
          body: snap.connectionState != ConnectionState.done
              ? const LoadingView()
              : snap.hasError
                  ? ErrorView(error: snap.error!, onRetry: () => setState(_load))
                  : RefreshIndicator(
                      onRefresh: () async {
                        setState(_load);
                        await _future;
                      },
                      child: _Body(loan: loan!, admin: admin),
                    ),
        );
      },
    );
  }

  Widget? _actions(Loan l, bool admin) {
    final buttons = <Widget>[];
    if (!admin && l.status == LoanStatus.pending) {
      buttons.add(Expanded(
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.red),
          onPressed: () => _cancel(l),
          icon: const Icon(Icons.cancel_outlined),
          label: const Text('Batalkan Pengajuan'),
        ),
      ));
    }
    if (admin) {
      switch (l.status) {
        case LoanStatus.pending:
          buttons
            ..add(Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.red, side: const BorderSide(color: AppColors.red)),
                onPressed: () => _reject(l),
                child: const Text('Tolak'),
              ),
            ))
            ..add(const SizedBox(width: 10))
            ..add(Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.green),
                onPressed: () => _approve(l),
                child: const Text('Setujui'),
              ),
            ));
        case LoanStatus.approved:
          buttons.add(Expanded(
            child: FilledButton.icon(
              onPressed: () => _pickup(l),
              icon: const Icon(Icons.how_to_reg_outlined),
              label: const Text('Konfirmasi Pengambilan'),
            ),
          ));
        case LoanStatus.borrowed:
        case LoanStatus.overdue:
          buttons.add(Expanded(
            child: FilledButton.icon(
              onPressed: () => _return(l),
              icon: const Icon(Icons.assignment_return_outlined),
              label: const Text('Catat Pengembalian'),
            ),
          ));
        case LoanStatus.returned when l.hasUnpaidFine:
          buttons.add(Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.green),
              onPressed: () => _payFine(l),
              icon: const Icon(Icons.payments_outlined),
              label: const Text('Konfirmasi Denda Lunas'),
            ),
          ));
        default:
          break;
      }
    }
    if (buttons.isEmpty) return null;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.border))),
        child: Row(children: buttons),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.loan, required this.admin});

  final Loan loan;
  final bool admin;

  @override
  Widget build(BuildContext context) {
    final l = loan;
    final lateDays = (l.status == LoanStatus.overdue && l.dueDate != null) ? -Fmt.daysFromToday(l.dueDate!) : 0;
    return ListView(padding: const EdgeInsets.all(16), physics: const AlwaysScrollableScrollPhysics(), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(l.code, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
              StatusChip(l.status),
            ]),
            const SizedBox(height: 6),
            if (l.dueDate != null && (l.status == LoanStatus.borrowed || l.status == LoanStatus.overdue))
              Text(
                l.status == LoanStatus.overdue
                    ? 'Terlambat $lateDays hari (jatuh tempo ${Fmt.date(l.dueDate)})'
                    : 'Jatuh tempo: ${Fmt.date(l.dueDate)}',
                style: TextStyle(color: l.status == LoanStatus.overdue ? AppColors.red : AppColors.textMuted, fontWeight: FontWeight.w600),
              )
            else
              Text('Diajukan ${Fmt.dateTime(l.requestDate)}', style: const TextStyle(color: AppColors.textMuted)),
            if (l.status == LoanStatus.approved && l.pickupDeadline != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.blue.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
                child: Text(
                  'Silakan ambil buku di perpustakaan sebelum ${Fmt.dateTime(l.pickupDeadline)}. Lewat batas waktu, pengajuan dibatalkan otomatis.',
                  style: const TextStyle(color: AppColors.blue, height: 1.4),
                ),
              ),
            ],
          ]),
        ),
      ),
      if (admin && l.member != null) ...[
        const SectionTitle('Anggota'),
        Card(
          child: ListTile(
            leading: UserAvatar(user: l.member!),
            title: Text(l.member!.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${l.member!.memberNumber ?? '-'} · ${l.member!.email}'),
          ),
        ),
      ],
      const SectionTitle('Status'),
      Card(child: Padding(padding: const EdgeInsets.all(16), child: _Timeline(loan: l))),
      SectionTitle('Buku (${l.details.length})'),
      ...l.details.map((d) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  if (d.book != null) BookCover(book: d.book!, width: 44, height: 62, radius: 6),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(d.book?.title ?? '-', style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(d.book?.author ?? '', style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
                      if (d.condition != null) ...[
                        const SizedBox(height: 4),
                        Wrap(spacing: 6, children: [
                          Pill(
                            label: 'Kondisi: ${d.condition}',
                            color: d.condition == 'baik' ? AppColors.green : AppColors.red,
                          ),
                          if (d.lateDays > 0) Pill(label: 'Telat ${d.lateDays} hari', color: AppColors.orange),
                        ]),
                      ],
                    ]),
                  ),
                  if (d.subtotalFine > 0)
                    Text(Fmt.rupiah(d.subtotalFine), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.red)),
                ]),
              ),
            ),
          )),
      const SectionTitle('Rincian'),
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(children: [
            InfoRow('Tanggal pinjam', Fmt.date(l.borrowDate)),
            InfoRow('Jatuh tempo', Fmt.date(l.dueDate)),
            InfoRow('Tanggal kembali', Fmt.date(l.returnDate)),
            if (l.approvedBy != null) InfoRow('Diproses oleh', l.approvedBy!),
            InfoRow(
              'Total denda',
              l.totalFine > 0 ? '${Fmt.rupiah(l.totalFine)} (${l.fineStatus == 'paid' ? 'lunas' : 'belum dibayar'})' : 'Tidak ada',
              valueColor: l.hasUnpaidFine ? AppColors.red : (l.totalFine > 0 ? AppColors.green : null),
            ),
            if (l.notes?.isNotEmpty ?? false) InfoRow('Catatan anggota', l.notes!),
            if (l.adminNote?.isNotEmpty ?? false)
              InfoRow(l.status == LoanStatus.rejected ? 'Alasan ditolak' : 'Catatan admin', l.adminNote!,
                  valueColor: l.status == LoanStatus.rejected ? AppColors.red : null),
          ]),
        ),
      ),
      const SizedBox(height: 12),
    ]);
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.loan});

  final Loan loan;

  @override
  Widget build(BuildContext context) {
    final l = loan;
    final steps = <(String, String?, bool, Color)>[
      ('Diajukan', Fmt.dateTime(l.requestDate), true, AppColors.green),
    ];
    if (l.status == LoanStatus.rejected) {
      steps.add(('Ditolak', l.adminNote, true, AppColors.red));
    } else if (l.status == LoanStatus.cancelled) {
      steps.add(('Dibatalkan', null, true, AppColors.textMuted));
    } else {
      final approved = l.approvedAt != null;
      final borrowed = l.borrowDate != null;
      final returned = l.status == LoanStatus.returned;
      steps
        ..add(('Disetujui', approved ? Fmt.dateTime(l.approvedAt) : null, approved, AppColors.green))
        ..add(('Diambil', borrowed ? Fmt.date(l.borrowDate) : null, borrowed, AppColors.green));
      if (l.status == LoanStatus.overdue) steps.add(('Terlambat', 'Lewat jatuh tempo ${Fmt.date(l.dueDate)}', true, AppColors.red));
      steps.add(('Dikembalikan', returned ? Fmt.date(l.returnDate) : null, returned, AppColors.green));
    }
    return Column(children: [
      for (var i = 0; i < steps.length; i++)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Column(children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: steps[i].$3 ? steps[i].$4 : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: steps[i].$3 ? steps[i].$4 : AppColors.border, width: 2),
                ),
                child: steps[i].$3 ? const Icon(Icons.check, size: 12, color: Colors.white) : null,
              ),
              if (i < steps.length - 1)
                Expanded(child: Container(width: 2, color: steps[i + 1].$3 ? steps[i + 1].$4 : AppColors.border)),
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(steps[i].$1,
                      style: TextStyle(fontWeight: FontWeight.w700, color: steps[i].$3 ? null : AppColors.textMuted)),
                  if (steps[i].$2 != null)
                    Text(steps[i].$2!, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                ]),
              ),
            ),
          ]),
        ),
    ]);
  }
}
