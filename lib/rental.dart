part of 'data.dart';

class DataConflict implements Exception {
  const DataConflict(this.message);
  final String message;
}

DateTime today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

String? dayKey(DateTime? date) => date?.toIso8601String().split('T').first;
String shortDate(DateTime date) => DateFormat('d MMM yyyy', 'id').format(date);
int monthDistance(DateTime start, DateTime end) =>
    (end.year - start.year) * 12 + end.month - start.month;

// Always offset from the first payment. Clipping to February must not
// permanently change the anchor day for March and subsequent months.
DateTime dueOn(DateTime first, int period) {
  final month = first.month + period;
  final last = DateTime(first.year, month + 1, 0).day;
  return DateTime(first.year, month, first.day.clamp(1, last));
}

// Used by both the preview and the stored message so they never differ.
String reminderBody(Bill bill) {
  final person = bill.resident;
  return bill.first == null
      ? 'Mohon lakukan pembayaran pertama untuk ${person.roomLabel}.'
      : 'Sewa ${person.roomLabel} untuk periode ${bill.range} jatuh tempo pada ${shortDate(bill.due)}. Mohon lakukan pembayaran.';
}

enum PaymentStatus {
  paid('Lunas'),
  pending('Belum Bayar'),
  late('Terlambat');

  const PaymentStatus(this.title);
  final String title;
}

class Ledger {
  const Ledger(this.dates, [this.names = const {}]);
  final Map<String, DateTime> dates;

  // Legacy rows may have no ownerName; those keys are simply absent here.
  final Map<String, String?> names;

  String? nameOf(String id) {
    final name = names[id]?.trim();
    return name == null || name.isEmpty ? null : name;
  }

  Bill bill(Resident resident, int index) {
    final id = '${resident.id}_$index';
    return Bill(
      resident,
      index,
      dates['${resident.id}_0'],
      dates[id],
      nameOf(id),
    );
  }

  List<Bill> history(Resident resident) {
    final prefix = '${resident.id}_';
    return [
      for (final id in dates.keys)
        if (id.startsWith(prefix))
          bill(resident, int.parse(id.substring(prefix.length))),
    ]..sort((a, b) => b.index.compareTo(a.index));
  }

  // The resident schedule follows the same first-payment anchor as the owner
  // ledger. It includes the current month and any period already paid beyond
  // it, so an advance payment stays visible. Before the first payment is
  // recorded there is only period 0: the first payment.
  List<Bill> residentBills(Resident resident, DateTime date) {
    final prefix = '${resident.id}_';
    final first = dates['${resident.id}_0'];
    final current = first == null ? 0 : monthDistance(first, date);
    final last = current < 0 ? 0 : current;
    final indexes = <int>{};
    for (int i = 0; i <= last; i++) {
      indexes.add(i);
    }
    for (final id in dates.keys) {
      if (!id.startsWith(prefix)) continue;
      final index = int.tryParse(id.substring(prefix.length));
      if (index != null) indexes.add(index);
    }
    return [for (final index in indexes) bill(resident, index)]
      ..sort((a, b) => a.index.compareTo(b.index));
  }

  List<Bill> month(List<Resident> residents, DateTime month) {
    final result = <Bill>[];
    for (final resident in residents) {
      final first = dates['${resident.id}_0'];
      final index = monthDistance(first ?? resident.start, month);
      if (index < 0) continue;
      // No monthly schedule exists until the first payment is recorded.
      result.add(bill(resident, first == null ? 0 : index));
    }
    return result..sort((a, b) {
      if ((a.paid == null) != (b.paid == null)) return a.paid == null ? -1 : 1;
      return a.due.compareTo(b.due);
    });
  }

  List<Bill> outstanding(List<Resident> residents, DateTime date) {
    final result = <Bill>[];
    for (final resident in residents) {
      final first = dates['${resident.id}_0'];
      if (first == null) {
        result.add(bill(resident, 0));
        continue;
      }
      for (int i = 1; i <= monthDistance(first, date); i++) {
        final item = bill(resident, i);
        if (item.paid == null) result.add(item);
      }
    }
    return result..sort((a, b) => a.due.compareTo(b.due));
  }
}

class Bill {
  const Bill(
    this.resident,
    this.index,
    this.first,
    this.paid, [
    this.ownerName,
  ]);
  final Resident resident;
  final int index;
  final DateTime? first;
  final DateTime? paid;
  final String? ownerName;
  String get id => '${resident.id}_$index';
  DateTime get due => dueOn(first ?? resident.start, index);
  DateTime get next => dueOn(first ?? resident.start, index + 1);
  String get range => first == null
      ? 'Pembayaran pertama'
      : '${shortDate(due)} – ${shortDate(DateTime(next.year, next.month, next.day - 1))}';
  PaymentStatus statusAt(DateTime date) => paid != null
      ? PaymentStatus.paid
      : first != null && due.isBefore(date)
      ? PaymentStatus.late
      : PaymentStatus.pending;
}

class Message {
  const Message(
    this.title,
    this.body,
    this.date,
    this.count,
    this.billId,
    this.recipient,
  );
  final String title;
  final String body;
  final DateTime date;
  final int count;
  final String? billId;
  final String? recipient;

  factory Message.fromMap(Map<String, dynamic> data) => Message(
    data['title'],
    data['body'],
    (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    (data['recipients'] as List).length,
    data['billId'],
    data['recipientName'],
  );
}
