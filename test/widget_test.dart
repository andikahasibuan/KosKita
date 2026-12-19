import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:koskita/data.dart';
import 'package:koskita/main.dart';
import 'package:koskita/resident_ui.dart';

class TestRepository implements KosRepository {
  final session = StreamController<String?>();
  final people = StreamController<List<Resident>>();
  final book = StreamController<Ledger>.broadcast();
  Ledger ledgerValue = const Ledger({});
  final inbox = StreamController<List<Message>>();
  final residentInbox = StreamController<List<Message>>.broadcast();
  List<Message> residentInboxValue = const [];
  String? messagesForId;
  final accountUpdates = StreamController<Account?>.broadcast();
  final residentUpdates = StreamController<Resident?>.broadcast();
  final dates = <String, DateTime>{};
  final names = <String, String?>{};
  final posts = <Message>[];
  Account? accountValue = const Account(
    role: 'pemilik',
    name: 'Ibu Marlin',
    email: 'pemilik@example.test',
    phone: '08123456789',
    notifications: true,
  );
  Resident? residentValue;
  Object? residentError;
  String? addedPassword;
  Object? addError;
  int paymentsForCalls = 0;
  int messagesForCalls = 0;
  int updateProfileCalls = 0;
  String? paymentsForId;
  Object? paymentsForError;
  int recordCalls = 0;
  int remindCalls = 0;
  final notificationCalls = <bool>[];
  String? resetEmail;
  final passwordChanges = <List<String>>[];
  Object? changePasswordError;
  final emailChanges = <List<String>>[];
  final residentEmailChanges = <List<String>>[];
  Object? changeEmailError;
  Resident? saved;
  bool archived = false;
  @override
  Stream<String?> get sessions => session.stream;
  @override
  Stream<Account?> account(String uid) async* {
    yield accountValue;
    yield* accountUpdates.stream;
  }

  @override
  Stream<Resident?> resident(String id) async* {
    if (residentError != null) throw residentError!;
    yield residentValue;
    yield* residentUpdates.stream;
  }

  void publishLedger(Ledger ledger) {
    ledgerValue = ledger;
    book.add(ledger);
  }

  Stream<Ledger> _ledgerStream() async* {
    yield ledgerValue;
    yield* book.stream;
  }

  @override
  Stream<Ledger> paymentsFor(String residentId) {
    paymentsForCalls++;
    paymentsForId = residentId;
    if (paymentsForError != null) return Stream.error(paymentsForError!);
    return _ledgerStream();
  }

  @override
  Stream<List<Message>> messagesFor(String residentId) async* {
    messagesForCalls++;
    messagesForId = residentId;
    yield residentInboxValue;
    yield* residentInbox.stream;
  }

  void publishInbox(List<Message> messages) {
    residentInboxValue = messages;
    residentInbox.add(messages);
  }

  @override
  Future<void> login(String email, String password) async {
    if (password != 'valid') {
      throw FirebaseException(
        plugin: 'firebase_auth',
        code: 'invalid-credential',
      );
    }
    session.add('uid');
  }

  @override
  Future<void> logout() async => session.add(null);
  @override
  Stream<List<Resident>> residents({bool active = true}) => active
      ? people.stream
      : Stream.value([Resident.fromMap('one', saved!.toMap())]);
  @override
  Stream<Ledger> payments() => _ledgerStream();
  @override
  Stream<List<Message>> messages() => inbox.stream;
  @override
  Future<String?> record(Bill bill, DateTime? paid) async {
    recordCalls++;
    if (paid != null) {
      dates[bill.id] = paid;
      names.putIfAbsent(bill.id, () => 'Ibu Marlin');
    } else if (bill.index > 0) {
      dates.remove(bill.id);
      names.remove(bill.id);
    }
    publishLedger(Ledger(Map.of(dates), Map.of(names)));
    return paid == null ? null : names[bill.id];
  }

  @override
  Future<void> publish(
    String title,
    String body,
    List<Resident> recipients,
  ) async {
    posts.add(Message(title, body, today(), recipients.length, null, null));
    inbox.add(List.of(posts));
  }

  @override
  Future<void> remind(Bill bill) async {
    remindCalls++;
    posts.add(
      Message('Pengingat', 'Pesan', today(), 1, bill.id, bill.resident.name),
    );
    inbox.add(List.of(posts));
  }

  @override
  Future<void> save(Resident resident) async {
    saved = resident;
    people.add([Resident.fromMap('one', resident.toMap())]);
  }

  @override
  Future<void> changeResidentEmail(Resident resident, String password) async {
    residentEmailChanges.add([resident.email, password]);
    if (changeEmailError != null) throw changeEmailError!;
    await save(resident);
  }

  @override
  Future<void> addResident(Resident resident, String initialPassword) async {
    if (addError != null) throw addError!;
    addedPassword = initialPassword;
    final id = resident.id ?? 'one';
    saved = Resident(
      id: id,
      userId: 'uid-new',
      name: resident.name,
      email: resident.email,
      phone: resident.phone,
      room: resident.room,
      start: resident.start,
      active: resident.active,
    );
    people.add([Resident.fromMap(id, saved!.toMap())]);
  }

  @override
  Future<void> archive(Resident resident) async {
    archived = true;
    people.add([]);
  }

  @override
  Future<void> resetPassword(String email) async {
    resetEmail = email;
  }

