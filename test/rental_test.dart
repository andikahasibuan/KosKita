import 'package:flutter_test/flutter_test.dart';
import 'package:koskita/data.dart';

void main() {
  final resident = Resident(
    id: 'a',
    name: 'Siti',
    email: 'siti@example.test',
    phone: '0812000000',
    room: 1,
    start: DateTime(2026, 1, 5),
  );
  test('Tanggal 31 kembali sesudah bulan pendek dan tahun kabisat', () {
    expect(dueOn(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
    expect(dueOn(DateTime(2026, 1, 31), 2), DateTime(2026, 3, 31));
    expect(dueOn(DateTime(2023, 12, 31), 2), DateTime(2024, 2, 29));
  });
  test('Nama pencatat dibaca dan data lama tanpa nama tetap terbuka', () {
    final ledger = Ledger(
      {
        'a_0': DateTime(2026, 1, 8),
        'a_1': DateTime(2026, 2, 8),
        'a_2': DateTime(2026, 3, 8),
      },
      {'a_0': 'Ibu Marlin', 'a_1': '  ', 'a_2': null},
    );
    expect(ledger.bill(resident, 0).ownerName, 'Ibu Marlin');
    expect(ledger.bill(resident, 1).ownerName, isNull);
    expect(ledger.bill(resident, 2).ownerName, isNull);
    expect(ledger.nameOf('a_1'), isNull);
  });
  test('Pembayaran pertama menentukan jadwal, pembayaran terlambat tidak menggesernya', () {
    final ledger = Ledger({
      'a_0': DateTime(2026, 1, 8),
      'a_1': DateTime(2026, 2, 12),
    });
    final march = ledger.month([resident], DateTime(2026, 3)).single;
    expect(march.due, DateTime(2026, 3, 8));
    expect(march.statusAt(DateTime(2026, 3, 8)), PaymentStatus.pending);
    expect(march.statusAt(DateTime(2026, 3, 9)), PaymentStatus.late);
  });
  test(
    'Tunggakan bulan terdahulu tetap terpisah saat periode berikutnya lunas',
    () {
      final ledger = Ledger({
        'a_0': DateTime(2026, 1, 8),
        'a_2': DateTime(2026, 3, 8),
      });
      expect(
        ledger.outstanding([resident], DateTime(2026, 3, 9)).single.id,
        'a_1',
      );
      expect(
        ledger.month([resident], DateTime(2026, 3)).single.paid,
        DateTime(2026, 3, 8),
      );
      expect(ledger.month([resident], DateTime(2025, 12)), isEmpty);
    },
  );
  test('Penanda akun penghuni ikut dipetakan', () {
    final linked = Resident(
      id: 'a',
      userId: 'uid-1',
      name: 'Siti',
      email: 'siti@example.test',
      phone: '0812000000',
      room: 1,
      start: DateTime(2026, 1, 5),
    );
    final map = linked.toMap();
    expect(map['userId'], 'uid-1');
    expect(Resident.fromMap('a', map).userId, 'uid-1');
    expect(resident.toMap().containsKey('userId'), isFalse);
  });
  test('Status aktif penghuni dibaca, ditulis, dan default aktif', () {
    expect(resident.active, isTrue);
    final archivedMap = {...resident.toMap(), 'active': false};
    final archived = Resident.fromMap('a', archivedMap);
    expect(archived.active, isFalse);
    expect(archived.toMap()['active'], isFalse);
    final legacyMap = {...resident.toMap()}..remove('active');
    expect(Resident.fromMap('a', legacyMap).active, isTrue);
  });
  test('Jadwal penghuni memuat periode berjalan dan pembayaran di muka', () {
    final ledger = Ledger(
      {'a_0': DateTime(2026, 1, 8), 'a_2': DateTime(2026, 3, 8)},
      {'a_0': 'Ibu Marlin'},
    );
    final bills = ledger.residentBills(resident, DateTime(2026, 2, 20));
    expect(bills.map((bill) => bill.index), [0, 1, 2]);
    expect(bills[1].paid, isNull);
    expect(bills[1].due, DateTime(2026, 2, 8));
    expect(bills[2].paid, DateTime(2026, 3, 8));
    expect(bills[2].due, DateTime(2026, 3, 8));
  });
  test('Sebelum pembayaran pertama hanya ada periode pembayaran pertama', () {
    final bills = const Ledger({}).residentBills(
      resident,
      DateTime(2026, 1, 20),
    );
    expect(bills.single.index, 0);
    expect(bills.single.first, isNull);
    expect(bills.single.paid, isNull);
    expect(bills.single.due, DateTime(2026, 1, 5));
  });
  test('Periode mendatang yang belum dibayar tidak masuk jadwal', () {
    final ledger = Ledger({'a_0': DateTime(2026, 1, 8)});
    expect(
      ledger.residentBills(resident, DateTime(2026, 1, 20))
          .map((bill) => bill.index),
      [0],
    );
    final bills = ledger.residentBills(resident, DateTime(2026, 3, 9));
    expect(bills.map((bill) => bill.index), [0, 1, 2]);
    expect(bills[1].statusAt(DateTime(2026, 3, 9)), PaymentStatus.late);
    expect(bills[2].statusAt(DateTime(2026, 3, 9)), PaymentStatus.late);
  });
}
