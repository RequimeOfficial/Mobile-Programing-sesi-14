import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/theme.dart';
import '../models/models.dart';

// ============================ Feedback ============================

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? AppColors.red : AppColors.navyDark,
    ));
}

/// Menjalankan aksi ke API dengan dialog loading, lalu menampilkan pesan.
/// Mengembalikan hasil aksi, atau `null` bila gagal.
Future<T?> runAction<T>(BuildContext context, Future<T> Function() action, {String? success}) async {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: Center(child: Card(child: Padding(padding: EdgeInsets.all(22), child: CircularProgressIndicator()))),
    ),
  );
  try {
    final result = await action();
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      if (success != null) showSnack(context, success);
    }
    return result;
  } on ApiException catch (e) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      showSnack(context, e.message, error: true);
    }
    return null;
  }
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirm = 'Ya',
  bool danger = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.red) : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Dialog satu isian teks (catatan, alasan penolakan, dll).
Future<String?> inputDialog(
  BuildContext context, {
  required String title,
  required String label,
  String confirm = 'Simpan',
  bool required = false,
  String? hint,
  bool danger = false,
}) {
  final ctrl = TextEditingController();
  final formKey = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: TextFormField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          minLines: 2,
          decoration: InputDecoration(labelText: label, hintText: hint),
          validator: (v) => required && (v == null || v.trim().isEmpty) ? '$label wajib diisi.' : null,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.red) : null,
          onPressed: () {
            if (formKey.currentState!.validate()) Navigator.pop(ctx, ctrl.text.trim());
          },
          child: Text(confirm),
        ),
      ],
    ),
  );
}

// ============================ State views ============================

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) => const Center(
        child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()),
      );
}

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.icon, required this.title, this.message, this.action});

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: AppColors.navy.withValues(alpha: 0.07), shape: BoxShape.circle),
            child: Icon(icon, size: 40, color: AppColors.navy),
          ),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted)),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ]),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => EmptyView(
        icon: Icons.cloud_off_outlined,
        title: 'Gagal memuat data',
        message: error is ApiException ? (error as ApiException).message : '$error',
        action: OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Coba lagi')),
      );
}

// ============================ Komponen ============================

/// Sampul buku: gambar dari server bila ada, selain itu sampul warna
/// dengan judul buku.
class BookCover extends StatelessWidget {
  const BookCover({super.key, required this.book, this.width = 64, this.height = 88, this.radius = 10});

  final Book book;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    // Sampul bersifat dekoratif; judul buku sudah dibacakan oleh teks di
    // sebelahnya, sehingga sampul dikecualikan dari pohon aksesibilitas
    // agar pembaca layar tidak membacakan judul dua kali.
    return ExcludeSemantics(child: _cover());
  }

  Widget _cover() {
    final placeholder = Container(
      width: width,
      height: height,
      padding: EdgeInsets.all(width > 90 ? 12 : 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [book.coverColor, Color.lerp(book.coverColor, Colors.black, 0.35)!],
        ),
      ),
      // Sampul kecil (< 56 dp) terlalu sempit untuk judul sehingga kata terpotong;
      // cukup tampilkan ikon karena judul sudah tertulis di sebelah sampul.
      child: width < 56
          ? const Center(child: Icon(Icons.auto_stories, color: Colors.white70, size: 20))
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.auto_stories, color: Colors.white70, size: width > 90 ? 26 : 16),
              const Spacer(),
              Text(
                book.title,
                maxLines: width > 90 ? 4 : 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: width > 90 ? 15 : 9, height: 1.15),
              ),
            ]),
    );
    if (book.coverUrl == null) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(
        book.coverUrl!,
        width: width,
        height: height,
        fit: BoxFit.cover,
        // di web memakai elemen <img> agar gambar dari server lain tetap tampil
        webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.user, this.radius = 24});

  final User user;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.orange,
      child: Text(user.initials,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: radius * 0.7)),
    );
    if (user.photoUrl == null) return fallback;
    return ClipOval(
      child: Image.network(
        user.photoUrl!,
        width: radius * 2,
        height: radius * 2,
        fit: BoxFit.cover,
        webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});

  final LoanStatus status;

  @override
  Widget build(BuildContext context) => Pill(label: status.label, color: status.color);
}

class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
        Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
      ]),
    );
  }
}

class StockPill extends StatelessWidget {
  const StockPill(this.book, {super.key});

  final Book book;

  @override
  Widget build(BuildContext context) => book.isAvailable
      ? Pill(label: 'Stok: ${book.availableStock}', color: AppColors.green)
      : Pill(label: book.isActive ? 'Habis' : 'Nonaktif', color: AppColors.red);
}

class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.value, required this.label, required this.color, this.icon});

  final String value;
  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        child: Column(children: [
          if (icon != null) ...[Icon(icon, color: color, size: 22), const SizedBox(height: 4)],
          FittedBox(
            child: Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
          ),
          const SizedBox(height: 2),
          Text(label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
        ]),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
      child: Row(children: [
        Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ]),
    );
  }
}

/// Baris label–nilai pada halaman detail.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 128, child: Text(label, style: const TextStyle(color: AppColors.textMuted))),
        Expanded(
          child: Text(value, style: TextStyle(fontWeight: FontWeight.w600, color: valueColor)),
        ),
      ]),
    );
  }
}

/// Daftar berhalaman dengan tarik-untuk-muat-ulang dan muat otomatis
/// saat menggulir ke bawah.
class PagedList<T> extends StatefulWidget {
  const PagedList({
    super.key,
    required this.fetch,
    required this.itemBuilder,
    required this.empty,
    this.header,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 96),
    this.separator = 10,
  });

  final Future<Paged<T>> Function(int page) fetch;
  final Widget Function(BuildContext context, T item, VoidCallback reload) itemBuilder;
  final Widget empty;
  final Widget? header;
  final EdgeInsets padding;
  final double separator;

  @override
  State<PagedList<T>> createState() => _PagedListState<T>();
}

class _PagedListState<T> extends State<PagedList<T>> {
  final _items = <T>[];
  final _scroll = ScrollController();
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) _loadMore();
    });
    _reload();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
      _error = null;
    });
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);
    try {
      final res = await widget.fetch(_page + 1);
      if (!mounted) return;
      setState(() {
        _items.addAll(res.items);
        _page = res.page;
        _hasMore = res.hasMore;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_items.isEmpty && _loading) {
      body = const LoadingView();
    } else if (_items.isEmpty && _error != null) {
      body = ErrorView(error: _error!, onRetry: _reload);
    } else if (_items.isEmpty) {
      body = widget.empty;
    } else {
      body = const SizedBox.shrink();
    }
    final showList = _items.isNotEmpty;
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: widget.padding,
        itemCount: (widget.header != null ? 1 : 0) + (showList ? _items.length + 1 : 1),
        separatorBuilder: (_, _) => SizedBox(height: widget.separator),
        itemBuilder: (ctx, i) {
          if (widget.header != null) {
            if (i == 0) return widget.header!;
            i--;
          }
          if (!showList) return SizedBox(height: 420, child: body);
          if (i == _items.length) {
            return _hasMore || _loading
                ? const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
                : const SizedBox(height: 4);
          }
          return widget.itemBuilder(ctx, _items[i], _reload);
        },
      ),
    );
  }
}
