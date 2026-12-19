import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'data.dart';
import 'messages.dart';
import 'payments.dart';
import 'profile.dart';
import 'residents.dart';
import 'ui.dart';

class OwnerHome extends StatefulWidget {
  const OwnerHome(this.repository, this.owner, {super.key});
  final KosRepository repository;
  final Owner owner;

  @override
  State<OwnerHome> createState() => _OwnerHomeState();
}

class _OwnerHomeState extends State<OwnerHome> {
  static const tabs = [
    ('Dashboard', Icons.home_outlined),
    ('Data Penghuni', Icons.people_outline),
    ('Pembayaran', Icons.credit_card),
    ('Pengumuman', Icons.campaign_outlined),
    ('Profil', Icons.person_outline),
  ];
  int index = 0;
  late final residents = widget.repository.residents();
  late final payments = widget.repository.payments();
  late final messages = widget.repository.messages();
  DateTime month = today();
  bool reminders = false;

  void select(int value, {bool showReminders = false}) => setState(() {
    index = value;
    reminders = showReminders;
    if (value == 0) month = today();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: StreamBuilder<List<Resident>>(
        stream: residents,
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (snapshot.hasError) {
            return Notice(
              Icons.error_outline,
              'Data penghuni gagal dimuat',
              errorText(snapshot.error!),
            );
          }
          if (data == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return StreamBuilder<List<Message>>(
            stream: messages,
            builder: (context, inbox) {
              if (inbox.hasError) {
                return Notice(
                  Icons.cloud_off,
                  'Pesan gagal dimuat',
                  errorText(inbox.error!),
                );
              }
              final items = inbox.data;
              if (items == null) {
                return const Center(child: CircularProgressIndicator());
              }
              return StreamBuilder<Ledger>(
                stream: payments,
                builder: (context, snapshot) {
                  if (index == 4) {
                    return Profile(
                      widget.owner,
                      widget.repository,
                      data.length,
                    );
                  }
                  if (index == 3) {
                    return Announcements(widget.repository, data, items);
                  }
                  if (snapshot.hasError) {
                    return Notice(
                      Icons.cloud_off,
                      'Pembayaran gagal dimuat',
                      errorText(snapshot.error!),
                    );
                  }
                  final ledger = snapshot.data;
                  if (ledger == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (index == 1) {
                    return ResidentsPage(widget.repository, data, ledger);
                  }
                  final bills = ledger.month(data, month);
                  final unpaid = ledger.outstanding(data, today());
                  void showReminders() => select(2, showReminders: true);
                  void pay(Bill bill, {bool showForm = false}) async {
                    final result = await openPayment(
                      context,
                      widget.repository,
                      ledger,
                      data,
                      bill,
                      showForm: showForm,
                    );
                    if (mounted && result != null) {
                      month = result;
                      select(2);
                    }
                  }

                  if (reminders) {
                    return ReminderList(
                      widget.repository,
                      unpaid,
                      items,
                      () => select(2),
                    );
                  }
                  if (index == 2) {
                    return Payments(
                      bills,
                      month,
                      unpaid,
                      pay,
                      showReminders,
                      (date) => setState(() => month = date),
                    );
                  }
                  return _Dashboard(
                    widget.owner,
                    bills,
                    () => select(1),
                    pay,
                    showReminders,
                    widget.repository,
                    items,
                  );
                },
              );
            },
          );
        },
      ),
    ),
    bottomNavigationBar: Material(
      color: Colors.white,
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
                    onTap: () => select(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 9,
                        horizontal: 2,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 48,
                            height: 28,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              color: index == i ? pale : null,
                            ),
                            child: Icon(
                              tab.$2,
                              size: 21,
                              color: index == i ? blue : subtle,
                            ),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              tab.$1,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: index == i
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: index == i ? blue : muted,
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
  );
}

class _Dashboard extends StatelessWidget {
  const _Dashboard(
    this.owner,
    this.data,
    this.showList,
    this.pay,
    this.showReminders,
    this.repo,
    this.messages,
  );
  final Owner owner;
  final List<Bill> data;
  final VoidCallback showList;
  final void Function(Bill) pay;
  final VoidCallback showReminders;
  final KosRepository repo;
  final List<Message> messages;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final paid = data.where((bill) => bill.paid != null).length;
    final greeting = switch (now.hour) {
      >= 4 && < 11 => 'pagi',
      >= 11 && < 15 => 'siang',
      >= 15 && < 18 => 'sore',
      _ => 'malam',
    };
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Selamat $greeting,', style: label),
                  Text(owner.name, style: heading),
                ],
              ),
            ),
            IconButton.filledTonal(
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: muted,
                side: const BorderSide(color: line),
              ),
              tooltip: 'Pengingat pembayaran',
              icon: const Icon(Icons.notifications_none),
              onPressed: showReminders,
            ),
          ],
        ),
        const SizedBox(height: 14),
        Panel(
          color: blue,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total Penghuni Aktif · ${DateFormat('MMM yyyy', 'id').format(now)}',
                style: const TextStyle(fontSize: 12, color: Colors.white),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: const TextStyle(color: Colors.white),
                        children: [
                          TextSpan(
                            text: '${data.length}',
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const TextSpan(text: '  penghuni'),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$paid dari ${data.length} sudah lunas',
                          style: label.copyWith(color: Colors.white),
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: data.isEmpty ? 0 : paid / data.length,
                          color: Colors.white,
                          backgroundColor: const Color(0xFF1845B5),
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          spacing: 8,
          children: [
            for (final status in PaymentStatus.values)
              Expanded(
                child: Panel(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${data.where((b) => b.statusAt(today()) == status).length}',
                              style: heading.copyWith(color: status.color),
                            ),
                          ),
                          Icon(status.icon, color: status.color, size: 18),
                        ],
                      ),
                      Text(status.title, style: label.copyWith(fontSize: 11)),
                    ],
                  ),
                ),
              ),
          ],
        ),
        Row(
          children: [
            const Expanded(child: Text('Daftar Penghuni', style: bold)),
            TextButton(onPressed: showList, child: const Text('Lihat semua')),
          ],
        ),
        if (data.isEmpty)
          Panel(
            child: Notice(
              Icons.people_outline,
              'Belum ada penghuni',
              'Tambahkan penghuni pertama Kos Alin Biru.',
              action: FilledButton(
                onPressed: showList,
                child: const Text('Data Penghuni'),
              ),
            ),
          ),
        for (final bill in data)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: BillCard(
              bill,
              repo,
              messages,
              onPay: () => pay(bill),
              onHistory: showReminders,
            ),
          ),
      ],
    );
  }
}
