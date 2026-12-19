import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'data.dart';
import 'payments.dart';
import 'ui.dart';

class BillCard extends StatefulWidget {
  const BillCard(
    this.bill,
    this.repo,
    this.messages, {
    super.key,
    this.onPay,
    this.onHistory,
  });
  final Bill bill;
  final KosRepository repo;
  final List<Message> messages;
  final VoidCallback? onPay;
  final VoidCallback? onHistory;
  @override
  State<BillCard> createState() => _BillCardState();
}

class _BillCardState extends State<BillCard> {
  bool busy = false;

  Future<void> send({bool resend = false}) async {
    final bill = widget.bill;
    final person = bill.resident;
    final previous = widget.messages
        .where(
          (m) => m.billId == bill.id && DateUtils.isSameDay(today(), m.date),
        )
        .firstOrNull;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        icon: Icon(
          resend ? Icons.refresh : Icons.notifications_none,
          color: blue,
          size: 34,
        ),
        title: Text(
          resend ? 'Kirim Ulang Pengingat?' : 'Kirim Pengingat?',
          style: heading,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${person.name} · ${person.roomLabel}', style: bold),
            const SizedBox(height: 8),
            Text('Periode: ${bill.range}', style: label),
            Text('Jatuh tempo: ${shortDate(bill.due)}', style: label),
            if (resend && previous != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Pengingat sebelumnya dikirim pukul ${DateFormat('HH:mm').format(previous.date)}.',
                  style: label,
                ),
              ),
            const Divider(height: 20),
            Text(reminderBody(bill)),
          ],
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(resend ? 'Kirim Ulang' : 'Kirim'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => busy = true);
    try {
      await widget.repo.remind(bill);
      if (!mounted) return;
      final visitHistory = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => _ReminderSent(bill, DateTime.now())),
      );
      if (visitHistory == true) widget.onHistory?.call();
    } catch (e) {
      if (mounted) feedbackBar(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bill = widget.bill;
    final person = bill.resident;
    final now = today();
    final status = bill.statusAt(now);
    final days = bill.due.difference(now).inDays;
    final sent = widget.messages
        .where((m) => m.billId == bill.id && DateUtils.isSameDay(now, m.date))
        .firstOrNull;
    final until = days == 0
        ? 'hari ini'
        : days < 0
        ? '${-days} hari terlambat'
        : '$days hari lagi';
    final style = FilledButton.styleFrom(
      minimumSize: const Size(0, 38),
      padding: const EdgeInsets.symmetric(horizontal: 4),
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Initials(person.name),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(person.name, style: bold),
                    Text(person.roomLabel, style: label),
                  ],
                ),
              ),
              status.badge,
            ],
          ),
          const SizedBox(height: 10),
          Text(
            bill.first == null
                ? 'Menunggu pembayaran pertama · Mulai ${shortDate(person.start)}'
                : bill.paid != null
                ? 'Dibayar ${shortDate(bill.paid!)} · Berikutnya ${shortDate(bill.next)}'
                : 'Jatuh tempo ${shortDate(bill.due)} · $until',
            style: label,
          ),
          const SizedBox(height: 10),
          Row(
            spacing: 8,
            children: [
              if (widget.onPay != null)
                Expanded(
                  child: FilledButton(
                    style: style,
                    onPressed: widget.onPay,
                    child: Text(
                      bill.paid == null
                          ? 'Catat Pembayaran'
                          : 'Detail Pembayaran',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              if (bill.paid == null)
                Expanded(
                  child: sent == null
                      ? OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            minimumSize: const Size(0, 38),
                          ),
                          onPressed: busy ? null : send,
                          child: const Text(
                            'Kirim Pengingat',
                            style: TextStyle(fontSize: 12),
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Sudah dikirim hari ini pukul ${DateFormat('HH:mm').format(sent.date)}',
                              textAlign: TextAlign.center,
                              style: label.copyWith(
                                color: PaymentStatus.paid.color,
                                fontSize: 11,
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 30),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                              ),
                              onPressed: busy ? null : () => send(resend: true),
                              child: const Text(
                                'Kirim ulang',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReminderSent extends StatelessWidget {
  const _ReminderSent(this.bill, this.savedAt);
  final Bill bill;
  final DateTime savedAt;

  Widget pair(String key, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(child: Text(key, style: label)),
        Expanded(
          flex: 2,
          child: Text(
            value,
            style: bold.copyWith(fontSize: 13),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final person = bill.resident;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: background,
        title: Text('Pengingat Terkirim', style: bold.copyWith(fontSize: 18)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Icon(Icons.check_circle, size: 70, color: PaymentStatus.paid.color),
          const SizedBox(height: 18),
          Panel(
            child: Column(
              children: [
                Row(
                  children: [
                    Initials(person.name),
                    const SizedBox(width: 10),
                    Expanded(child: Text(person.name, style: bold)),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(),
                pair('Kamar', person.roomLabel),
                pair('Periode sewa', bill.range),
                pair('Jatuh tempo', shortDate(bill.due)),
                pair(
                  'Waktu',
                  DateFormat('d MMM yyyy · HH:mm', 'id').format(savedAt),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            color: pale,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.notifications_none, size: 18, color: blue),
                    const SizedBox(width: 6),
                    Text(
                      'Isi Pengingat',
                      style: bold.copyWith(color: blue, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(reminderBody(bill), style: label.copyWith(color: blue)),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  'Lihat Riwayat',
                  style: TextStyle(fontSize: 13),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Kembali', style: TextStyle(fontSize: 13)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ReminderList extends StatelessWidget {
  const ReminderList(
    this.repo,
    this.unpaid,
    this.messages,
    this.back, {
    super.key,
  });
  final KosRepository repo;
  final List<Bill> unpaid;
  final List<Message> messages;
  final VoidCallback back;

  @override
  Widget build(BuildContext context) {
    final history = messages.where((m) => m.billId != null);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Kembali',
              onPressed: back,
              icon: const Icon(Icons.arrow_back),
            ),
            const Expanded(child: Text('Pengingat Pembayaran', style: heading)),
          ],
        ),
        Text('${unpaid.length} periode belum dibayar', style: label),
        for (final bill in unpaid)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: BillCard(bill, repo, messages, key: ValueKey(bill.id)),
          ),
        const SizedBox(height: 20),
        const Text('Riwayat Pengingat', style: bold),
        if (history.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text('Belum ada pengingat.', style: label),
          ),
        for (final message in history) _MessageCard(message),
      ],
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard(this.message);
  final Message message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: InkWell(
      onTap: () {
        final post = message.billId == null;
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            scrollable: true,
            title: Text(message.recipient ?? message.title, style: heading),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (post) ...[
                  Text(
                    'Diterbitkan ${DateFormat('d MMM yyyy · HH:mm', 'id').format(message.date)}',
                    style: label,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Ditujukan untuk ${message.count} penghuni',
                    style: label.copyWith(color: blue),
                  ),
                  const Divider(height: 20),
                ],
                Text(message.body),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Tutup'),
              ),
            ],
          ),
        );
      },
      child: Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(message.recipient ?? message.title, style: bold),
                ),
                Text(shortDate(message.date), style: label),
              ],
            ),
            const SizedBox(height: 8),
            Text(message.body, maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
            Text(
              message.billId == null
                  ? 'Untuk ${message.count} penghuni'
                  : 'Pengingat · ${DateFormat('HH:mm').format(message.date)}',
              style: label.copyWith(color: blue),
            ),
          ],
        ),
      ),
    ),
  );
}

class Announcements extends StatefulWidget {
  const Announcements(this.repo, this.people, this.messages, {super.key});
  final KosRepository repo;
  final List<Resident> people;
  final List<Message> messages;
  @override
  State<Announcements> createState() => _AnnouncementsState();
}

class _AnnouncementDraft {
  const _AnnouncementDraft(
    this.title,
    this.body,
    this.savedAt,
    this.recipients,
  );
  final String title;
  final String body;
  final DateTime savedAt;
  final int recipients;
}

class _AnnouncementsState extends State<Announcements> {
  // Keeps opening a fresh form while the owner chooses "Buat Pengumuman Lain".
  Future<void> compose() async {
    while (true) {
      if (!mounted) return;
      if (widget.people.isEmpty) {
        feedbackBar(
          context,
          'Tambahkan penghuni aktif untuk membuat pengumuman.',
          error: true,
        );
        return;
      }
      final draft = await Navigator.push<_AnnouncementDraft>(
        context,
        MaterialPageRoute(builder: (_) => _Compose(widget.repo, widget.people)),
      );
      if (draft == null || !mounted) return;
      final another = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => _AnnouncementSent(draft)),
      );
      if (another != true) return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final posts = widget.messages.where((m) => m.billId == null);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            const Expanded(child: Text('Pengumuman', style: heading)),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: widget.people.isEmpty ? null : compose,
              child: const Text(
                '+ Buat Pengumuman',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        if (widget.people.isEmpty)
          const Text(
            'Tambahkan penghuni aktif untuk membuat pengumuman.',
            style: label,
          ),
        if (posts.isEmpty)
          const Notice(
            Icons.campaign_outlined,
            'Belum ada pengumuman',
            'Pengumuman untuk seluruh penghuni akan muncul di sini.',
          ),
        for (final post in posts) _MessageCard(post),
      ],
    );
  }
}

class _AnnouncementSent extends StatelessWidget {
  const _AnnouncementSent(this.draft);
  final _AnnouncementDraft draft;

  Widget pair(String key, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(child: Text(key, style: label)),
        Expanded(
          flex: 2,
          child: Text(
            value,
            style: bold.copyWith(fontSize: 13),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: background,
      title: Text('Pengumuman Terkirim', style: bold.copyWith(fontSize: 18)),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Icon(Icons.check_circle, size: 70, color: PaymentStatus.paid.color),
        const SizedBox(height: 18),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.campaign_outlined, color: blue, size: 24),
                  const SizedBox(width: 10),
                  Expanded(child: Text(draft.title, style: bold)),
                ],
              ),
              const Divider(height: 24),
              Text(draft.body),
              const Divider(height: 24),
              pair(
                'Diterbitkan',
                DateFormat('d MMM yyyy · HH:mm', 'id').format(draft.savedAt),
              ),
              pair('Penerima', '${draft.recipients} penghuni aktif'),
            ],
          ),
        ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text(
                'Lihat Daftar Pengumuman',
                style: TextStyle(fontSize: 13),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text(
                'Buat Pengumuman Lain',
                style: TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Compose extends StatefulWidget {
  const _Compose(this.repo, this.people);
  final KosRepository repo;
  final List<Resident> people;
  @override
  State<_Compose> createState() => _ComposeState();
}

class _ComposeState extends State<_Compose> {
  final title = TextEditingController();
  final body = TextEditingController();
  final form = GlobalKey<FormState>();
  bool busy = false;
  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (busy || !form.currentState!.validate()) return;
    final titleText = title.text.trim();
    final bodyText = body.text.trim();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        icon: const Icon(Icons.campaign_outlined, color: blue, size: 34),
        title: const Text('Terbitkan Pengumuman?', style: heading),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titleText, style: bold),
            const SizedBox(height: 8),
            Text(bodyText),
            const Divider(height: 20),
            Text(
              'Ditujukan untuk seluruh ${widget.people.length} penghuni aktif.',
              style: label.copyWith(color: blue),
            ),
          ],
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Terbitkan'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => busy = true);
    try {
      await widget.repo.publish(titleText, bodyText, widget.people);
      if (!mounted) return;
      Navigator.pop(
        context,
        _AnnouncementDraft(
          titleText,
          bodyText,
          DateTime.now(),
          widget.people.length,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        feedbackBar(context, errorText(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Buat Pengumuman', style: bold),
      backgroundColor: background,
    ),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Field('Judul Pengumuman', title, limit: 100),
          const SizedBox(height: 14),
          const Text('Isi Pengumuman', style: label),
          const SizedBox(height: 6),
          TextFormField(
            controller: body,
            minLines: 5,
            maxLines: 12,
            maxLength: 3000,
            validator: (v) => (v?.trim().isEmpty ?? true)
                ? 'Isi pengumuman wajib diisi.'
                : null,
          ),
          const Text('Tanggal Publikasi', style: label),
          const SizedBox(height: 6),
          InputDecorator(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.calendar_today_outlined, size: 18),
            ),
            child: Text(DateFormat('d MMMM yyyy', 'id').format(today())),
          ),
          const SizedBox(height: 14),
          Panel(
            color: pale,
            child: Text(
              'Pengumuman ditujukan kepada seluruh ${widget.people.length} penghuni aktif.',
              style: label.copyWith(color: blue),
            ),
          ),
        ],
      ),
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            OutlinedButton(
              onPressed: busy ? null : () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: busy ? null : send,
                child: const Text(
                  'Kirim ke Seluruh Penghuni',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
