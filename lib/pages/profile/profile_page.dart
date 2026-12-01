import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../widgets/common.dart';
import '../categories/categories_page.dart';
import '../history_page.dart';
import '../members/members_page.dart';
import '../notifications_page.dart';
import 'edit_profile_page.dart';
import 'password_page.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  Future<void> _changePhoto(BuildContext context, WidgetRef ref) async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    if (file == null || !context.mounted) return;
    final user = await runAction(context, () => ref.read(repositoryProvider).uploadPhoto(file),
        success: 'Foto profil berhasil diperbarui.');
    if (user != null) ref.read(sessionProvider.notifier).setUser(user);
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await confirmDialog(context, title: 'Keluar dari akun?', message: 'Anda perlu login kembali untuk menggunakan BookRent.', confirm: 'Keluar', danger: true);
    if (ok) await ref.read(sessionProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).value;
    if (user == null) return const SizedBox.shrink();

    Widget item(IconData icon, String title, VoidCallback onTap, {String? subtitle, Color? color}) => ListTile(
          leading: Icon(icon, color: color ?? AppColors.navy),
          title: Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: color)),
          subtitle: subtitle == null ? null : Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        );

    void push(Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(children: [
              Stack(children: [
                UserAvatar(user: user, radius: 44),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Material(
                    color: AppColors.navy,
                    shape: const CircleBorder(side: BorderSide(color: Colors.white, width: 2)),
                    child: IconButton(
                      tooltip: 'Ganti foto profil',
                      visualDensity: VisualDensity.compact,
                      iconSize: 18,
                      color: Colors.white,
                      icon: const Icon(Icons.camera_alt_outlined),
                      onPressed: () => _changePhoto(context, ref),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Text(user.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(user.email, style: const TextStyle(color: AppColors.textMuted)),
              const SizedBox(height: 8),
              Pill(
                label: user.isAdmin ? 'Admin Perpustakaan' : 'Anggota · ${user.memberNumber ?? '-'}',
                color: user.isAdmin ? AppColors.orange : AppColors.navy,
              ),
              const Divider(height: 28),
              InfoRow('No. HP', (user.phone?.isNotEmpty ?? false) ? user.phone! : '-'),
              InfoRow('Alamat', (user.address?.isNotEmpty ?? false) ? user.address! : '-'),
              InfoRow('Terdaftar', Fmt.date(user.createdAt?.toLocal())),
            ]),
          ),
        ),
        if (user.isAdmin) ...[
          const SectionTitle('Kelola Data'),
          Card(
            child: Column(children: [
              item(Icons.category_outlined, 'Kelola Kategori', () => push(const CategoriesPage())),
              const Divider(height: 1),
              item(Icons.people_outline, 'Data Anggota', () => push(const MembersPage())),
            ]),
          ),
        ],
        const SectionTitle('Aktivitas'),
        Card(
          child: Column(children: [
            item(Icons.notifications_outlined, 'Notifikasi', () => push(const NotificationsPage())),
            const Divider(height: 1),
            item(Icons.history, 'Riwayat Peminjaman', () => push(const HistoryPage())),
          ]),
        ),
        const SectionTitle('Akun'),
        Card(
          child: Column(children: [
            item(Icons.edit_outlined, 'Ubah Profil', () => push(const EditProfilePage())),
            const Divider(height: 1),
            item(Icons.lock_outline, 'Ubah Password', () => push(const PasswordPage())),
            const Divider(height: 1),
            item(Icons.logout, 'Keluar', () => _logout(context, ref), color: AppColors.red),
          ]),
        ),
        const SizedBox(height: 16),
        const Center(child: Text('BookRent v1.0.0', style: TextStyle(color: AppColors.textMuted, fontSize: 12))),
      ]),
    );
  }
}
