import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme.dart';
import 'data/providers.dart';
import 'pages/auth/login_page.dart';
import 'pages/auth/splash_page.dart';
import 'pages/home_shell.dart';
import 'widgets/common.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Versi web menyalakan pohon aksesibilitas sejak awal sehingga
  // tombol & isian dapat dibaca pembaca layar dan alat uji otomatis.
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();
  runApp(ProviderScope(
    // kegagalan API ditampilkan ke pengguna, tidak diulang otomatis
    retry: (_, _) => null,
    child: const BookRentApp(),
  ));
}

class BookRentApp extends StatelessWidget {
  const BookRentApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BookRent',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      navigatorKey: navigatorKey,
      locale: const Locale('id'),
      supportedLocales: const [Locale('id'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const SessionGate(),
    );
  }
}

/// Menentukan halaman awal berdasarkan status login dan role.
class SessionGate extends ConsumerWidget {
  const SessionGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return session.when(
      loading: () => const SplashPage(),
      error: (e, _) => Scaffold(body: ErrorView(error: e, onRetry: () => ref.invalidate(sessionProvider))),
      data: (user) => user == null ? const LoginPage() : HomeShell(key: ValueKey(user.id), user: user),
    );
  }
}