  @override
  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    passwordChanges.add([currentPassword, newPassword]);
    if (changePasswordError != null) throw changePasswordError!;
  }

  @override
  Future<void> updateProfile(
    String name,
    String phone,
    bool notifications,
  ) async {
    updateProfileCalls++;
  }

  @override
  Future<void> changeEmail(String newEmail, String currentPassword) async {
    emailChanges.add([newEmail, currentPassword]);
    if (changeEmailError != null) throw changeEmailError!;
    final current = accountValue!;
    accountValue = Account(
      role: current.role,
      name: current.name,
      email: newEmail,
      phone: current.phone,
      notifications: current.notifications,
    );
    accountUpdates.add(accountValue);
  }

  @override
  Future<void> updateNotifications(bool enabled) async {
    notificationCalls.add(enabled);
    final current = accountValue;
    if (current != null) {
      accountValue = Account(
        role: current.role,
        name: current.name,
        email: current.email,
        phone: current.phone,
        notifications: enabled,
        residentId: current.residentId,
      );
      accountUpdates.add(accountValue);
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await font.load();
  });
  late TestRepository repo;
  setUp(() => repo = TestRepository());
  tearDown(() {
    repo.session.close();
    repo.people.close();
    repo.book.close();
    repo.inbox.close();
    repo.residentInbox.close();
    repo.accountUpdates.close();
    repo.residentUpdates.close();
  });

  Future<void> open(WidgetTester t, {bool authenticated = false}) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    repo.session.add(authenticated ? 'uid' : null);
    repo.people.add([]);
    repo.publishLedger(const Ledger({}));
    repo.inbox.add([]);
    await t.pumpWidget(KostKita(repo));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder finder) async {
    await t.ensureVisible(finder);
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  Resident siti({String? userId, bool active = true, DateTime? start}) =>
      Resident(
        id: 'one',
        userId: userId,
        name: 'Siti',
        email: 'siti@example.test',
        phone: '08123456789',
        room: 1,
        start: start ?? today(),
        active: active,
      );

  Account residentAccount({bool notifications = true}) => Account(
    role: 'penghuni',
    name: 'Siti',
    email: 'login.siti@example.test',
    phone: '08123456789',
    notifications: notifications,
    residentId: 'one',
  );

  testWidgets('Login gagal, login berhasil, profil dan keluar', (t) async {
    await open(t);
    await tap(t, find.text('Masuk'));
    expect(find.text('Masukkan email yang valid.'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).first, 'pemilik@example.test');
    await t.enterText(find.byType(TextFormField).last, 'salah');
    await tap(t, find.text('Masuk'));
    expect(find.text('Email atau kata sandi salah.'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).last, 'valid');
    await tap(t, find.text('Masuk'));
    expect(find.text('Ibu Marlin'), findsOneWidget);
    await tap(t, find.text('Profil'));
    expect(find.text('pemilik@example.test'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Keluar'), 150);
    await tap(t, find.text('Keluar'));
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets('Pengingat, pembayaran pertama, detail dan pengumuman', (
    t,
  ) async {
    await open(t, authenticated: true);
    await repo.save(
      Resident(
        name: 'Siti',
        email: 'siti@example.test',
        phone: '08123456789',
        room: 1,
        start: today(),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Kirim Pengingat'));
    await tap(t, find.text('Kirim'));
    expect(repo.posts.single.billId, 'one_0');
    expect(find.text('Pengingat Terkirim'), findsOneWidget);
    expect(find.textContaining('Tersimpan di aplikasi'), findsNothing);
    await tap(t, find.text('Kembali'));
    await tap(t, find.text('Catat Pembayaran'));
    await tap(t, find.text('Simpan Pembayaran'));
    expect(repo.dates['one_0'], today());
    await tap(t, find.text('Lihat Daftar Pembayaran'));
    expect(find.text('• Lunas'), findsOneWidget);
    await tap(t, find.text('Siti'));
    expect(find.text('Detail Pembayaran'), findsOneWidget);
    expect(find.text('Dicatat oleh'), findsOneWidget);
    expect(find.text('Ibu Marlin (Pemilik)'), findsOneWidget);
    await tap(t, find.text('Kembali'));
    await tap(t, find.text('Pengumuman').last);
    await tap(t, find.text('+ Buat Pengumuman'));
    await t.enterText(find.byType(TextFormField).first, 'Pemadaman air');
    await t.enterText(find.byType(TextFormField).last, 'Besok pukul 10.00');
    await tap(t, find.text('Kirim ke Seluruh Penghuni'));
    expect(find.text('Terbitkan Pengumuman?'), findsOneWidget);
    expect(repo.posts.length, 1);
    await tap(t, find.text('Terbitkan'));
    await t.pumpAndSettle();
    expect(find.text('Pengumuman Terkirim'), findsOneWidget);
    expect(find.textContaining('Tersimpan di aplikasi'), findsNothing);
    expect(find.text('1 penghuni aktif'), findsOneWidget);
    expect(repo.posts.length, 2);
    await tap(t, find.text('Lihat Daftar Pengumuman'));
    expect(find.text('Pemadaman air'), findsOneWidget);
    expect(repo.posts.last.billId, isNull);
    await tap(t, find.text('Dashboard'));
    expect(find.text('1 dari 1 sudah lunas'), findsOneWidget);
  });

  testWidgets(
    'Catat Pembayaran Lain tanpa menggandakan dan koreksi tetap pencatat awal',
    (t) async {
      await open(t, authenticated: true);
      await repo.save(
        Resident(
          name: 'Siti',
          email: 'siti@example.test',
          phone: '08123456789',
          room: 1,
          start: today(),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, find.text('Catat Pembayaran'));
      await tap(t, find.text('Simpan Pembayaran'));
      expect(repo.dates.keys, ['one_0']);
      await tap(t, find.text('Catat Pembayaran Lain'));
      expect(find.text('Catat Pembayaran'), findsOneWidget);
      expect(find.text('Simpan Pembayaran'), findsOneWidget);
      expect(repo.dates.length, 1);
      // Batal must not write the second period.
      await tap(t, find.text('Batal'));
      expect(repo.dates.keys, ['one_0']);
      // Open the saved detail again, then record the next period.
      await tap(t, find.text('Detail Pembayaran'));
      expect(find.text('Ibu Marlin (Pemilik)'), findsOneWidget);
      await tap(t, find.text('Ubah Pembayaran'));
      await tap(t, find.text('Simpan Pembayaran'));
      expect(repo.dates.keys, ['one_0']);
      await tap(t, find.text('Catat Pembayaran Lain'));
      await tap(t, find.text('Simpan Pembayaran'));
      expect(repo.dates.keys.toSet(), {'one_0', 'one_1'});
      // Both records keep the first recorder's name.
      expect(repo.names['one_0'], 'Ibu Marlin');
      expect(repo.names['one_1'], 'Ibu Marlin');
      expect(find.text('Pembayaran Tersimpan'), findsOneWidget);
      await tap(t, find.text('Lihat Daftar Pembayaran'));
      expect(find.text('Siti'), findsOneWidget);
      await tap(t, find.text('Siti'));
      expect(find.text('Ibu Marlin (Pemilik)'), findsOneWidget);
    },
  );

  testWidgets(
    'Pengingat ganda diblokir, bisa dikirim ulang dan riwayat dibuka',
    (t) async {
      await open(t, authenticated: true);
      await repo.save(
        Resident(
          name: 'Siti',
          email: 'siti@example.test',
          phone: '08123456789',
          room: 1,
          start: today(),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, find.text('Kirim Pengingat'));
      expect(find.text('Kirim Pengingat?'), findsOneWidget);
      expect(
        find.textContaining('Mohon lakukan pembayaran pertama'),
        findsOneWidget,
      );
      await tap(t, find.text('Kirim'));
      await tap(t, find.text('Kembali'));
      expect(
        find.textContaining('Sudah dikirim hari ini pukul'),
        findsOneWidget,
      );
      expect(find.text('Kirim Pengingat'), findsNothing);
      await tap(t, find.text('Kirim ulang'));
      expect(find.text('Kirim Ulang Pengingat?'), findsOneWidget);
      await tap(t, find.text('Batal'));
      expect(repo.posts.length, 1);
      await tap(t, find.text('Kirim ulang'));
      await tap(t, find.text('Kirim Ulang'));
      expect(repo.posts.length, 2);
      await tap(t, find.text('Lihat Riwayat'));
      expect(find.text('Pengingat Pembayaran'), findsOneWidget);
      expect(find.text('Riwayat Pengingat'), findsOneWidget);
      expect(find.text('Siti'), findsWidgets);
    },
  );

  testWidgets('Pengumuman: validasi, batal konfirmasi, buat lagi, dan detail', (
    t,
  ) async {
    await open(t, authenticated: true);
    await repo.save(
      Resident(
        name: 'Siti',
        email: 'siti@example.test',
        phone: '08123456789',
        room: 1,
        start: today(),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Pengumuman').last);
    await tap(t, find.text('+ Buat Pengumuman'));
    await tap(t, find.text('Kirim ke Seluruh Penghuni'));
    expect(find.text('Judul Pengumuman wajib diisi.'), findsOneWidget);
    expect(repo.posts, isEmpty);
    await t.enterText(find.byType(TextFormField).first, 'Air mati');
    await t.enterText(find.byType(TextFormField).last, 'Pukul 10 pagi');
    await tap(t, find.text('Kirim ke Seluruh Penghuni'));
    expect(find.text('Terbitkan Pengumuman?'), findsOneWidget);
    expect(
      find.text('Ditujukan untuk seluruh 1 penghuni aktif.'),
      findsOneWidget,
    );
    await tap(t, find.text('Batal').last);
    expect(repo.posts, isEmpty);
    expect(find.text('Terbitkan Pengumuman?'), findsNothing);
    await tap(t, find.text('Kirim ke Seluruh Penghuni'));
    await tap(t, find.text('Terbitkan'));
    await t.pumpAndSettle();
    expect(repo.posts.length, 1);
    expect(repo.posts.single.title, 'Air mati');
    expect(repo.posts.single.count, 1);
    expect(find.text('Pengumuman Terkirim'), findsOneWidget);
    await tap(t, find.text('Buat Pengumuman Lain'));
    expect(find.text('Buat Pengumuman'), findsOneWidget);
    expect(
      t
          .widget<TextFormField>(find.byType(TextFormField).first)
          .controller
          ?.text,
      isEmpty,
    );
    await tap(t, find.text('Batal'));
    expect(repo.posts.length, 1);
    expect(find.text('Air mati'), findsOneWidget);
    await tap(t, find.text('Air mati'));
    expect(find.text('Ditujukan untuk 1 penghuni'), findsOneWidget);
    expect(find.textContaining('Diterbitkan '), findsOneWidget);
    expect(find.text('Pukul 10 pagi'), findsWidgets);
    await tap(t, find.text('Tutup'));
  });

  testWidgets('Akun dengan peran tidak dikenal ditolak sebelum membaca data', (
    t,
  ) async {
    repo.accountValue = const Account(
      role: 'tamu',
      name: 'Tamu',
      email: 'tamu@example.test',
      phone: '08123456789',
      notifications: false,
    );
    await open(t, authenticated: true);
    expect(find.text('Akses tidak tersedia'), findsOneWidget);
    expect(repo.people.hasListener, isFalse);
  });

  testWidgets('Login tidak menampilkan aktivasi dan tetap bisa minta reset', (
    t,
  ) async {
    await open(t);
    expect(find.text('Aktifkan akun penghuni'), findsNothing);
    expect(find.text('Aktivasi Akun Penghuni'), findsNothing);
    await t.enterText(find.byType(TextFormField).first, 'siti@example.test');
    await tap(t, find.text('Lupa kata sandi?'));
    expect(find.text('Atur ulang kata sandi'), findsOneWidget);
    expect(find.text('Kirim tautan reset'), findsOneWidget);
    await tap(t, find.text('Kirim tautan reset'));
    expect(repo.resetEmail, 'siti@example.test');
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Atur ulang kata sandi'), findsNothing);
  });

  testWidgets('Akun tanpa dokumen pengguna tidak bisa mengaktifkan diri', (
    t,
  ) async {
    repo.accountValue = null;
    await open(t, authenticated: true);
    expect(find.text('Akun belum terhubung'), findsOneWidget);
    expect(
      find.text(
        'Akun ini belum terhubung dengan data penghuni. Hubungi pemilik kos.',
      ),
      findsOneWidget,
    );
    expect(find.text('Aktifkan Akun'), findsNothing);
    expect(repo.people.hasListener, isFalse);
    expect(repo.paymentsForCalls, 0);
    await tap(t, find.text('Keluar'));
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets('Tambah penghuni memvalidasi sandi awal dan error email', (
    t,
  ) async {
    await open(t, authenticated: true);
    t.view.physicalSize = const Size(360, 1000);
    await t.pumpAndSettle();
    await tap(t, find.text('Lihat semua'));
    await tap(t, find.text('+ Tambah Penghuni'));
    expect(find.text('Akun Login Penghuni'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).at(0), 'Rizky Pratama');
    await t.enterText(find.byType(TextFormField).at(1), 'Rizky@Example.test');
    await t.enterText(find.byType(TextFormField).at(2), '081234567890');
    await tap(t, find.byType(DropdownButtonFormField<int>));
    await tap(t, find.text('Kamar 01').last);
    await tap(t, find.text('Pilih tanggal'));
    await tap(t, find.text('OKE'));
    await tap(t, find.text('Simpan'));
    expect(find.text('Kata sandi awal wajib diisi.'), findsOneWidget);
    expect(repo.saved, isNull);
    await t.enterText(find.byType(TextFormField).at(3), '12345');
    await t.enterText(find.byType(TextFormField).at(4), '12345');
    await tap(t, find.text('Simpan'));
    expect(find.text('Kata sandi minimal 6 karakter.'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).at(3), 'rahasia1');
    await t.enterText(find.byType(TextFormField).at(4), 'berbeda');
    await tap(t, find.text('Simpan'));
    expect(find.text('Konfirmasi kata sandi tidak sama.'), findsOneWidget);
    repo.addError = FirebaseException(
      plugin: 'firebase_auth',
      code: 'email-already-in-use',
    );
    await t.enterText(find.byType(TextFormField).at(4), 'rahasia1');
    await tap(t, find.text('Simpan'));
    expect(
      find.text('Email sudah digunakan akun lain. Gunakan email berbeda.'),
      findsOneWidget,
    );
    expect(repo.saved, isNull);
    expect(repo.addedPassword, isNull);
    expect(find.text('Akun Login Penghuni'), findsOneWidget);
  });

  testWidgets('Login penghuni aktif langsung ke beranda penghuni', (t) async {
    repo.accountValue = const Account(
      role: 'penghuni',
      name: 'Siti',
      email: 'siti@example.test',
      phone: '08123456789',
      notifications: true,
      residentId: 'one',
    );
    repo.residentValue = siti(userId: 'uid');
    await open(t);
    await t.enterText(find.byType(TextFormField).first, 'siti@example.test');
    await t.enterText(find.byType(TextFormField).last, 'valid');
    await tap(t, find.text('Masuk'));
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Jadwal'), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget);
    expect(find.text('Pengumuman'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
    expect(find.textContaining('Selamat '), findsOneWidget);
    expect(find.text('Siti'), findsOneWidget);
    expect(find.text('Kamar 01 · Kos Alin Biru'), findsOneWidget);
    expect(find.text('Jatuh tempo berikutnya'), findsOneWidget);
    expect(find.text('Tagihan'), findsNothing);
    expect(find.text('Pesan'), findsNothing);
    expect(find.text('Data Penghuni'), findsNothing);
    expect(repo.people.hasListener, isFalse);
    expect(repo.paymentsForId, 'one');
    expect(repo.messagesForId, 'one');
  });

  testWidgets('Penghuni aktif melihat shell lima menu dan data beranda', (
    t,
  ) async {
    repo.accountValue = residentAccount();
    repo.residentValue = siti(userId: 'uid', start: DateTime(2026, 1, 5));
    await open(t, authenticated: true);
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Jadwal'), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget);
    expect(find.text('Pengumuman'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
    expect(find.text('Tagihan'), findsNothing);
    expect(find.text('Pesan'), findsNothing);
    expect(find.textContaining('Selamat '), findsOneWidget);
    expect(find.text('Siti'), findsOneWidget);
    expect(find.text('Kamar 01 · Kos Alin Biru'), findsOneWidget);
    expect(find.text('Pengingat pembayaran'), findsOneWidget);
    expect(
      find.text('Pembayaran pertama belum dicatat. Segera lakukan pembayaran.'),
      findsOneWidget,
    );
    expect(find.text('Jatuh tempo berikutnya'), findsOneWidget);
    expect(find.text('5 Januari 2026'), findsOneWidget);
    expect(find.text('Pembayaran pertama'), findsOneWidget);
    expect(find.text('• Belum Bayar'), findsOneWidget);
    expect(find.text('Riwayat Pembayaran'), findsOneWidget);
    expect(find.text('Lihat semua'), findsNWidgets(2));
    expect(find.text('Belum ada pembayaran tercatat.'), findsOneWidget);
    expect(find.text('Pengumuman Terbaru'), findsOneWidget);
    expect(find.text('Belum ada pengumuman dari pemilik kos.'), findsOneWidget);
    expect(find.text('Data Sewa'), findsNothing);
    expect(find.text('Data Penghuni'), findsNothing);
    expect(repo.people.hasListener, isFalse);
    expect(repo.paymentsForCalls, 1);
    expect(repo.messagesForCalls, 1);
  });

  testWidgets(
    'Beranda membaca data sendiri dan setiap tab memuat ulang saat dibuka',
    (t) async {
      repo.accountValue = residentAccount();
      repo.residentValue = siti(userId: 'uid');
      await open(t, authenticated: true);
      expect(repo.paymentsForCalls, 1);
      expect(repo.messagesForCalls, 1);
      expect(repo.paymentsForId, 'one');
      expect(repo.messagesForId, 'one');
      await tap(t, find.text('Jadwal'));
      expect(repo.paymentsForCalls, 2);
      expect(find.text('Jadwal Pembayaran'), findsOneWidget);
      expect(find.text('Kamar 01 · Siti'), findsOneWidget);
      expect(find.text('Pembayaran berikutnya'), findsOneWidget);
      expect(find.text('• Belum Bayar'), findsOneWidget);
      expect(find.text('Tanggal jatuh tempo'), findsOneWidget);
      expect(find.text('Periode sewa'), findsOneWidget);
      expect(find.text('Sisa waktu'), findsOneWidget);
      expect(find.text('Hari ini'), findsOneWidget);
      expect(find.text('Informasi pengingat'), findsOneWidget);
      expect(
        find.text(
          'Pemilik kos akan mengirim pengingat jika pembayaran belum diterima mendekati atau melewati jatuh tempo.',
        ),
        findsOneWidget,
      );
      expect(find.text('Riwayat Pembayaran'), findsOneWidget);
      expect(find.text('Belum ada riwayat pembayaran.'), findsOneWidget);
      await tap(t, find.text('Riwayat'));
      expect(repo.paymentsForCalls, 3);
      expect(find.text('Riwayat Pembayaran'), findsOneWidget);
      expect(find.text('Kamar 01 · Siti'), findsOneWidget);
      expect(find.text('Periode lunas'), findsOneWidget);
      expect(find.text('Belum dibayar'), findsOneWidget);
      expect(find.text('Semua'), findsOneWidget);
      expect(find.text('Lunas'), findsOneWidget);
      expect(find.text('Belum Bayar'), findsOneWidget);
      expect(find.text('Pembayaran pertama'), findsOneWidget);
      expect(find.text('• Belum Bayar'), findsOneWidget);
      await tap(t, find.text('Lunas'));
      expect(
        find.text('Belum ada pembayaran untuk filter ini.'),
        findsOneWidget,
      );
      await tap(t, find.text('Semua'));
      expect(find.text('Pembayaran pertama'), findsOneWidget);
      await tap(t, find.text('Beranda'));
      expect(repo.paymentsForCalls, 4);
      expect(repo.messagesForCalls, 2);
      expect(find.text('Jatuh tempo berikutnya'), findsOneWidget);
      await tap(t, find.text('Pengumuman'));
      expect(repo.messagesForCalls, 3);
      expect(find.text('Pengumuman'), findsNWidgets(2));
      expect(find.text('Informasi dari pemilik kos'), findsOneWidget);
      await tap(t, find.text('Profil'));
      expect(repo.paymentsForCalls, 5);
      expect(find.text('Profil'), findsNWidgets(2));
    },
  );

  testWidgets(
    'Pengumuman memuat kotak masuk sendiri, detail, dan melepas langganan',
    (t) async {
      repo.accountValue = residentAccount(notifications: false);
      repo.residentValue = siti(userId: 'uid');
      await open(t, authenticated: true);
      expect(repo.messagesForCalls, 1);
      await tap(t, find.text('Pengumuman'));
      expect(repo.messagesForCalls, 2);
      expect(repo.messagesForId, 'one');
      expect(repo.residentInbox.hasListener, isTrue);
      expect(find.text('Pengumuman'), findsNWidgets(2));
      expect(find.text('Informasi dari pemilik kos'), findsOneWidget);
      expect(find.text('Belum ada pengumuman'), findsOneWidget);
      expect(
        find.text('Pengingat dan pengumuman dari pemilik akan muncul di sini.'),
        findsOneWidget,
      );
      repo.publishInbox([
        Message(
          'Air mati',
          'Perbaikan sampai pukul 10.\nMohon maklum.',
          today(),
          2,
          null,
          null,
        ),
        Message(
          'Jatuh tempo',
          'Mohon lakukan pembayaran.',
          today().subtract(const Duration(days: 1)),
          1,
          'one_0',
          'Siti',
        ),
      ]);
      await t.pumpAndSettle();
      expect(find.text('Air mati'), findsOneWidget);
      expect(find.text('Baru'), findsOneWidget);
      expect(find.text('Pengingat Pembayaran'), findsOneWidget);
      expect(
        find.text('Perbaikan sampai pukul 10. Mohon maklum.'),
        findsOneWidget,
      );
      expect(find.text(shortDate(today())), findsOneWidget);
      expect(
        find.text(shortDate(today().subtract(const Duration(days: 1)))),
        findsOneWidget,
      );
      expect(
        t.getTopLeft(find.text('Air mati')).dy,
        lessThan(t.getTopLeft(find.text('Pengingat Pembayaran')).dy),
      );
      await tap(t, find.text('Air mati'));
      expect(find.text('Detail Pengumuman'), findsOneWidget);
      expect(find.text('Pemilik Kos'), findsOneWidget);
      expect(find.text('Pemilik Kos Alin Biru'), findsOneWidget);
      expect(find.text('Air mati'), findsOneWidget);
      expect(find.textContaining('Dipublikasikan '), findsOneWidget);
      expect(
        find.text('Perbaikan sampai pukul 10.\nMohon maklum.'),
        findsOneWidget,
      );
      expect(find.text('Beranda'), findsNothing);
      await tap(t, find.byTooltip('Kembali'));
      expect(find.text('Informasi dari pemilik kos'), findsOneWidget);
      await tap(t, find.text('Pengingat Pembayaran'));
      expect(find.text('Detail Pengingat'), findsOneWidget);
      expect(find.text('Mohon lakukan pembayaran.'), findsOneWidget);
      await tap(t, find.byTooltip('Kembali'));
      expect(find.text('Air mati'), findsOneWidget);
      await tap(t, find.text('Jadwal'));
      expect(repo.residentInbox.hasListener, isFalse);
      await tap(t, find.text('Pengumuman'));
      expect(repo.messagesForCalls, 3);
      repo.residentInbox.addError(const DataConflict('Data pengumuman rusak'));
      await t.pumpAndSettle();
      expect(find.text('Pengumuman gagal dimuat'), findsOneWidget);
      expect(find.text('Data pengumuman rusak'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);
      repo.residentUpdates.add(siti(userId: 'uid', active: false));
      await t.pumpAndSettle();
      expect(find.text('Akun tidak aktif'), findsOneWidget);
      expect(find.text('Pengumuman'), findsNothing);
      expect(repo.residentInbox.hasListener, isFalse);
    },
  );

  testWidgets(
    'Jadwal menampilkan pembayaran berikutnya dan riwayat real-time',
    (t) async {
      repo.accountValue = residentAccount();
      final now = today();
      final anchor = DateTime(now.year, now.month - 2, 5);
      final current = DateTime(now.year, now.month, 5);
      final resident = siti(
        userId: 'uid',
        start: DateTime(anchor.year, anchor.month, 1),
      );
      repo.residentValue = resident;
      await open(t, authenticated: true);
      await tap(t, find.text('Jadwal'));
      expect(repo.paymentsForCalls, 2);
      expect(find.text('Pembayaran pertama'), findsOneWidget);
      expect(find.text('• Belum Bayar'), findsOneWidget);
      final ledger = Ledger(
        {'one_0': anchor, 'one_2': current},
        {'one_0': 'Ibu Marlin', 'one_2': 'Ibu Marlin'},
      );
      repo.publishLedger(ledger);
      await t.pumpAndSettle();
      final first = ledger.bill(resident, 0);
      final overdue = ledger.bill(resident, 1);
      final latest = ledger.bill(resident, 2);
      final lateDays = today().difference(overdue.due).inDays;
      expect(find.text('Pembayaran berikutnya'), findsOneWidget);
      expect(find.text('• Terlambat'), findsOneWidget);
      expect(find.text('• Belum Bayar'), findsNothing);
      expect(find.text('• Lunas'), findsNWidgets(2));
      expect(
        find.text(DateFormat('d MMMM yyyy', 'id').format(overdue.due)),
        findsOneWidget,
      );
      expect(find.text(overdue.range), findsOneWidget);
      expect(find.text('Terlambat $lateDays hari'), findsOneWidget);
      expect(find.text('Periode sewa'), findsOneWidget);
      expect(find.text('Informasi pengingat'), findsOneWidget);
      expect(
        find.text('Periode ${DateFormat('MMM yyyy', 'id').format(latest.due)}'),
        findsOneWidget,
      );
      expect(find.text('Dibayar ${shortDate(latest.paid!)}'), findsOneWidget);
      expect(
        find.text('Periode ${DateFormat('MMM yyyy', 'id').format(first.due)}'),
        findsOneWidget,
      );
      expect(find.text('Dibayar ${shortDate(first.paid!)}'), findsOneWidget);
      expect(find.text('Dicatat oleh Ibu Marlin'), findsNothing);
      expect(find.text('Catat Pembayaran'), findsNothing);
      expect(find.text('Kirim Pengingat'), findsNothing);
      expect(repo.recordCalls, 0);
      expect(repo.remindCalls, 0);
      expect(repo.messagesForCalls, 1);
    },
  );

  testWidgets('Riwayat menghitung periode dan menyaring status pembayaran', (
    t,
  ) async {
    repo.accountValue = residentAccount();
    final now = today();
    final anchor = DateTime(now.year, now.month - 2, 5);
    final current = DateTime(now.year, now.month, 5);
    final resident = siti(
      userId: 'uid',
      start: DateTime(anchor.year, anchor.month, 1),
    );
    repo.residentValue = resident;
    await open(t, authenticated: true);
    await tap(t, find.text('Riwayat'));
    expect(repo.paymentsForCalls, 2);
    expect(find.text('Periode lunas'), findsOneWidget);
    expect(find.text('Belum dibayar'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    final ledger = Ledger(
      {'one_0': anchor, 'one_2': current},
      {'one_0': 'Ibu Marlin', 'one_2': 'Ibu Marlin'},
    );
    repo.publishLedger(ledger);
    await t.pumpAndSettle();
    final first = ledger.bill(resident, 0);
    final overdue = ledger.bill(resident, 1);
    final latest = ledger.bill(resident, 2);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    String period(Bill bill) =>
        'Periode ${DateFormat('MMM yyyy', 'id').format(bill.due)}';
    expect(find.text(period(overdue)), findsOneWidget);
    expect(find.text('Jatuh tempo ${shortDate(overdue.due)}'), findsOneWidget);
    expect(find.text('• Terlambat'), findsOneWidget);
    expect(find.text('• Lunas'), findsNWidgets(2));
    expect(find.text(period(latest)), findsOneWidget);
    expect(find.text('Dibayar ${shortDate(latest.paid!)}'), findsOneWidget);
    expect(find.text(period(first)), findsOneWidget);
    expect(find.text('Dibayar ${shortDate(first.paid!)}'), findsOneWidget);

    await tap(t, find.text('Lunas'));
    expect(find.text('• Lunas'), findsNWidgets(2));
    expect(find.text('• Terlambat'), findsNothing);
    expect(find.text(period(overdue)), findsNothing);
    expect(find.text(period(latest)), findsOneWidget);
    expect(find.text(period(first)), findsOneWidget);

    await tap(t, find.text('Belum Bayar'));
    expect(find.text('• Terlambat'), findsOneWidget);
    expect(find.text('• Lunas'), findsNothing);
    expect(find.text(period(overdue)), findsOneWidget);

    await tap(t, find.text('Semua'));
    expect(find.text('• Terlambat'), findsOneWidget);
    expect(find.text('• Lunas'), findsNWidgets(2));
  });

  testWidgets('Notifikasi menggabungkan pengingat, pengumuman, dan pembayaran', (
    t,
  ) async {
    repo.accountValue = residentAccount();
    final now = today();
    final anchor = DateTime(now.year, now.month, 5);
    repo.residentValue = siti(userId: 'uid', start: anchor);
    await open(t, authenticated: true);
    repo.publishLedger(Ledger({'one_0': anchor}, {'one_0': 'Ibu Marlin'}));
    repo.publishInbox([
      Message(
        'Kerja bakti',
        'Bersih-bersih hari Minggu pagi.',
        now,
        1,
        null,
        null,
      ),
      Message(
        'Pengingat Pembayaran',
        'Mohon lakukan pembayaran.',
        now.subtract(const Duration(days: 1)),
        1,
        'one_1',
        'Siti',
      ),
    ]);
    await t.pumpAndSettle();
    expect(find.text('Kerja bakti'), findsOneWidget);
    expect(find.text('Pengingat Pembayaran'), findsOneWidget);
    expect(find.text('Semua tagihan sudah lunas'), findsNothing);
    expect(find.text('Terima kasih telah melakukan pembayaran.'), findsNothing);
    expect(find.text('• Lunas'), findsOneWidget);
    expect(find.text('Jatuh tempo berikutnya'), findsOneWidget);
    expect(find.byType(ResidentCard), findsNWidgets(2));
    expect(t.getSize(find.byType(ResidentCard).first).width, 328);
    await tap(t, find.byTooltip('Notifikasi'));
    expect(find.text('Notifikasi'), findsOneWidget);
    expect(find.text('Beranda'), findsNothing);
    expect(find.text('Terbaru'), findsOneWidget);
    expect(find.text('Pengumuman Baru'), findsOneWidget);
    expect(
      find.text('Kerja bakti — Bersih-bersih hari Minggu pagi.'),
      findsOneWidget,
    );
    expect(find.text('Pengingat Pembayaran'), findsOneWidget);
    expect(find.text('Mohon lakukan pembayaran.'), findsOneWidget);
    expect(find.text('Pembayaran Tercatat'), findsOneWidget);
    expect(
      find.text(
        'Pembayaran sewa periode ${DateFormat('MMM yyyy', 'id').format(anchor)} telah dicatat lunas oleh pemilik kos.',
      ),
      findsOneWidget,
    );
    expect(find.text(shortDate(anchor)), findsOneWidget);
    await tap(t, find.text('Kerja bakti — Bersih-bersih hari Minggu pagi.'));
    expect(find.text('Detail Pengumuman'), findsOneWidget);
    expect(find.text('Kerja bakti'), findsOneWidget);
    expect(find.text('Bersih-bersih hari Minggu pagi.'), findsOneWidget);
    await tap(t, find.byTooltip('Kembali'));
    expect(find.text('Notifikasi'), findsOneWidget);
    await tap(t, find.byTooltip('Kembali'));
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Terbaru'), findsNothing);
  });

  testWidgets('Jadwal lunas menampilkan jatuh tempo berikutnya', (t) async {
    repo.accountValue = residentAccount();
    final now = today();
    final anchor = DateTime(now.year, now.month, 5);
    final resident = siti(userId: 'uid', start: anchor);
    repo.residentValue = resident;
    await open(t, authenticated: true);
    repo.publishLedger(Ledger({'one_0': anchor}, {'one_0': 'Ibu Marlin'}));
    await t.pumpAndSettle();
    expect(find.text('Semua tagihan sudah lunas'), findsNothing);
    expect(find.text('Terima kasih telah melakukan pembayaran.'), findsNothing);
    expect(find.text('Jatuh tempo berikutnya'), findsOneWidget);
    expect(find.text('• Lunas'), findsOneWidget);
    final ledger = Ledger({'one_0': anchor});
    final next = ledger.bill(resident, 1);
    final nextDue = dueOn(anchor, 1);
    final nextDueLabel = DateFormat('d MMMM yyyy', 'id').format(nextDue);
    expect(find.text(nextDueLabel), findsOneWidget);
    expect(find.text('Periode sewa ${next.range}'), findsOneWidget);
    await tap(t, find.text('Jadwal'));
    expect(find.text('Pembayaran berikutnya'), findsOneWidget);
    expect(find.text('Semua tagihan sudah lunas'), findsNothing);
    expect(find.text(nextDueLabel), findsOneWidget);
    expect(find.text(next.range), findsOneWidget);
    expect(find.text('• Belum Bayar'), findsOneWidget);
    expect(find.text('Sisa waktu'), findsOneWidget);
    final days = next.due.difference(today()).inDays;
    expect(find.text('$days hari lagi'), findsOneWidget);
    expect(find.text('• Lunas'), findsOneWidget);
  });

  testWidgets(
    'Error pembayaran tampil di Beranda, Jadwal, Riwayat, dan Notifikasi',
    (t) async {
      repo.paymentsForError = const DataConflict('Data pembayaran rusak');
      repo.accountValue = residentAccount();
      repo.residentValue = siti(userId: 'uid');
      await open(t, authenticated: true);
      expect(find.text('Tagihan gagal dimuat'), findsOneWidget);
      expect(find.text('Data pembayaran rusak'), findsOneWidget);
      expect(
        find.text('Buka kembali tab ini untuk mencoba lagi.'),
        findsOneWidget,
      );
      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);
      await tap(t, find.byTooltip('Notifikasi'));
      expect(find.text('Notifikasi'), findsOneWidget);
      expect(find.text('Notifikasi gagal dimuat'), findsOneWidget);
      expect(find.text('Data pembayaran rusak'), findsOneWidget);
      expect(find.text('Beranda'), findsNothing);
      await tap(t, find.byTooltip('Kembali'));
      await tap(t, find.text('Jadwal'));
      expect(find.text('Tagihan gagal dimuat'), findsOneWidget);
      await tap(t, find.text('Riwayat'));
      expect(find.text('Tagihan gagal dimuat'), findsOneWidget);
      expect(repo.messagesForCalls, 2);
    },
  );

  testWidgets(
    'Penghuni diarsipkan saat membuka Jadwal melihat akun tidak aktif',
    (t) async {
      repo.accountValue = residentAccount();
      repo.residentValue = siti(userId: 'uid');
      await open(t, authenticated: true);
      await tap(t, find.text('Jadwal'));
      expect(repo.paymentsForCalls, 2);
      final archived = siti(userId: 'uid', active: false);
      repo.residentValue = archived;
      repo.residentUpdates.add(archived);
      await t.pumpAndSettle();
      expect(find.text('Akun tidak aktif'), findsOneWidget);
      expect(find.text('Jadwal'), findsNothing);
      expect(find.text('Beranda'), findsNothing);
      expect(repo.paymentsForCalls, 2);
    },
  );

  testWidgets('Profil penghuni menampilkan data read-only', (t) async {
    repo.accountValue = residentAccount();
    repo.residentValue = siti(userId: 'uid', start: DateTime(2026, 1, 5));
    await open(t, authenticated: true);
    await tap(t, find.text('Profil'));
    expect(find.text('Profil'), findsNWidgets(2));
    expect(find.text('Penghuni · Kamar 01'), findsOneWidget);
    expect(find.text('Data Penghuni'), findsNothing);
    expect(find.text('Siti'), findsOneWidget);
    expect(find.text('siti@example.test'), findsOneWidget);
    expect(find.text('08123456789'), findsOneWidget);
    expect(find.text('Kamar 01 · Kos Alin Biru'), findsOneWidget);
    expect(
      find.text('Mulai sewa 5 Januari 2026 · jatuh tempo tgl 5'),
      findsOneWidget,
    );
    expect(find.text('Ubah Kata Sandi'), findsOneWidget);
    expect(find.text('Pengaturan Notifikasi'), findsOneWidget);
    expect(find.text('Tentang KostKita'), findsOneWidget);
    expect(find.text('Keluar'), findsOneWidget);
    expect(find.text('Edit Profil'), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
    await tap(t, find.text('Tentang KostKita'));
    expect(find.text('Tentang KostKita'), findsNWidgets(2));
    expect(find.textContaining('Kos Alin Biru'), findsWidgets);
    await tap(t, find.text('Tutup'));
    expect(find.text('Tentang KostKita'), findsOneWidget);
  });

  testWidgets('Pengaturan notifikasi penghuni hanya menyimpan preferensi', (
    t,
  ) async {
    repo.accountValue = residentAccount();
    repo.residentValue = siti(userId: 'uid');
    await open(t, authenticated: true);
    await tap(t, find.text('Profil'));
    await tap(t, find.text('Pengaturan Notifikasi'));
    expect(find.text('Izinkan notifikasi'), findsOneWidget);
    expect(t.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isTrue);
    await tap(t, find.byType(SwitchListTile));
    expect(repo.notificationCalls, [false]);
    expect(repo.updateProfileCalls, 0);
    expect(repo.accountValue?.notifications, isFalse);
    expect(find.text('Preferensi disimpan.'), findsOneWidget);
    await tap(t, find.text('Pengaturan Notifikasi'));
    expect(
      t.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
  });

  testWidgets('Ubah kata sandi penghuni memvalidasi isian sebelum menyimpan', (
    t,
  ) async {
    repo.accountValue = residentAccount();
    repo.residentValue = siti(userId: 'uid');
    await open(t, authenticated: true);
    await tap(t, find.text('Profil'));
    await tap(t, find.text('Ubah Kata Sandi'));
    expect(find.text('Ubah kata sandi'), findsOneWidget);
    expect(
      find.text('Masukkan kata sandi saat ini untuk login.siti@example.test.'),
      findsOneWidget,
    );
    await tap(t, find.text('Simpan'));
    expect(find.text('Masukkan kata sandi saat ini.'), findsOneWidget);
    expect(repo.passwordChanges, isEmpty);

    await t.enterText(find.byType(TextFormField).at(0), 'lama123');
    await t.enterText(find.byType(TextFormField).at(1), 'baru');
    await tap(t, find.text('Simpan'));
    expect(find.text('Kata sandi baru minimal 6 karakter.'), findsOneWidget);

    await t.enterText(find.byType(TextFormField).at(1), 'lama123');
    await t.enterText(find.byType(TextFormField).at(2), 'lama123');
    await tap(t, find.text('Simpan'));
    expect(find.text('Kata sandi baru harus berbeda.'), findsOneWidget);

    await t.enterText(find.byType(TextFormField).at(1), 'baru123');
    await t.enterText(find.byType(TextFormField).at(2), 'baru124');
    await tap(t, find.text('Simpan'));
    expect(find.text('Kata sandi baru tidak sama.'), findsOneWidget);
    expect(repo.passwordChanges, isEmpty);

    await tap(t, find.text('Batal'));
    expect(find.text('Ubah kata sandi'), findsNothing);
    expect(repo.passwordChanges, isEmpty);
  });

  testWidgets('Kata sandi baru penghuni menggantikan kata sandi lama', (
    t,
  ) async {
    repo.accountValue = residentAccount();
    repo.residentValue = siti(userId: 'uid');
    await open(t, authenticated: true);
    await tap(t, find.text('Profil'));
    await tap(t, find.text('Ubah Kata Sandi'));
    await t.enterText(find.byType(TextFormField).at(0), 'lama123');
    await t.enterText(find.byType(TextFormField).at(1), 'baru123');
    await t.enterText(find.byType(TextFormField).at(2), 'baru123');
    await tap(t, find.text('Simpan'));
    expect(repo.passwordChanges, [
      ['lama123', 'baru123'],
    ]);
    expect(find.text('Ubah kata sandi'), findsNothing);
    expect(find.text('Kata sandi berhasil diubah.'), findsOneWidget);
  });

  testWidgets('Kata sandi lama salah tidak menutup dialog', (t) async {
    repo.changePasswordError = FirebaseException(
      plugin: 'firebase_auth',
      code: 'wrong-password',
    );
    repo.accountValue = residentAccount();
    repo.residentValue = siti(userId: 'uid');
    await open(t, authenticated: true);
    await tap(t, find.text('Profil'));
    await tap(t, find.text('Ubah Kata Sandi'));
    await t.enterText(find.byType(TextFormField).at(0), 'salah123');
    await t.enterText(find.byType(TextFormField).at(1), 'baru123');
    await t.enterText(find.byType(TextFormField).at(2), 'baru123');
    await tap(t, find.text('Simpan'));
    expect(find.text('Kata sandi saat ini salah.'), findsOneWidget);
    expect(find.text('Ubah kata sandi'), findsOneWidget);
    expect(find.text('Kata sandi berhasil diubah.'), findsNothing);
  });

  testWidgets('Pemilik juga mengubah kata sandi lewat form yang sama', (
    t,
  ) async {
    await open(t, authenticated: true);
    await tap(t, find.text('Profil'));
    await tap(t, find.text('Ubah Kata Sandi'));
    expect(
      find.text('Masukkan kata sandi saat ini untuk pemilik@example.test.'),
      findsOneWidget,
    );
    await t.enterText(find.byType(TextFormField).at(0), 'KosKita123!');
    await t.enterText(find.byType(TextFormField).at(1), 'KosKita456!');
    await t.enterText(find.byType(TextFormField).at(2), 'KosKita456!');
    await tap(t, find.text('Simpan'));
    expect(repo.passwordChanges, [
      ['KosKita123!', 'KosKita456!'],
    ]);
    expect(find.text('Kata sandi berhasil diubah.'), findsOneWidget);
  });

  testWidgets('Keluar dari profil penghuni kembali ke halaman login', (
    t,
  ) async {
    repo.accountValue = residentAccount();
    repo.residentValue = siti(userId: 'uid');
    await open(t, authenticated: true);
    await tap(t, find.text('Profil'));
    await t.scrollUntilVisible(find.text('Keluar'), 150);
    await tap(t, find.text('Keluar'));
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets('Penghuni diarsipkan melihat layar tidak aktif tanpa menu', (
    t,
  ) async {
    repo.accountValue = residentAccount();
    repo.residentValue = siti(userId: 'uid', active: false);
    await open(t, authenticated: true);
    expect(find.text('Akun tidak aktif'), findsOneWidget);
    expect(
      find.text(
        'Data penghuni untuk akun ini sudah diarsipkan. Hubungi pemilik kos bila memerlukan bantuan.',
      ),
      findsOneWidget,
    );
    expect(find.text('Siti'), findsOneWidget);
    expect(find.text('Kamar 01'), findsOneWidget);
    expect(find.text('Beranda'), findsNothing);
    expect(find.text('Jadwal'), findsNothing);
    expect(find.text('Riwayat'), findsNothing);
    expect(find.text('Pengumuman'), findsNothing);
    expect(find.text('Profil'), findsNothing);
    expect(repo.paymentsForCalls, 0);
    expect(repo.messagesForCalls, 0);
    await tap(t, find.text('Keluar'));
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets(
    'Penghuni yang diarsipkan langsung beralih ke layar tidak aktif',
    (t) async {
      repo.accountValue = residentAccount();
      repo.residentValue = siti(userId: 'uid');
      await open(t, authenticated: true);
      expect(find.text('Beranda'), findsOneWidget);
      expect(repo.paymentsForCalls, 1);
      expect(repo.messagesForCalls, 1);
      final archived = siti(userId: 'uid', active: false);
      repo.residentValue = archived;
      repo.residentUpdates.add(archived);
      await t.pumpAndSettle();
      expect(find.text('Akun tidak aktif'), findsOneWidget);
      expect(find.text('Beranda'), findsNothing);
      expect(find.text('Profil'), findsNothing);
      expect(repo.paymentsForCalls, 1);
      expect(repo.messagesForCalls, 1);
    },
  );

  testWidgets('Data penghuni tidak ditemukan menampilkan pemberitahuan', (
    t,
  ) async {
    repo.accountValue = residentAccount();
    repo.residentValue = null;
    await open(t, authenticated: true);
    expect(find.text('Data penghuni tidak ditemukan'), findsOneWidget);
    expect(find.text('Beranda'), findsNothing);
    await tap(t, find.text('Keluar'));
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets('Error data penghuni menampilkan pemberitahuan dan bisa keluar', (
    t,
  ) async {
    repo.accountValue = residentAccount();
    repo.residentError = const DataConflict('Data rusak');
    await open(t, authenticated: true);
    expect(find.text('Data penghuni gagal dimuat'), findsOneWidget);
    expect(find.text('Data rusak'), findsOneWidget);
    expect(find.text('Beranda'), findsNothing);
    await tap(t, find.text('Keluar'));
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets('Tambah, cari, edit, batal hapus dan arsipkan penghuni', (
    t,
  ) async {
    await open(t, authenticated: true);
    t.view.physicalSize = const Size(360, 1000);
    await t.pumpAndSettle();
    await tap(t, find.text('Lihat semua'));
    await tap(t, find.text('+ Tambah Penghuni'));
    await tap(t, find.text('Simpan'));
    expect(repo.saved, isNull);
    await t.enterText(find.byType(TextFormField).at(0), 'Rizky Pratama');
    await t.enterText(find.byType(TextFormField).at(1), 'Rizky@Example.test');
    await t.enterText(find.byType(TextFormField).at(2), '081234567890');
    await t.enterText(find.byType(TextFormField).at(3), 'rahasia1');
    await t.enterText(find.byType(TextFormField).at(4), 'rahasia1');
    await tap(t, find.byType(DropdownButtonFormField<int>));
    await tap(t, find.text('Kamar 01').last);
    await tap(t, find.text('Pilih tanggal'));
    await tap(t, find.text('OKE'));
    await tap(t, find.text('Simpan'));
    expect(repo.saved?.room, 1);
    expect(repo.saved?.userId, 'uid-new');
    expect(repo.saved?.email, 'rizky@example.test');
    expect(repo.addedPassword, 'rahasia1');
    expect(
      find.text('Penghuni dan akun login berhasil dibuat'),
      findsOneWidget,
    );
    expect(find.text('Rizky Pratama'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'kamar 02');
    await t.pumpAndSettle();
    expect(find.text('Penghuni tidak ditemukan'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'RIZKY');
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Edit Rizky Pratama'));
    expect(find.text('Kata Sandi Awal'), findsNothing);
    expect(find.text('Kata Sandi Penghuni Saat Ini'), findsNothing);
    await t.enterText(find.byType(TextFormField).first, 'Rizky');
    await tap(t, find.text('Simpan Perubahan'));
    expect(repo.saved?.id, 'one');
    expect(repo.saved?.userId, 'uid-new');
    await tap(t, find.byTooltip('Hapus Rizky'));
    await tap(t, find.text('Batal'));
    expect(repo.archived, isFalse);
    await tap(t, find.byTooltip('Hapus Rizky'));
    await tap(t, find.text('Hapus'));
    expect(repo.archived, isTrue);
    expect(find.text('Belum ada penghuni'), findsOneWidget);
    await tap(t, find.byTooltip('Arsip penghuni'));
    expect(find.text('Rizky'), findsOneWidget);
  });

  testWidgets('Edit penghuni mempertahankan penanda akun', (t) async {
    await open(t, authenticated: true);
    repo.people.add([
      Resident(
        id: 'one',
        userId: 'uid-1',
        name: 'Siti',
        email: 'siti@example.test',
        phone: '08123456789',
        room: 1,
        start: today(),
      ),
    ]);
    await t.pumpAndSettle();
    await tap(t, find.text('Lihat semua'));
    await tap(t, find.byTooltip('Edit Siti'));
    expect(find.text('Kata Sandi Awal'), findsNothing);
    expect(
      t.widget<TextFormField>(find.byType(TextFormField).at(1)).enabled,
      isTrue,
    );
    await t.enterText(find.byType(TextFormField).first, 'Siti Baru');
    await tap(t, find.text('Simpan Perubahan'));
    expect(repo.saved?.userId, 'uid-1');
    expect(repo.saved?.name, 'Siti Baru');
    expect(repo.addedPassword, isNull);
    expect(repo.residentEmailChanges, isEmpty);
  });

  testWidgets('Pemilik dapat mengubah email setelah konfirmasi sandi', (
    t,
  ) async {
    await open(t, authenticated: true);
    await tap(t, find.text('Profil'));
    await tap(t, find.text('Edit Profil'));
    expect(find.text('Kata Sandi Saat Ini'), findsNothing);
    await t.enterText(find.byType(TextFormField).first, 'Ibu Marlin Baru');
    await tap(t, find.text('Simpan'));
    expect(repo.emailChanges, isEmpty);
    expect(repo.updateProfileCalls, 1);

    await tap(t, find.text('Edit Profil'));
    await t.enterText(
      find.byType(TextFormField).at(2),
      'Pemilik.Baru@example.test',
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Simpan'));
    expect(find.text('Kata sandi saat ini wajib diisi.'), findsOneWidget);
    expect(repo.emailChanges, isEmpty);

    await t.enterText(find.byType(TextFormField).at(3), 'sandi-lama');
    repo.changeEmailError = FirebaseException(
      plugin: 'firebase_auth',
      code: 'invalid-credential',
    );
    await tap(t, find.text('Simpan'));
    expect(find.text('Kata sandi saat ini salah.'), findsOneWidget);
    repo.changeEmailError = FirebaseException(
      plugin: 'firebase_auth',
      code: 'email-already-in-use',
    );
    await tap(t, find.text('Simpan'));
    expect(
      find.text('Email sudah digunakan akun lain. Gunakan email berbeda.'),
      findsOneWidget,
    );
    expect(repo.updateProfileCalls, 1);

    repo.changeEmailError = null;
    await tap(t, find.text('Simpan'));
    expect(repo.emailChanges.last, ['pemilik.baru@example.test', 'sandi-lama']);
    expect(find.text('pemilik.baru@example.test'), findsOneWidget);
    expect(repo.updateProfileCalls, 2);
  });

  testWidgets('Email login penghuni dapat diubah dengan sandi saat ini', (
    t,
  ) async {
    await open(t, authenticated: true);
    repo.people.add([siti(userId: 'uid-siti')]);
    await t.pumpAndSettle();
    await tap(t, find.text('Lihat semua'));
    await tap(t, find.byTooltip('Edit Siti'));
    final email = find.byType(TextFormField).at(1);
    await t.enterText(email, 'SITI@example.test');
    expect(find.text('Kata Sandi Penghuni Saat Ini'), findsNothing);
    await t.enterText(email, 'Siti.Baru@example.test');
    await t.pumpAndSettle();
    await tap(t, find.text('Simpan Perubahan'));
    expect(
      find.text('Kata sandi penghuni saat ini wajib diisi.'),
      findsOneWidget,
    );
    expect(repo.residentEmailChanges, isEmpty);

    await t.enterText(find.byType(TextFormField).at(3), 'sandi-siti');
    repo.changeEmailError = FirebaseException(
      plugin: 'firebase_auth',
      code: 'wrong-password',
    );
    await tap(t, find.text('Simpan Perubahan'));
    expect(find.text('Kata sandi penghuni saat ini salah.'), findsOneWidget);
    expect(repo.saved, isNull);

    repo.changeEmailError = null;
    await tap(t, find.text('Simpan Perubahan'));
    expect(repo.residentEmailChanges.last, [
      'siti.baru@example.test',
      'sandi-siti',
    ]);
    expect(repo.saved?.userId, 'uid-siti');
    expect(
      find.text('Data penghuni dan email login berhasil diperbarui'),
      findsOneWidget,
    );
  });

  testWidgets('Edit penghuni lama tanpa akun membuatkan akun login', (t) async {
    await open(t, authenticated: true);
    repo.people.add([
      Resident(
        id: 'one',
        name: 'Rizky',
        email: 'rizky@example.test',
        phone: '081234567890',
        room: 1,
        start: today(),
      ),
    ]);
    await t.pumpAndSettle();
    await tap(t, find.text('Lihat semua'));
    await tap(t, find.byTooltip('Edit Rizky'));
    expect(find.text('Akun Login Penghuni'), findsOneWidget);
    expect(find.text('Kata Sandi Penghuni Saat Ini'), findsNothing);
    await t.enterText(find.byType(TextFormField).at(0), 'Rizky Baru');
    await t.enterText(
      find.byType(TextFormField).at(1),
      'rizky.baru@example.test',
    );
    await t.enterText(find.byType(TextFormField).at(3), 'rahasia2');
    await t.enterText(find.byType(TextFormField).at(4), 'rahasia2');
    await tap(t, find.text('Simpan Perubahan'));
    expect(repo.saved?.id, 'one');
    expect(repo.saved?.name, 'Rizky Baru');
    expect(repo.saved?.email, 'rizky.baru@example.test');
    expect(repo.saved?.userId, 'uid-new');
    expect(repo.addedPassword, 'rahasia2');
    expect(
      find.text('Data penghuni dan akun login berhasil disimpan'),
      findsOneWidget,
    );
  });
}
