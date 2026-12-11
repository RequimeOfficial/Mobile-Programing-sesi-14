import 'package:flutter/material.dart';

import '../../core/theme.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.navy,
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AppLogo(size: 84),
          SizedBox(height: 18),
          Text('BookRent', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
          SizedBox(height: 6),
          Text('Peminjaman Buku Perpustakaan', style: TextStyle(color: Colors.white70)),
          SizedBox(height: 36),
          SizedBox(width: 26, height: 26, child: CircularProgressIndicator(color: AppColors.orange, strokeWidth: 3)),
        ]),
      ),
    );
  }
}

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 64});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.orange,
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Icon(Icons.auto_stories_rounded, color: Colors.white, size: size * 0.56),
    );
  }
}

/// Kerangka halaman login & registrasi: header navy + kartu form.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, required this.title, required this.subtitle, required this.child, this.showBack = false});

  final String title;
  final String subtitle;
  final Widget child;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    // Strip navy tetap di belakang status bar Android agar konten yang digulir
    // tidak bertumpuk dengan jam dan ikon status bar.
    final topInset = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(children: [
        Container(height: topInset, color: AppColors.navy),
        Expanded(
          child: SingleChildScrollView(
            child: Column(children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 64),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(colors: [AppColors.navy, AppColors.navyDark], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (showBack)
                    IconButton(
                      tooltip: 'Kembali',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      padding: EdgeInsets.zero,
                      alignment: Alignment.centerLeft,
                    )
                  else
                    const SizedBox(height: 8),
                  const Row(children: [
                    AppLogo(size: 44),
                    SizedBox(width: 12),
                    Text('BookRent', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                  ]),
                  const SizedBox(height: 22),
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(color: Colors.white70)),
                ]),
              ),
              Transform.translate(
                offset: const Offset(0, -40),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Card(
                        elevation: 2,
                        shadowColor: Colors.black26,
                        child: Padding(padding: const EdgeInsets.all(20), child: child),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
