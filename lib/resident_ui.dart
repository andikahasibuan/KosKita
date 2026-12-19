import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'data.dart';
import 'ui.dart';

// Palette and type scale for the resident screens, taken from the KostKita
// "Penghuni Kos" design.
const orange = Color(0xFFEA580C);
const paleOrange = Color(0xFFFFEDD5);
const green = Color(0xFF16A34A);
const paleGreen = Color(0xFFDCFCE7);
const paleDanger = Color(0xFFFEE2E2);
const slate = Color(0xFF475569);

const residentTitle = TextStyle(
  color: ink,
  fontSize: 22,
  fontWeight: FontWeight.w700,
  height: 1.2,
);
const residentSection = TextStyle(
  color: ink,
  fontSize: 16,
  fontWeight: FontWeight.w700,
);
const residentCardTitle = TextStyle(
  color: ink,
  fontSize: 14,
  fontWeight: FontWeight.w700,
);
const residentBody = TextStyle(color: slate, fontSize: 12.5, height: 1.45);
const residentSubtle = TextStyle(
  color: subtle,
  fontSize: 11.5,
  fontWeight: FontWeight.w500,
);

String fullDate(DateTime date) => DateFormat('d MMMM yyyy', 'id').format(date);

String periodMonth(Bill bill) => DateFormat('MMM yyyy', 'id').format(bill.due);

String periodLabel(Bill bill) =>
    bill.first == null ? 'Pembayaran pertama' : 'Periode ${periodMonth(bill)}';

String paymentSubtitle(Bill bill) => bill.paid != null
    ? 'Dibayar ${shortDate(bill.paid!)}'
    : 'Jatuh tempo ${shortDate(bill.due)}';

String greetingFor(DateTime now) {
  if (now.hour < 11) return 'Selamat pagi,';
  if (now.hour < 15) return 'Selamat siang,';
  if (now.hour < 18) return 'Selamat sore,';
  return 'Selamat malam,';
}

// Same wording as the reminder banner on the dashboard.
String reminderSummary(Bill bill, DateTime now) {
  const tail = 'Segera lakukan pembayaran.';
  if (bill.first == null) return 'Pembayaran pertama belum dicatat. $tail';
  final days = bill.due.difference(now).inDays;
  if (days > 0) return 'Sewa Anda jatuh tempo $days hari lagi. $tail';
  if (days == 0) return 'Sewa Anda jatuh tempo hari ini. $tail';
  return 'Sewa Anda terlambat ${-days} hari. $tail';
}

String remainingLabel(Bill bill, DateTime now) {
  final days = bill.due.difference(now).inDays;
  if (days > 0) return '$days hari lagi';
  if (days == 0) return 'Hari ini';
  return 'Terlambat ${-days} hari';
}

Color statusColor(PaymentStatus status) => switch (status) {
  PaymentStatus.paid => green,
  PaymentStatus.pending => orange,
  PaymentStatus.late => danger,
};

Color statusBackground(PaymentStatus status) => switch (status) {
  PaymentStatus.paid => paleGreen,
  PaymentStatus.pending => paleOrange,
  PaymentStatus.late => paleDanger,
};

IconData statusIcon(PaymentStatus status, {bool outlined = true}) =>
    switch (status) {
      PaymentStatus.paid => outlined ? Icons.check_circle_outline : Icons.check,
      PaymentStatus.pending => Icons.schedule,
      PaymentStatus.late => Icons.error_outline,
    };

class ResidentStatusBadge extends StatelessWidget {
  const ResidentStatusBadge(this.status, {super.key});
  final PaymentStatus status;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: statusBackground(status),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      '• ${status.title}',
      style: TextStyle(
        color: statusColor(status),
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class ResidentPaymentIcon extends StatelessWidget {
  const ResidentPaymentIcon(this.status, {super.key, this.outlined = true});
  final PaymentStatus status;
  final bool outlined;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: statusBackground(status),
      shape: BoxShape.circle,
    ),
    child: Icon(
      statusIcon(status, outlined: outlined),
      size: 20,
      color: statusColor(status),
    ),
  );
}

// Payment period card shared by Beranda, Jadwal, and Riwayat.
class ResidentPaymentCard extends StatelessWidget {
  const ResidentPaymentCard(this.bill, {super.key, this.simpleCheck = false});
  final Bill bill;

  // Riwayat uses a plain check mark while the other tabs use a circled one.
  final bool simpleCheck;

  @override
  Widget build(BuildContext context) {
    final status = bill.statusAt(today());
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            ResidentPaymentIcon(
              status,
              outlined: !(status == PaymentStatus.paid && simpleCheck),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(periodLabel(bill), style: residentCardTitle),
                  const SizedBox(height: 2),
                  Text(paymentSubtitle(bill), style: label),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ResidentStatusBadge(status),
          ],
        ),
      ),
    );
  }
}

class ResidentSectionHeader extends StatelessWidget {
  const ResidentSectionHeader(this.title, {super.key, this.action, this.onTap});
  final String title;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(title, style: residentSection)),
      if (action != null)
        TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            foregroundColor: blue,
          ),
          onPressed: onTap,
          child: Text(
            action!,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
        ),
    ],
  );
}

// A white rounded card that supports an ink ripple and an optional border.
class ResidentCard extends StatelessWidget {
  const ResidentCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    this.border,
  });
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: radius,
        border: border,
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F163878),
            blurRadius: 9,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

// Reminders are stored with a billId; anything else is an announcement.
String messageDisplayTitle(Message message) =>
    message.billId != null ? 'Pengingat Pembayaran' : message.title;

class ResidentLoadingPanel extends StatelessWidget {
  const ResidentLoadingPanel(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Panel(
    child: Row(
      children: [
        const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(message, style: label)),
      ],
    ),
  );
}

class ResidentErrorPanel extends StatelessWidget {
  const ResidentErrorPanel(this.error, {super.key, required this.title});
  final Object error;
  final String title;

  @override
  Widget build(BuildContext context) => Panel(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.cloud_off, color: danger, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: bold),
              const SizedBox(height: 4),
              Text(errorText(error), style: label),
              const SizedBox(height: 6),
              Text(
                'Buka kembali tab ini untuk mencoba lagi.',
                style: label.copyWith(fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class ResidentBackButton extends StatelessWidget {
  const ResidentBackButton({super.key});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Kembali',
    child: Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 1,
      shadowColor: const Color(0x33163878),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.of(context).maybePop(),
        child: const SizedBox(
          width: 42,
          height: 42,
          child: Icon(Icons.chevron_left, size: 26, color: ink),
        ),
      ),
    ),
  );
}
