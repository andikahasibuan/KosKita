import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;

import 'data.dart';
import 'ui.dart';

class Login extends StatefulWidget {
  const Login(this.repository, {super.key});
  final KosRepository repository;

  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  bool hidden = true;
  bool busy = false;
  bool reset = false;
  String? error;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (reset) {
        await widget.repository.resetPassword(email.text.trim());
        if (!mounted) return;
        setState(() => reset = false);
        feedbackBar(
          context,
          'Jika terdaftar, tautan reset tersedia di terminal emulator.',
        );
      } else {
        await widget.repository.login(email.text.trim(), password.text);
      }
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        const Positioned(
          top: -86,
          right: -70,
          child: CircleAvatar(radius: 120, backgroundColor: pale),
        ),
        const Positioned(
          bottom: -14,
          left: -58,
          child: CircleAvatar(radius: 76, backgroundColor: pale),
        ),
        SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
            children: [
              Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: blue,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x202563EB),
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    CupertinoIcons.house,
                    size: 36,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'KostKita',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 28),
              ),
              const SizedBox(height: 26),
              if (reset) ...[
                const Text('Atur ulang kata sandi', style: bold),
                const SizedBox(height: 14),
              ],
              Form(
                key: form,
                child: AutofillGroup(
                  child: Column(
                    children: [
                      Field(
                        'Email',
                        email,
                        hint: 'masukkan email',
                        type: TextInputType.emailAddress,
                        icon: Icons.mail_outline,
                        autofill: AutofillHints.email,
                        validator: emailError,
                        onSubmit: reset ? submit : null,
                      ),
                      const SizedBox(height: 14),
                      if (!reset)
                        Field(
                          'Kata Sandi',
                          password,
                          hint: 'masukkan password',
                          icon: Icons.lock_outline,
                          hide: hidden,
                          autofill: AutofillHints.password,
                          onSubmit: reset ? null : submit,
                          suffix: IconButton(
                            tooltip: hidden
                                ? 'Tampilkan kata sandi'
                                : 'Sembunyikan kata sandi',
                            onPressed: () => setState(() => hidden = !hidden),
                            icon: Icon(
                              hidden
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 20,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          reset = !reset;
                          error = null;
                          password.clear();
                        }),
                  child: Text(
                    reset ? 'Kembali ke login' : 'Lupa kata sandi?',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(error!, style: const TextStyle(color: danger)),
                ),
              FilledButton(
                onPressed: busy ? null : submit,
                child: Text(
                  busy
                      ? 'Memproses…'
                      : reset
                      ? 'Kirim tautan reset'
                      : 'Masuk',
                ),
              ),
              const SizedBox(height: 34),
              const Text(
                'Kos Alin Biru · Balai Gadang, Kec. Koto Tangah,\nKota Padang, Sumatera Barat',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, fontSize: 11, height: 1.5),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
