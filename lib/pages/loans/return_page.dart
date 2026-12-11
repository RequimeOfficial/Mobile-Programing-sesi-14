import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';

/// Pencatatan pengembalian oleh admin: kondisi tiap buku (baik/rusak/hilang)
/// dan denda kerusakan. Denda keterlambatan dihitung otomatis oleh server.
class ReturnPage extends ConsumerStatefulWidget {
  const ReturnPage({super.key, required this.loan});

  final Loan loan;

  @override
  ConsumerState<ReturnPage> createState() => _ReturnPageState();
}

class _ReturnPageState extends ConsumerState<ReturnPage> {
  final _form = GlobalKey<FormState>();
  late final Map<int, String> _condition = {for (final d in widget.loan.details) d.book!.id: 'baik'};
  late final Map<int, TextEditingController> _fine = {
    for (final d in widget.loan.details) d.book!.id: TextEditingController(),
  };

  @override
  void dispose() {
    for (final c in _fine.values) {
      c.dispose();
    }
    super.dispose();
  }

  int get _lateDays {
    final due = widget.loan.dueDate;
    if (due == null) return 0;
    final d = -Fmt.daysFromToday(due);
    return d > 0 ? d : 0;
  }

  num get _estimate {
    var total = _lateDays * AppConfig.finePerDay * widget.loan.details.length;
    for (final e in _condition.entries) {
      if (e.value != 'baik') total += int.tryParse(_fine[e.key]!.text) ?? 0;
    }
    return total;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final items = [
      for (final e in _condition.entries)
        {
          'item_id': e.key,
          'condition': e.value,
          'damage_fine': e.value == 'baik' ? 0 : (int.tryParse(_fine[e.key]!.text) ?? 0),
        },
    ];
    final ok = await confirmDialog(context,
        title: 'Simpan pengembalian?', message: 'Perkiraan total denda: ${Fmt.rupiah(_estimate)}.', confirm: 'Simpan');
    if (!ok || !mounted) return;
    final res = await runAction(context, () => ref.read(repositoryProvider).returnLoan(widget.loan.id, items),
        success: 'Pengembalian buku berhasil dicatat.');
    if (res != null && mounted) Navigator.pop(context, res);
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.loan;
    return Scaffold(
      appBar: AppBar(title: const Text('Catat Pengembalian')),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.border))),
          child: Row(children: [
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Perkiraan denda', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                Text(Fmt.rupiah(_estimate),
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: _estimate > 0 ? AppColors.red : AppColors.green)),
              ]),
            ),
            FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save_outlined), label: const Text('Simpan')),
          ]),
        ),
      ),
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Column(children: [
                InfoRow('Transaksi', l.code),
                InfoRow('Anggota', l.member?.name ?? '-'),
                InfoRow('Jatuh tempo', Fmt.date(l.dueDate)),
                InfoRow('Keterlambatan', _lateDays > 0 ? '$_lateDays hari × Rp1.000 × ${l.details.length} buku' : 'Tepat waktu',
                    valueColor: _lateDays > 0 ? AppColors.red : AppColors.green),
              ]),
            ),
          ),
          const SectionTitle('Kondisi buku'),
          for (final d in l.details)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    // node semantics tersendiri agar judul tidak ikut menjadi
                    // label isian denda di bawahnya
                    Semantics(
                      container: true,
                      child: Row(children: [
                        BookCover(book: d.book!, width: 36, height: 50, radius: 5),
                        const SizedBox(width: 10),
                        Expanded(child: Text(d.book!.title, style: const TextStyle(fontWeight: FontWeight.w700))),
                      ]),
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'baik', label: Text('Baik'), icon: Icon(Icons.check_circle_outline)),
                        ButtonSegment(value: 'rusak', label: Text('Rusak'), icon: Icon(Icons.broken_image_outlined)),
                        ButtonSegment(value: 'hilang', label: Text('Hilang'), icon: Icon(Icons.help_outline)),
                      ],
                      selected: {_condition[d.book!.id]!},
                      onSelectionChanged: (s) => setState(() => _condition[d.book!.id] = s.first),
                    ),
                    if (_condition[d.book!.id] != 'baik') ...[
                      const SizedBox(height: 10),
                      Semantics(
                        container: true,
                        child: TextFormField(
                        controller: _fine[d.book!.id],
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(labelText: 'Denda kerusakan/kehilangan (Rp)', prefixText: 'Rp '),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Isi nominal denda (boleh 0).';
                          final n = int.tryParse(v.trim());
                          if (n == null || n < 0) return 'Nominal harus angka ≥ 0.';
                          if (n > 10000000) return 'Nominal maksimal Rp10.000.000.';
                          return null;
                        },
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
