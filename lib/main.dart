import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data.dart';
import 'login.dart';
import 'owner.dart';
import 'resident.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Inter',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  try {
    final repository = await EmulatorRepository.connect();
    runApp(KostKita(repository));
  } catch (error) {
    debugPrint('Firebase: $error');
    runApp(
      MaterialApp(
        theme: appTheme(),
        home: const Scaffold(
          body: Notice(
            Icons.cloud_off,
            'Firebase belum siap',
            'Periksa emulator dan buka kembali aplikasi.',
          ),
        ),
      ),
    );
  }
}

class KostKita extends StatelessWidget {
  const KostKita(this.repository, {super.key});
  final KosRepository repository;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'KostKita',
    theme: appTheme(),
    locale: const Locale('id'),
    supportedLocales: const [Locale('id')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (context, child) => ColoredBox(
      color: line,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          // Reserve space for the Firebase Auth emulator warning on web.
          child: Padding(
            padding: const EdgeInsets.only(bottom: kIsWeb ? 34 : 0),
            child: child,
          ),
        ),
      ),
    ),
    home: StreamBuilder<String?>(
      stream: repository.sessions,
      builder: (context, session) {
        if (session.hasError) {
          return Scaffold(
            body: Notice(
              Icons.cloud_off,
              'Sesi gagal dimuat',
              errorText(session.error!),
            ),
          );
        }
        if (session.connectionState == ConnectionState.waiting) {
          return const _Loading();
        }
        final uid = session.data;
        if (uid == null) return Login(repository);
        return StreamBuilder<Account?>(
          key: ValueKey(uid),
          stream: repository.account(uid),
          builder: (context, account) {
            if (account.connectionState == ConnectionState.waiting) {
              return const _Loading();
            }
            if (account.hasError) {
              return Scaffold(
                body: Notice(
                  Icons.cloud_off,
                  'Akun gagal dimuat',
                  errorText(account.error!),
                  action: OutlinedButton(
                    onPressed: repository.logout,
                    child: const Text('Keluar'),
                  ),
                ),
              );
            }
            final data = account.data;
            if (data == null) {
              return Scaffold(
                body: Notice(
                  Icons.person_off_outlined,
                  'Akun belum terhubung',
                  'Akun ini belum terhubung dengan data penghuni. Hubungi pemilik kos.',
                  action: OutlinedButton(
                    onPressed: repository.logout,
                    child: const Text('Keluar'),
                  ),
                ),
              );
            }
            if (data.isOwner) {
              return OwnerHome(
                repository,
                Owner(data.name, data.email, data.phone, data.notifications),
              );
            }
            if (data.isResident) return ResidentShell(repository, data);
            return Scaffold(
              body: Notice(
                Icons.lock_outline,
                'Akses tidak tersedia',
                'Akun ini tidak memiliki peran yang dikenali. Hubungi pemilik kos.',
                action: OutlinedButton(
                  onPressed: repository.logout,
                  child: const Text('Keluar'),
                ),
              ),
            );
          },
        );
      },
    ),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
