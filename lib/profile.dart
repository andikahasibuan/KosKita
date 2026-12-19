import 'package:flutter/material.dart';

import 'data.dart';
import 'password.dart';
import 'ui.dart';

class Profile extends StatelessWidget {
  const Profile(this.owner, this.repo, this.count, {super.key});
  final Owner owner;
  final KosRepository repo;
  final int? count;

  Future<void> run(
    BuildContext context,
    Future<void> Function() work, [
    String? message,
  ]) async {
    try {
      await work();
      if (context.mounted && message != null) feedbackBar(context, message);
    } catch (e) {
      if (context.mounted) feedbackBar(context, errorText(e), error: true);
    }
  }

  Widget row(IconData icon, String text, {VoidCallback? onTap}) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Icon(icon, color: onTap == null ? blue : muted, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: onTap == null ? 13 : 14),
            ),
          ),
          if (onTap != null)
            const Icon(Icons.chevron_right, color: subtle, size: 18),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text('Profil', style: heading),
      const SizedBox(height: 12),
      Panel(
        child: Row(
          children: [
            Initials(owner.name, owner: true),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(owner.name, style: bold.copyWith(fontSize: 17)),
                  const Text('Pemilik · Kos Alin Biru', style: label),
                ],
              ),
            ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: () => showDialog(
                context: context,
                builder: (_) => _EditProfile(owner, repo),
              ),
              child: const Text('Edit Profil', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Panel(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
        child: Column(
          children: [
            row(Icons.mail_outline, owner.email),
            const Divider(),
            row(Icons.phone_outlined, owner.phone),
            const Divider(),
            row(
              Icons.location_on_outlined,
              'Jl. Empat Lima, Balai Gadang, Padang',
            ),
            const Divider(),
            row(
              Icons.meeting_room_outlined,
              '$roomCount kamar${count == null ? '' : ' · $count penghuni aktif'}',
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Panel(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
        child: Column(
          children: [
            row(
              Icons.lock_outline,
              'Ubah Kata Sandi',
              onTap: () => promptPasswordChange(context, repo, owner.email),
            ),
            const Divider(),
            row(
              Icons.notifications_none,
              'Pengaturan Notifikasi',
              onTap: () => showDialog(
                context: context,
                builder: (ctx) => SimpleDialog(
                  title: const Text('Pengaturan Notifikasi'),
                  children: [
                    SwitchListTile(
                      title: const Text('Izinkan notifikasi'),
                      value: owner.notifications,
                      onChanged: (value) {
                        Navigator.pop(ctx);
                        run(
                          context,
                          () => repo.updateProfile(
                            owner.name,
                            owner.phone,
                            value,
                          ),
                          'Preferensi disimpan.',
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const Divider(),
            row(
              Icons.info_outline,
              'Tentang KostKita',
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'KostKita',
                applicationVersion: '1.0.0',
                children: const [
                  Text('Aplikasi pengelolaan Kos Alin Biru, Padang.'),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: danger,
          side: const BorderSide(color: danger),
        ),
        onPressed: () => run(context, repo.logout),
        icon: const Icon(Icons.logout, size: 18),
        label: const Text('Keluar'),
      ),
    ],
  );
}

class _EditProfile extends StatefulWidget {
  const _EditProfile(this.owner, this.repo);
  final Owner owner;
  final KosRepository repo;
  @override
  State<_EditProfile> createState() => _EditProfileState();
}

class _EditProfileState extends State<_EditProfile> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.owner.name);
  late final phone = TextEditingController(text: widget.owner.phone);
  late final email = TextEditingController(text: widget.owner.email);
  final password = TextEditingController();
  late String loginEmail = widget.owner.email.toLowerCase();
  bool busy = false;
  String? error;

  bool get emailChanged => email.text.trim().toLowerCase() != loginEmail;

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    final newEmail = email.text.trim().toLowerCase();
    final newName = name.text.trim();
    final newPhone = phone.text.trim();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (emailChanged) {
        await widget.repo.changeEmail(newEmail, password.text);
        loginEmail = newEmail;
      }
      await widget.repo.updateProfile(
        newName,
        newPhone,
        widget.owner.notifications,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = loginEmail != widget.owner.email.toLowerCase()
              ? 'Email login sudah diperbarui. Gagal menyimpan profil: ${errorText(e)}'
              : passwordErrorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit Profil'),
    scrollable: true,
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Field('Nama Lengkap', name, limit: 80),
          const SizedBox(height: 12),
          Field(
            'Nomor Telepon',
            phone,
            type: TextInputType.phone,
            limit: 24,
            validator: phoneError,
          ),
          const SizedBox(height: 12),
          Field(
            'Email',
            email,
            type: TextInputType.emailAddress,
            validator: emailError,
            limit: 254,
            enabled: !busy,
            onChanged: (_) => setState(() {}),
          ),
          if (emailChanged) ...[
            const SizedBox(height: 12),
            Field(
              'Kata Sandi Saat Ini',
              password,
              hide: true,
              enabled: !busy,
              icon: Icons.lock_outline,
              validator: (value) => (value ?? '').isEmpty
                  ? 'Kata sandi saat ini wajib diisi.'
                  : null,
            ),
          ],
          if (error != null)
            Text(error!, style: const TextStyle(color: danger)),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(onPressed: busy ? null : save, child: const Text('Simpan')),
    ],
  );
}
