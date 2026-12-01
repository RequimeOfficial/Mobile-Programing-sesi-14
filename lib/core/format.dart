import 'package:intl/intl.dart';

/// Format tampilan angka & tanggal dalam gaya Indonesia.
class Fmt {
  Fmt._();

  static final _rupiah = NumberFormat.currency(locale: 'id', symbol: 'Rp', decimalDigits: 0);
  static const _bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

  static String rupiah(num value) => _rupiah.format(value).replaceAll(' ', ' ').replaceAll('Rp ', 'Rp');

  /// 25 Nov 2026
  static String date(DateTime? d) => d == null ? '-' : '${d.day} ${_bulan[d.month - 1]} ${d.year}';

  /// 25 Nov 2026, 14:05
  static String dateTime(DateTime? d) {
    if (d == null) return '-';
    final l = d.toLocal();
    return '${date(l)}, ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  /// "5 menit lalu", "2 hari lalu", ...
  static String relative(DateTime? d, {DateTime? now}) {
    if (d == null) return '-';
    final diff = (now ?? DateTime.now()).difference(d.toLocal());
    if (diff.inMinutes < 1) return 'baru saja';
    if (diff.inHours < 1) return '${diff.inMinutes} menit lalu';
    if (diff.inDays < 1) return '${diff.inHours} jam lalu';
    if (diff.inDays < 7) return '${diff.inDays} hari lalu';
    return date(d.toLocal());
  }

  /// Selisih hari dari hari ini ke [d] (negatif = sudah lewat).
  static int daysFromToday(DateTime d, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    return DateTime(d.year, d.month, d.day).difference(today).inDays;
  }

  static DateTime? parse(dynamic v) => v == null ? null : DateTime.tryParse('$v');
}
