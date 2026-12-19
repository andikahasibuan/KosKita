import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'data.dart';
import 'ui.dart';

extension StatusStyle on PaymentStatus {
  Color get color => switch (this) {
    PaymentStatus.paid => const Color(0xFF079443),
    PaymentStatus.pending => const Color(0xFFD65B05),
    PaymentStatus.late => danger,
  };
  IconData get icon => switch (this) {
    PaymentStatus.paid => Icons.check_circle_outline,
    PaymentStatus.pending => Icons.schedule,
    PaymentStatus.late => Icons.error_outline,
  };
  Widget get badge => Container(
    decoration: BoxDecoration(
      color: color.withValues(alpha: .11),
      borderRadius: BorderRadius.circular(18),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    child: Text(
      '• $title',
      style: label.copyWith(
        color: color,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class Payments extends StatefulWidget {
  const Payments(
    this.bills,
    this.month,
    this.unpaid,
    this.open,
    this.reminders,
    this.select, {
    super.key,
  });
  final List<Bill> bills;
  final DateTime month;
  final List<Bill> unpaid;
  final void Function(Bill, {bool showForm}) open;
  final VoidCallback reminders;
  final ValueChanged<DateTime> select;

  @override
  State<Payments> createState() => _PaymentsState();
}

class _PaymentsState extends State<Payments> {
  PaymentStatus? filter;

  @override
  Widget build(BuildContext context) {
    final month = widget.month;
    final list = widget.bills.where(
      (b) => filter == null || filter == b.statusAt(today()),
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            const Expanded(child: Text('Pembayaran', style: heading)),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: widget.bills.isEmpty
                  ? null
                  : () => widget.open(widget.bills.first, showForm: true),
              child: const Text(
                '+ Catat Pembayaran',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                'Periode ${DateFormat('MMMM yyyy', 'id').format(month)}',
                style: label,
              ),
            ),
            IconButton(
              tooltip: 'Bulan sebelumnya',
              icon: const Icon(Icons.chevron_left),
              onPressed: () =>
                  widget.select(DateTime(month.year, month.month - 1)),
            ),
            IconButton(
              tooltip: 'Bulan berikutnya',
              icon: const Icon(Icons.chevron_right),
              onPressed: monthDistance(today(), month) >= 1
                  ? null
                  : () => widget.select(DateTime(month.year, month.month + 1)),
            ),
          ],
        ),
        InkWell(
          onTap: widget.reminders,
          child: Panel(
            color: const Color(0xFFFFEDD5),
            child: Row(
              children: [
                const Icon(Icons.notifications_none, color: Colors.deepOrange),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${widget.unpaid.map((b) => b.resident.id).toSet().length} penghuni belum membayar',
                        style: bold.copyWith(
                          color: PaymentStatus.pending.color,
                          fontSize: 13,
                        ),
                      ),
                      const Text(
                        'Pengingat pembayaran · semua periode',
                        style: label,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.deepOrange),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children: [
            for (final status in [null, ...PaymentStatus.values])
              ChoiceChip(
                label: Text(status?.title ?? 'Semua'),
                selected: filter == status,
                selectedColor: blue,
                backgroundColor: Colors.white,
                showCheckmark: false,
                labelStyle: label.copyWith(
                  color: filter == status ? Colors.white : muted,
                  fontSize: 11,
                ),
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.all(5),
                side: const BorderSide(color: line),
                shape: const StadiumBorder(),
                onSelected: (_) => setState(() => filter = status),
              ),
          ],
        ),
        if (list.isEmpty)
          const Notice(
            Icons.credit_card,
            'Tidak ada data',
            'Periksa periode dan filter pembayaran.',
          ),
        for (final bill in list)
          Padding(
            padding: const EdgeInsets.only(top: 9),
            child: InkWell(
              onTap: () => widget.open(bill),
              child: Panel(
                child: Row(
                  children: [
                    Initials(bill.resident.name),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(bill.resident.name, style: bold),
                          Text(
                            '${bill.resident.roomLabel} · ${bill.first == null
                                ? 'Bayar pertama'
                                : bill.paid == null
                                ? 'Tempo ${shortDate(bill.due)}'
                                : 'Dibayar ${shortDate(bill.paid!)}'}',
                            style: label,
                          ),
                        ],
                      ),
                    ),
                    bill.statusAt(today()).badge,
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

Future<DateTime?> openPayment(
  BuildContext context,
  KosRepository repo,
  Ledger ledger,
  List<Resident> people,
  Bill bill, {
  bool showForm = false,
}) => Navigator.push<DateTime>(
  context,
  MaterialPageRoute(
    builder: (_) => _RecordPayment(repo, ledger, people, bill, showForm),
  ),
);

class _RecordPayment extends StatefulWidget {
  const _RecordPayment(
    this.repo,
    this.ledger,
    this.people,
    this.initial,
    this.showForm,
  );
  final bool showForm;
  final KosRepository repo;
  final Ledger ledger;
  final List<Resident> people;
  final Bill initial;
  @override
  State<_RecordPayment> createState() => _RecordPaymentState();
}

class _RecordPaymentState extends State<_RecordPayment> {
  late Bill bill = widget.initial;
  late DateTime paid = bill.paid ?? today();
  late bool detail = !widget.showForm && bill.paid != null;
  bool markPaid = true;
  bool busy = false;
  bool saved = false;

  void choose(Bill next) => setState(() {
    bill = next;
    paid = next.paid ?? today();
    markPaid = true;
  });

  Future<void> submit() async {
    if (busy) return;
    setState(() => busy = true);
    final date = markPaid ? paid : null;
    if (bill.index == 0 &&
        bill.first != null &&
        date != bill.first &&
        widget.ledger.dates.keys.any(
          (key) => key.startsWith('${bill.resident.id}_') && key != bill.id,
        )) {
      setState(() => busy = false);
      feedbackBar(
        context,
        'Tanggal acuan terkunci karena periode lain sudah dibayar.',
        error: true,
      );
      return;
    }
    try {
      final ownerName = await widget.repo.record(bill, date);
      if (!mounted) return;
      setState(() {
        bill = Bill(
          bill.resident,
          bill.index,
          bill.index == 0 ? date : bill.first,
          date,
          ownerName,
        );
        detail = true;
        saved = true;
      });
    } catch (error) {
      if (mounted) feedbackBar(context, errorText(error), error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // Opens an empty form for the next unpaid period without writing anything.
  // The ledger snapshot can predate the payment just saved, so the anchor is
  // taken from the saved bill when that bill is the first payment.
  void recordAnother() {
    final person = bill.resident;
    final anchor = bill.index == 0 ? bill.paid : bill.first;
    final limit = anchor == null ? 0 : monthDistance(anchor, today()) + 1;
    int? next;
    for (int i = bill.index + 1; i <= limit && next == null; i++) {
      if (widget.ledger.bill(person, i).paid == null) next = i;
    }
    for (int i = 0; i <= limit && next == null; i++) {
      if (i != bill.index && widget.ledger.bill(person, i).paid == null) {
        next = i;
      }
    }
    if (next == null) {
      feedbackBar(context, 'Semua periode sudah lunas.');
      return;
    }
    setState(() {
      bill = Bill(person, next!, anchor, null);
      paid = today();
      markPaid = true;
      detail = false;
      saved = false;
    });
  }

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
    final preview = Bill(
      person,
      bill.index,
      bill.index == 0 ? paid : bill.first,
      markPaid ? paid : null,
    );
    final lastPeriod = bill.first == null
        ? 0
        : monthDistance(bill.first!, today()) + 1;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: background,
        title: Text(
          detail
              ? saved
                    ? 'Pembayaran Tersimpan'
                    : 'Detail Pembayaran'
              : 'Catat Pembayaran',
          style: bold.copyWith(fontSize: 18),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: detail
            ? [
                if (saved) ...[
                  Icon(
                    Icons.check_circle,
                    size: 70,
                    color: PaymentStatus.paid.color,
                  ),
                  const SizedBox(height: 18),
                ],
                Panel(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Initials(person.name),
                          const SizedBox(width: 10),
                          Expanded(child: Text(person.name, style: bold)),
                          bill.statusAt(today()).badge,
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Divider(),
                      pair('Kamar', person.roomLabel),
                      pair('Periode sewa', bill.range),
                      pair(
                        'Tanggal bayar',
                        bill.paid == null ? '—' : shortDate(bill.paid!),
                      ),
                      pair('Jatuh tempo berikutnya', shortDate(bill.next)),
                      pair(
                        'Dicatat oleh',
                        bill.ownerName == null
                            ? 'Nama pencatat tidak tersedia'
                            : '${bill.ownerName} (Pemilik)',
                      ),
                    ],
                  ),
                ),
              ]
            : [
                const Text('Penghuni', style: label),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: person.id,
                  isExpanded: true,
                  items: [
                    for (final p in widget.people)
                      DropdownMenuItem(
                        value: p.id,
                        child: Text(
                          '${p.name} · ${p.roomLabel}',
                          style: const TextStyle(fontSize: 14),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: busy
                      ? null
                      : (id) {
                          final p = widget.people.firstWhere((p) => p.id == id);
                          final first = widget.ledger.bill(p, 0).first;
                          choose(
                            widget.ledger.bill(
                              p,
                              first == null
                                  ? 0
                                  : monthDistance(first, bill.due).clamp(
                                      0,
                                      monthDistance(first, today()) + 1,
                                    ),
                            ),
                          );
                        },
                ),
                const SizedBox(height: 14),
                const Text('Nomor Kamar', style: label),
                const SizedBox(height: 6),
                InputDecorator(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.meeting_room_outlined),
                    fillColor: Color(0xFFEEF2F8),
                  ),
                  child: Text(person.roomLabel),
                ),
                const SizedBox(height: 14),
                const Text('Periode Sewa', style: label),
                const SizedBox(height: 6),
                DropdownButtonFormField<int>(
                  key: ValueKey(person.id),
                  initialValue: bill.index,
                  isExpanded: true,
                  items: [
                    for (int i = lastPeriod; i >= 0; i--)
                      DropdownMenuItem(
                        value: i,
                        child: Text(
                          widget.ledger.bill(person, i).range,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                  ],
                  onChanged: busy
                      ? null
                      : (i) => choose(widget.ledger.bill(person, i!)),
                ),
                const SizedBox(height: 14),
                const Text('Tanggal Pembayaran', style: label),
                const SizedBox(height: 6),
                InkWell(
                  onTap: !markPaid || busy
                      ? null
                      : () async {
                          final first = bill.index == 0
                              ? person.start
                              : bill.first!;
                          final date = await showDatePicker(
                            context: context,
                            initialDate: paid.isBefore(first) ? first : paid,
                            firstDate: first,
                            lastDate: today(),
                          );
                          if (date != null && mounted) {
                            setState(() => paid = date);
                          }
                        },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                    ),
                    child: Text(
                      markPaid
                          ? DateFormat('d MMMM yyyy', 'id').format(paid)
                          : '—',
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Status Pembayaran', style: label),
                const SizedBox(height: 6),
                SegmentedButton<bool>(
                  segments: [
                    const ButtonSegment(value: true, label: Text('Lunas')),
                    ButtonSegment(
                      value: false,
                      label: const Text('Belum Bayar'),
                      enabled: bill.index > 0,
                    ),
                  ],
                  selected: {markPaid},
                  onSelectionChanged: busy
                      ? null
                      : (s) => setState(() => markPaid = s.first),
                ),
                const SizedBox(height: 14),
                Panel(
                  color: pale,
                  child: Text(
                    bill.index == 0
                        ? 'Pembayaran pertama menentukan jadwal bulanan.\nJatuh tempo berikutnya: ${shortDate(preview.next)}'
                        : markPaid
                        ? 'Jatuh tempo berikutnya: ${shortDate(preview.next)}'
                        : 'Jatuh tempo: ${shortDate(bill.due)}',
                    style: label.copyWith(color: blue),
                  ),
                ),
                if (bill.paid != null)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text(
                      'Periode ini sudah lunas. Simpan hanya untuk mengoreksi pembayaran.',
                      style: label,
                    ),
                  ),
              ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: saved
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton(
                      onPressed: () => Navigator.pop(context, bill.due),
                      child: const Text(
                        'Lihat Daftar Pembayaran',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: busy ? null : recordAnother,
                      child: const Text(
                        'Catat Pembayaran Lain',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: busy ? null : () => Navigator.pop(context),
                        child: Text(detail ? 'Kembali' : 'Batal'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: busy
                            ? null
                            : detail
                            ? () => setState(() => detail = false)
                            : submit,
                        child: Text(
                          detail
                              ? 'Ubah Pembayaran'
                              : busy
                              ? 'Menyimpan…'
                              : 'Simpan Pembayaran',
                          style: const TextStyle(fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
