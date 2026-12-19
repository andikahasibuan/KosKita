import 'package:flutter/material.dart';

import 'data.dart';
import 'resident_ui.dart';
import 'ui.dart';

enum _HistoryFilter { all, paid, unpaid }

// "Riwayat" tab: monthly counts, a status filter, and every bill period.
class ResidentHistory extends StatefulWidget {
  const ResidentHistory(this.repository, this.resident, {super.key});
  final KosRepository repository;
  final Resident resident;

  @override
  State<ResidentHistory> createState() => _ResidentHistoryState();
}

class _ResidentHistoryState extends State<ResidentHistory> {
  late final Stream<Ledger> payments;
  _HistoryFilter filter = _HistoryFilter.all;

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
          body = const [ResidentLoadingPanel('Memuat riwayat pembayaran…')];
        } else {
          final ledger = snapshot.data ?? const Ledger({});
          final bills = ledger.residentBills(resident, today());
          final paid = bills.where((bill) => bill.paid != null).toList()
            ..sort((a, b) => b.index.compareTo(a.index));
          final unpaid = bills.where((bill) => bill.paid == null).toList()
            ..sort((a, b) => a.index.compareTo(b.index));
          final visible = switch (filter) {
            _HistoryFilter.all => [...unpaid, ...paid],
            _HistoryFilter.paid => paid,
            _HistoryFilter.unpaid => unpaid,
          };
          body = [
            Row(
              children: [
                Expanded(
                  child: _SummaryCard(
                    count: paid.length,
                    label: 'Periode lunas',
                    color: green,
                    background: paleGreen,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SummaryCard(
                    count: unpaid.length,
                    label: 'Belum dibayar',
                    color: orange,
                    background: paleOrange,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _FilterPill(
                  label: 'Semua',
                  selected: filter == _HistoryFilter.all,
                  onTap: () => setState(() => filter = _HistoryFilter.all),
                ),
                _FilterPill(
                  label: 'Lunas',
                  selected: filter == _HistoryFilter.paid,
                  onTap: () => setState(() => filter = _HistoryFilter.paid),
                ),
                _FilterPill(
                  label: 'Belum Bayar',
                  selected: filter == _HistoryFilter.unpaid,
                  onTap: () => setState(() => filter = _HistoryFilter.unpaid),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (visible.isEmpty)
              Panel(
                child: Text(
                  bills.isEmpty
                      ? 'Belum ada pembayaran tercatat.'
                      : 'Belum ada pembayaran untuk filter ini.',
                  style: label,
                ),
              )
            else
              for (final bill in visible)
                ResidentPaymentCard(bill, simpleCheck: true),
          ];
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            const Text('Riwayat Pembayaran', style: residentTitle),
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

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.count,
    required this.label,
    required this.color,
    required this.background,
  });
  final int count;
  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            style: const TextStyle(
              color: slate,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
        ),
      ],
    ),
  );
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? blue : Colors.white,
      shape: StadiumBorder(side: BorderSide(color: selected ? blue : line)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : slate,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    ),
  );
}
