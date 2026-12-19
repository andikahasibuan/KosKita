import 'package:flutter/material.dart';

import 'data.dart';
import 'resident_messages.dart';
import 'resident_notifications.dart';
import 'resident_ui.dart';
import 'ui.dart';

class ResidentHome extends StatefulWidget {
  const ResidentHome(
    this.repository,
    this.resident, {
    super.key,
    required this.onOpenSchedule,
    required this.onOpenHistory,
    required this.onOpenAnnouncements,
  });

  final KosRepository repository;
  final Resident resident;
  final VoidCallback onOpenSchedule;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenAnnouncements;

  @override
  State<ResidentHome> createState() => _ResidentHomeState();
}

class _ResidentHomeState extends State<ResidentHome> {
  late final Stream<Ledger> payments;
  late final Stream<List<Message>> messages;

  @override
  void initState() {
    super.initState();
    final id = widget.resident.id;
    payments = id == null
        ? Stream.value(const Ledger({}))
        : widget.repository.paymentsFor(id);
    messages = id == null
        ? Stream.value(const <Message>[])
        : widget.repository.messagesFor(id);
  }

  void openNotifications() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ResidentNotifications(widget.repository, widget.resident),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final resident = widget.resident;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    greetingFor(DateTime.now()),
                    style: label.copyWith(fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Text(resident.name, style: residentTitle),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.meeting_room_outlined,
                        size: 14,
                        color: blue,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '${resident.roomLabel} · Kos Alin Biru',
                          style: const TextStyle(
                            color: blue,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _NotificationBell(onTap: openNotifications),
          ],
        ),
        const SizedBox(height: 14),
        StreamBuilder<Ledger>(
          stream: payments,
          builder: (context, snapshot) => _paymentSections(context, snapshot),
        ),
        const SizedBox(height: 16),
        StreamBuilder<List<Message>>(
          stream: messages,
          builder: (context, snapshot) => _messageSection(context, snapshot),
        ),
      ],
    );
  }

  Widget _paymentSections(
    BuildContext context,
    AsyncSnapshot<Ledger> snapshot,
  ) {
    if (snapshot.hasError) {
      return ResidentErrorPanel(snapshot.error!, title: 'Tagihan gagal dimuat');
    }
    if (snapshot.connectionState == ConnectionState.waiting &&
        !snapshot.hasData) {
      return const ResidentLoadingPanel('Memuat data pembayaran…');
    }
    final resident = widget.resident;
    final now = today();
    final ledger = snapshot.data ?? const Ledger({});
    final bills = ledger.residentBills(resident, now);
    final unpaid = bills.where((bill) => bill.paid == null).toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    final paid = bills.where((bill) => bill.paid != null).toList()
      ..sort((a, b) => b.index.compareTo(a.index));
    final next = unpaid.isNotEmpty
        ? unpaid.first
        : ledger.bill(resident, bills.last.index + 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (unpaid.isNotEmpty) ...[
          _ReminderBanner(bill: unpaid.first, now: now),
          const SizedBox(height: 12),
        ],
        _NextDueCard(bill: next, onTap: widget.onOpenSchedule),
        const SizedBox(height: 16),
        ResidentSectionHeader(
          'Riwayat Pembayaran',
          action: 'Lihat semua',
          onTap: widget.onOpenHistory,
        ),
        const SizedBox(height: 8),
        if (paid.isEmpty)
          const _EmptyNote('Belum ada pembayaran tercatat.')
        else
          for (final bill in paid.take(2)) ResidentPaymentCard(bill),
      ],
    );
  }

  Widget _messageSection(
    BuildContext context,
    AsyncSnapshot<List<Message>> snapshot,
  ) {
    final Widget body;
    if (snapshot.hasError) {
      body = ResidentErrorPanel(
        snapshot.error!,
        title: 'Pengumuman gagal dimuat',
      );
    } else if (snapshot.connectionState == ConnectionState.waiting &&
        !snapshot.hasData) {
      body = const ResidentLoadingPanel('Memuat pengumuman…');
    } else {
      final posts = snapshot.data ?? const <Message>[];
      body = posts.isEmpty
          ? const _EmptyNote('Belum ada pengumuman dari pemilik kos.')
          : Column(
              children: [
                for (final message in posts.take(2))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _HomeAnnouncementCard(message),
                  ),
              ],
            );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ResidentSectionHeader(
          'Pengumuman Terbaru',
          action: 'Lihat semua',
          onTap: widget.onOpenAnnouncements,
        ),
        const SizedBox(height: 8),
        body,
      ],
    );
  }
}

class _NotificationBell extends StatelessWidget {
  const _NotificationBell({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Notifikasi',
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: Colors.white,
          shape: const CircleBorder(side: BorderSide(color: line)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: const SizedBox(
              width: 42,
              height: 42,
              child: Icon(Icons.notifications_none, size: 22, color: ink),
            ),
          ),
        ),
        Positioned(
          top: 4,
          right: 5,
          child: Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.5),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ReminderBanner extends StatelessWidget {
  const _ReminderBanner({required this.bill, required this.now});
  final Bill bill;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: paleOrange,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(Icons.notifications_none, color: orange, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pengingat pembayaran',
                style: bold.copyWith(color: orange, fontSize: 14),
              ),
              const SizedBox(height: 3),
              Text(reminderSummary(bill, now), style: residentBody),
            ],
          ),
        ),
      ],
    ),
  );
}

class _NextDueCard extends StatelessWidget {
  const _NextDueCard({required this.bill, required this.onTap});
  final Bill bill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = bill.statusAt(today());
    final period = bill.first == null
        ? 'Pembayaran pertama'
        : 'Periode sewa ${bill.range}';
    return Material(
      color: blue,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Jatuh tempo berikutnya',
                      style: TextStyle(
                        color: Color(0xE6FFFFFF),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  ResidentStatusBadge(status),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                fullDate(bill.due),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: Color(0xE6FFFFFF),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      period,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xE6FFFFFF),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeAnnouncementCard extends StatelessWidget {
  const _HomeAnnouncementCard(this.message);
  final Message message;

  @override
  Widget build(BuildContext context) => ResidentCard(
    onTap: () => openMessageDetail(context, message),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(messageDisplayTitle(message), style: residentCardTitle),
        const SizedBox(height: 4),
        Text('${shortDate(message.date)} · Pemilik Kos', style: label),
      ],
    ),
  );
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    child: Text(text, style: label),
  );
}
