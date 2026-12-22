import 'package:flutter/material.dart';

import 'data.dart';
import 'resident_ui.dart';
import 'ui.dart';

// "Jadwal" tab: the next payment, a reminder note, and paid history.
class ResidentSchedule extends StatefulWidget {
  const ResidentSchedule(this.repository, this.resident, {super.key});
  final KosRepository repository;
  final Resident resident;

  @override
  State<ResidentSchedule> createState() => _ResidentScheduleState();
}

class _ResidentScheduleState extends State<ResidentSchedule> {
  late final Stream<Ledger> payments;

  @override
  void initState() {
    super.initState();
    final id = widget.resident.id;
    payments = id == null
        ? Stream.value(const Ledger({}))
        : widget.repository.paymentsFor(id);
  }

  @override
  Widget build(BuildContext context) {
    final resident = widget.resident;
    return StreamBuilder<Ledger>(
      stream: payments,
      builder: (context, snapshot) {
        final List<Widget> body;
        if (snapshot.hasError) {
          body = [
            ResidentErrorPanel(snapshot.error!, title: 'Tagihan gagal dimuat'),
          ];
        } else if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          body = const [ResidentLoadingPanel('Memuat jadwal pembayaran…')];
        } else {
          final ledger = snapshot.data ?? const Ledger({});
          final now = today();
          final bills = ledger.residentBills(resident, now);
          final unpaid = bills.where((bill) => bill.paid == null).toList()
            ..sort((a, b) => a.index.compareTo(b.index));
          final paid = bills.where((bill) => bill.paid != null).toList()
            ..sort((a, b) => b.index.compareTo(a.index));
          final next = unpaid.isNotEmpty
              ? unpaid.first
              : ledger.bill(resident, bills.last.index + 1);
          body = [
            _NextPaymentCard(bill: next, now: now),
            if (unpaid.length > 1) ...[
              const SizedBox(height: 16),
              const Text('Belum dibayar', style: residentSection),
              const SizedBox(height: 8),
              for (final bill in unpaid.skip(1)) ResidentPaymentCard(bill),
            ],
            const SizedBox(height: 14),
            const _ReminderInfo(),
            const SizedBox(height: 18),
            const Text('Riwayat Pembayaran', style: residentSection),
            const SizedBox(height: 8),
            if (paid.isEmpty)
              const Panel(
                child: Text('Belum ada riwayat pembayaran.', style: label),
              )
            else
              for (final bill in paid) ResidentPaymentCard(bill),
          ];
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            const Text('Jadwal Pembayaran', style: residentTitle),
            const SizedBox(height: 2),
            Text(
              '${resident.roomLabel} · ${resident.name}',
              style: label.copyWith(fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            ...body,
          ],
        );
      },
    );
  }
}

class _NextPaymentCard extends StatelessWidget {
  const _NextPaymentCard({required this.bill, required this.now});
  final Bill bill;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final status = bill.statusAt(now);
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              const Text(
                'Pembayaran berikutnya',
                style: residentCardTitle,
              ),
              ResidentStatusBadge(status),
            ],
          ),
          const SizedBox(height: 14),
          _PaymentDetail(
            'Tanggal jatuh tempo',
            fullDate(bill.due),
            valueStyle: residentTitle,
          ),
          const SizedBox(height: 12),
          _PaymentDetail('Periode sewa', bill.range),
          const SizedBox(height: 10),
          _PaymentDetail(
            'Sisa waktu',
            remainingLabel(bill, now),
            valueStyle: residentCardTitle.copyWith(
              color: status == PaymentStatus.late ? danger : orange,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentDetail extends StatelessWidget {
  const _PaymentDetail(
    this.title,
    this.value, {
    this.valueStyle = residentCardTitle,
  });
  final String title;
  final String value;
  final TextStyle valueStyle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: label),
      const SizedBox(height: 2),
      Text(value, style: valueStyle),
    ],
  );
}

class _ReminderInfo extends StatelessWidget {
  const _ReminderInfo();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: pale,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(Icons.info_outline, color: blue, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Informasi pengingat',
                style: bold.copyWith(color: blue, fontSize: 14),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pemilik kos akan mengirim pengingat jika pembayaran belum diterima mendekati atau melewati jatuh tempo.',
                style: residentBody,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
