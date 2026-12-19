import 'package:flutter/material.dart';

import 'data.dart';
import 'resident_bills.dart';
import 'resident_history.dart';
import 'resident_home.dart';
import 'resident_messages.dart';
import 'resident_profile.dart';
import 'ui.dart';

class ResidentShell extends StatefulWidget {
  const ResidentShell(this.repository, this.account, {super.key});
  final KosRepository repository;
  final Account account;

  @override
  State<ResidentShell> createState() => _ResidentShellState();
}

class _ResidentShellState extends State<ResidentShell> {
  static const tabs = [
    ('Beranda', Icons.home_outlined),
    ('Jadwal', Icons.calendar_month_outlined),
    ('Riwayat', Icons.history),
    ('Pengumuman', Icons.campaign_outlined),
    ('Profil', Icons.person_outline),
  ];

  late final Stream<Resident?> person;
  int index = 0;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    final id = widget.account.residentId;
    person = id == null ? Stream.value(null) : widget.repository.resident(id);
  }

  Future<void> leave() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.repository.logout();
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = errorText(e);
        });
      }
    }
  }

  Widget leaveButton() => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(
      foregroundColor: danger,
      side: const BorderSide(color: danger),
    ),
    onPressed: busy ? null : leave,
    icon: const Icon(Icons.logout, size: 18),
    label: Text(busy ? 'Keluar…' : 'Keluar'),
  );

  Widget leaveAction() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: danger, fontSize: 13),
          ),
        ),
      leaveButton(),
    ],
  );

  Widget notice(IconData icon, String title, String message) => Scaffold(
    body: SafeArea(child: Notice(icon, title, message, action: leaveAction())),
  );

  Widget inactive(Resident resident) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircleAvatar(
                radius: 32,
                backgroundColor: pale,
                child: Icon(Icons.person_off_outlined, color: blue, size: 30),
              ),
              const SizedBox(height: 14),
              const Text(
                'Akun tidak aktif',
                textAlign: TextAlign.center,
                style: heading,
              ),
              const SizedBox(height: 8),
              const Text(
                'Data penghuni untuk akun ini sudah diarsipkan. Hubungi pemilik kos bila memerlukan bantuan.',
                textAlign: TextAlign.center,
                style: label,
              ),
              const SizedBox(height: 16),
              Panel(
                child: Row(
                  children: [
                    Initials(resident.name),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            resident.name,
                            style: bold.copyWith(fontSize: 16),
                          ),
                          const SizedBox(height: 2),
                          Text(resident.roomLabel, style: label),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(width: double.infinity, child: leaveButton()),
            ],
          ),
        ),
      ),
    ),
  );

  Widget tabContent(Resident resident) => switch (index) {
    0 => ResidentHome(
      widget.repository,
      resident,
      onOpenSchedule: () => setState(() => index = 1),
      onOpenHistory: () => setState(() => index = 2),
      onOpenAnnouncements: () => setState(() => index = 3),
    ),
    1 => ResidentSchedule(widget.repository, resident),
    2 => ResidentHistory(widget.repository, resident),
    3 => ResidentAnnouncements(
      widget.repository,
      resident.id!,
      key: ValueKey(resident.id),
    ),
    _ => ResidentProfile(widget.account, resident, widget.repository),
  };

  @override
  Widget build(BuildContext context) => StreamBuilder<Resident?>(
    stream: person,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return notice(
          Icons.cloud_off,
          'Data penghuni gagal dimuat',
          errorText(snapshot.error!),
        );
      }
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final resident = snapshot.data;
      if (resident == null) {
        return notice(
          Icons.meeting_room_outlined,
          'Data penghuni tidak ditemukan',
          'Akun ini belum terhubung ke data penghuni. Hubungi pemilik kos.',
        );
      }
      if (!resident.active) return inactive(resident);
      return Scaffold(
        body: SafeArea(child: tabContent(resident)),
        bottomNavigationBar: Material(
          color: Colors.white,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: line)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  for (final (i, tab) in tabs.indexed)
                    Expanded(
                      child: Semantics(
                        selected: index == i,
                        button: true,
                        child: InkWell(
                          onTap: () => setState(() => index = i),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 2,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  width: 46,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    color: index == i
                                        ? pale
                                        : Colors.transparent,
                                  ),
                                  child: Icon(
                                    tab.$2,
                                    size: 22,
                                    color: index == i ? blue : subtle,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    tab.$1,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: index == i
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: index == i ? blue : subtle,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
