import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'data.dart';
import 'password.dart';
import 'resident_ui.dart';
import 'ui.dart';

class ResidentProfile extends StatefulWidget {
  const ResidentProfile(this.account, this.resident, this.repo, {super.key});
  final Account account;
  final Resident resident;
  final KosRepository repo;

  @override
  State<ResidentProfile> createState() => _ResidentProfileState();
}

class _ResidentProfileState extends State<ResidentProfile> {
  late final Stream<Ledger> payments;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    final id = widget.resident.id;
    payments = id == null
        ? Stream.value(const Ledger({}))
        : widget.repo.paymentsFor(id);
  }

  Future<void> run(Future<void> Function() work, [String? message]) async {
    try {
      await work();
      if (mounted && message != null) feedbackBar(context, message);
    } catch (e) {
      if (mounted) feedbackBar(context, errorText(e), error: true);
    }
  }

  Future<void> leave() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.repo.logout();
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        feedbackBar(context, errorText(e), error: true);
      }
    }
  }

  void showNotifications() => showDialog<void>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text('Pengaturan Notifikasi'),
      children: [
        SwitchListTile(
          title: const Text('Izinkan notifikasi'),
          value: widget.account.notifications,
          onChanged: (value) {
            Navigator.pop(ctx);
            run(
              () => widget.repo.updateNotifications(value),
              'Preferensi disimpan.',
            );
          },
        ),
      ],
    ),
  );

  void showAbout() => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Tentang KostKita'),
      content: const Text(
        'KostKita membantu pemilik dan penghuni mengelola sewa kos: data penghuni, pembayaran, pengingat, dan pengumuman.\n\nKos Alin Biru\nBalai Gadang, Kec. Koto Tangah, Kota Padang, Sumatera Barat',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Tutup'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final resident = widget.resident;
    final startLabel = DateFormat('d MMMM yyyy', 'id').format(resident.start);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        const Text('Profil', style: residentTitle),
        const SizedBox(height: 12),
        Panel(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Initials(resident.name, owner: true),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(resident.name, style: bold.copyWith(fontSize: 17)),
                    const SizedBox(height: 2),
                    Text(
                      'Penghuni · ${resident.roomLabel}',
                      style: label.copyWith(fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Column(
            children: [
              _ProfileInfo(Icons.mail_outline, resident.email),
              const Divider(height: 1),
              _ProfileInfo(Icons.call_outlined, resident.phone),
              const Divider(height: 1),
              _ProfileInfo(
                Icons.meeting_room_outlined,
                '${resident.roomLabel} · Kos Alin Biru',
              ),
              const Divider(height: 1),
              StreamBuilder<Ledger>(
                stream: payments,
                builder: (context, snapshot) {
                  final anchor =
                      snapshot.data?.dates['${resident.id}_0'] ??
                      resident.start;
                  return _ProfileInfo(
                    Icons.calendar_today_outlined,
                    'Mulai sewa $startLabel · jatuh tempo tgl ${anchor.day}',
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Column(
            children: [
              _ProfileAction(
                Icons.lock_outline,
                'Ubah Kata Sandi',
                () => promptPasswordChange(
                  context,
                  widget.repo,
                  widget.account.email,
                ),
              ),
              const Divider(height: 1),
              _ProfileAction(
                Icons.notifications_none,
                'Pengaturan Notifikasi',
                showNotifications,
              ),
              const Divider(height: 1),
              _ProfileAction(Icons.info_outline, 'Tentang KostKita', showAbout),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 50,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: danger,
              backgroundColor: Colors.white,
              side: const BorderSide(color: danger, width: 1.3),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: busy ? null : leave,
            icon: const Icon(Icons.logout, size: 19),
            label: Text(
              busy ? 'Keluar…' : 'Keluar',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileInfo extends StatelessWidget {
  const _ProfileInfo(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Row(
      children: [
        Icon(icon, color: blue, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: ink,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ProfileAction extends StatelessWidget {
  const _ProfileAction(this.icon, this.text, this.onTap);
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          Icon(icon, color: slate, size: 21),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: ink,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const Icon(Icons.chevron_right, color: subtle, size: 20),
        ],
      ),
    ),
  );
}
