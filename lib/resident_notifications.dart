import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'data.dart';
import 'resident_messages.dart';
import 'resident_ui.dart';
import 'ui.dart';

class _NoticeEntry {
  _NoticeEntry({
    required this.icon,
    required this.color,
    required this.background,
    required this.title,
    required this.body,
    required this.date,
    required this.time,
    this.dot = false,
    this.message,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String title;
  final String body;
  final DateTime date;
  final String time;
  final bool dot;
  final Message? message;
}

class ResidentNotifications extends StatefulWidget {
  const ResidentNotifications(this.repository, this.resident, {super.key});
  final KosRepository repository;
  final Resident resident;

  @override
  State<ResidentNotifications> createState() => _ResidentNotificationsState();
}

class _ResidentNotificationsState extends State<ResidentNotifications> {
  StreamSubscription<List<Message>>? _messagesSub;
  StreamSubscription<Ledger>? _paymentsSub;
  List<Message>? _messages;
  Ledger? _ledger;
  Object? _error;

  @override
  void initState() {
    super.initState();
    final id = widget.resident.id;
    if (id == null) {
      _messages = const [];
      _ledger = const Ledger({});
      return;
    }
    _messagesSub = widget.repository
        .messagesFor(id)
        .listen(
          (value) {
            if (mounted) {
              setState(() {
                _messages = value;
                _error = null;
              });
            }
          },
          onError: (Object error) {
            if (mounted) setState(() => _error = error);
          },
        );
    _paymentsSub = widget.repository
        .paymentsFor(id)
        .listen(
          (value) {
            if (mounted) {
              setState(() {
                _ledger = value;
                _error = null;
              });
            }
          },
          onError: (Object error) {
            if (mounted) setState(() => _error = error);
          },
        );
  }

  @override
  void dispose() {
    _messagesSub?.cancel();
    _paymentsSub?.cancel();
    super.dispose();
  }

  String _clock(DateTime date) {
    final now = DateTime.now();
    final day = DateTime(date.year, date.month, date.day);
    final todayStart = DateTime(now.year, now.month, now.day);
    final clock = DateFormat('HH:mm', 'id').format(date);
    final diff = todayStart.difference(day).inDays;
    if (diff == 0) return 'Hari ini · $clock';
    if (diff == 1) return 'Kemarin · $clock';
    return '${DateFormat('d MMM yyyy', 'id').format(date)} · $clock';
  }

  List<_NoticeEntry> entries() {
    final result = <_NoticeEntry>[];
    for (final message in _messages ?? const <Message>[]) {
      final reminder = message.billId != null;
      final preview = message.body.replaceAll(RegExp(r'\s+'), ' ').trim();
      result.add(
        _NoticeEntry(
          icon: reminder ? Icons.notifications_none : Icons.campaign_outlined,
          color: reminder ? orange : blue,
          background: reminder ? paleOrange : pale,
          title: reminder ? 'Pengingat Pembayaran' : 'Pengumuman Baru',
          body: reminder ? message.body : '${message.title} — $preview',
          date: message.date,
          time: _clock(message.date),
          dot: true,
          message: message,
        ),
      );
    }
    final ledger = _ledger ?? const Ledger({});
    for (final bill in ledger.history(widget.resident)) {
      final paid = bill.paid;
      if (paid == null) continue;
      result.add(
        _NoticeEntry(
          icon: Icons.check,
          color: green,
          background: paleGreen,
          title: 'Pembayaran Tercatat',
          body:
              'Pembayaran sewa periode ${periodMonth(bill)} telah dicatat lunas oleh pemilik kos.',
          date: paid,
          time: DateFormat('d MMM yyyy', 'id').format(paid),
        ),
      );
    }
    return result..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> body;
    if (_error != null) {
      body = [ResidentErrorPanel(_error!, title: 'Notifikasi gagal dimuat')];
    } else if (_messages == null || _ledger == null) {
      body = const [
        Padding(
          padding: EdgeInsets.only(top: 40),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    } else {
      final all = entries();
      if (all.isEmpty) {
        body = const [
          Panel(child: Text('Belum ada notifikasi.', style: label)),
        ];
      } else {
        body = [
          const Text(
            'Terbaru',
            style: TextStyle(
              color: slate,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          for (final entry in all)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ResidentCard(
                onTap: entry.message == null
                    ? null
                    : () => openMessageDetail(context, entry.message!),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: entry.background,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(entry.icon, size: 20, color: entry.color),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  entry.title,
                                  style: bold.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (entry.dot)
                                Container(
                                  width: 7,
                                  height: 7,
                                  margin: const EdgeInsets.only(left: 6),
                                  decoration: const BoxDecoration(
                                    color: blue,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(entry.body, style: residentBody),
                          const SizedBox(height: 6),
                          Text(entry.time, style: residentSubtle),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ];
      }
    }
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Row(
              children: [
                const ResidentBackButton(),
                const SizedBox(width: 12),
                Expanded(child: Text('Notifikasi', style: residentTitle)),
              ],
            ),
            const SizedBox(height: 14),
            ...body,
          ],
        ),
      ),
    );
  }
}
