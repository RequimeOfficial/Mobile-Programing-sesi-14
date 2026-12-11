import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../data/providers.dart';
import '../../widgets/common.dart';

class PasswordPage extends ConsumerStatefulWidget {
  const PasswordPage({super.key});

  @override
  ConsumerState<PasswordPage> createState() => _PasswordPageState();
}

class _PasswordPageState extends ConsumerState<PasswordPage> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _saving = false;
  ApiException? _error;

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(repositoryProvider).changePassword(_current.text, _password.text, _confirm.text);
      if (!mounted) return;
      showSnack(context, 'Password berhasil diubah.');
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
      _form.currentState!.validate();
      if (e.errors.isEmpty) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final toggle = IconButton(
      tooltip: _obscure ? 'Tampilkan password' : 'Sembunyikan password',
      icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
      onPressed: () => setState(() => _obscure = !_obscure),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Ubah Password')),
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _current,
            obscureText: _obscure,
            decoration: InputDecoration(labelText: 'Password lama', prefixIcon: const Icon(Icons.lock_outline), suffixIcon: toggle),
            validator: (v) => (v == null || v.isEmpty) ? 'Password lama wajib diisi.' : _error?.field('current_password'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _password,
            obscureText: _obscure,
            decoration: const InputDecoration(labelText: 'Password baru', helperText: 'Minimal 8 karakter', prefixIcon: Icon(Icons.lock_reset)),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Password baru wajib diisi.';
              if (v.length < 8) return 'Password minimal 8 karakter.';
              if (v == _current.text) return 'Password baru harus berbeda dari password lama.';
              return _error?.field('password');
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _confirm,
            obscureText: _obscure,
            decoration: const InputDecoration(labelText: 'Konfirmasi password baru', prefixIcon: Icon(Icons.lock_reset)),
            validator: (v) => v != _password.text ? 'Konfirmasi password tidak sama.' : null,
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Simpan Password'),
          ),
        ]),
      ),
    );
  }
}
