import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'data.dart';
import 'ui.dart';

/// Verifies the current password, then replaces it with the new one.
///
/// Firebase requires a recent credential before a password update, so the old
/// password is checked first. The dialog stays open while the request runs and
/// only closes once the new password is active.
Future<void> promptPasswordChange(
  BuildContext context,
  KosRepository repo,
  String email,
) async {
  final changed = await showDialog<bool>(
    context: context,
    builder: (_) => _ChangePasswordDialog(repo, email),
  );
  if (changed == true && context.mounted) {
    feedbackBar(context, 'Kata sandi berhasil diubah.');
  }
}

String passwordErrorText(
  Object error, {
  String wrongPassword = 'Kata sandi saat ini salah.',
}) => switch (error) {
  DataConflict() => error.message,
  FirebaseException(
    code: 'wrong-password' ||
        'invalid-credential' ||
        'invalid-login-credentials',
  ) =>
    wrongPassword,
  FirebaseException(code: 'weak-password') =>
    'Kata sandi baru minimal 6 karakter.',
  FirebaseException(code: 'requires-recent-login') =>
    'Sesi sudah lama. Silakan masuk kembali lalu coba lagi.',
  FirebaseException(code: 'too-many-requests') =>
    'Terlalu banyak percobaan. Coba lagi nanti.',
  FirebaseException(code: 'network-request-failed' || 'unavailable') =>
    'Tidak terhubung. Pastikan emulator Firebase aktif.',
  _ => errorText(error),
};

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog(this.repo, this.email);

  final KosRepository repo;
  final String email;

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final form = GlobalKey<FormState>();
  final current = TextEditingController();
  final next = TextEditingController();
  final repeat = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    current.dispose();
    next.dispose();
    repeat.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !(form.currentState?.validate() ?? false)) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.repo.changePassword(current.text, next.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = passwordErrorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Ubah kata sandi'),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Masukkan kata sandi saat ini untuk ${widget.email}.',
              style: label,
            ),
            const SizedBox(height: 12),
            Field(
              'Kata sandi saat ini',
              current,
              hint: 'Kata sandi lama',
              icon: Icons.lock_outline,
              hide: true,
              autofill: 'currentPassword',
              validator: (value) => (value ?? '').isEmpty
                  ? 'Masukkan kata sandi saat ini.'
                  : null,
            ),
            const SizedBox(height: 10),
            Field(
              'Kata sandi baru',
              next,
              hint: 'Minimal 6 karakter',
              icon: Icons.lock_reset,
              hide: true,
              autofill: 'newPassword',
              validator: (value) {
                if ((value ?? '').length < 6) {
                  return 'Kata sandi baru minimal 6 karakter.';
                }
                if (value == current.text) {
                  return 'Kata sandi baru harus berbeda.';
                }
                return null;
              },
            ),
            const SizedBox(height: 10),
            Field(
              'Ulangi kata sandi baru',
              repeat,
              hint: 'Ketik ulang kata sandi baru',
              icon: Icons.lock_reset,
              hide: true,
              autofill: 'newPassword',
              onSubmit: submit,
              validator: (value) {
                if ((value ?? '').isEmpty) {
                  return 'Ulangi kata sandi baru.';
                }
                if (value != next.text) {
                  return 'Kata sandi baru tidak sama.';
                }
                return null;
              },
            ),
            if (error != null) ...[
              const SizedBox(height: 10),
              Text(error!, style: const TextStyle(color: danger, fontSize: 12)),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
        onPressed: busy ? null : submit,
        child: Text(busy ? 'Menyimpan…' : 'Simpan'),
      ),
    ],
  );
}
