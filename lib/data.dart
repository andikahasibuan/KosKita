import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart'
    show FirebaseAuthPlatform;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

part 'rental.dart';

const roomCount = 14;

class Owner {
  final String name;
  final String email;
  final String phone;
  final bool notifications;

  const Owner(this.name, this.email, this.phone, this.notifications);
}

class Resident {
  const Resident({
    this.id,
    this.userId,
    required this.name,
    required this.email,
    required this.phone,
    required this.room,
    required this.start,
    this.active = true,
  });

  final String? id;
  final String? userId;
  final String name;
  final String email;
  final String phone;
  final int room;
  final DateTime start;
  final bool active;
  String get roomLabel => 'Kamar ${room.toString().padLeft(2, '0')}';

  bool matches(String query) {
    final term = query.toLowerCase().trim();
    return name.toLowerCase().contains(term) ||
        roomLabel.toLowerCase().contains(term);
  }

  factory Resident.fromMap(String id, Map<String, dynamic> data) => Resident(
    id: id,
    userId: data['userId'],
    name: data['name'],
    email: data['email'],
    phone: data['phone'],
    room: data['room'],
    start: DateTime.parse(data['start']),
    active: data['active'] as bool? ?? true,
  );

  Map<String, dynamic> toMap() => {
    'name': name, 'email': email, 'phone': phone, 'room': room,
    // A rental date is a calendar day, independent of time zone.
    'start': start.toIso8601String().split('T').first, 'active': active,
    if (userId != null) 'userId': userId,
  };
}

class Account {
  const Account({
    required this.role,
    required this.name,
    required this.email,
    required this.phone,
    required this.notifications,
    this.residentId,
  });

  final String role;
  final String name;
  final String email;
  final String phone;
  final bool notifications;
  final String? residentId;

  bool get isOwner => role == 'pemilik';
  bool get isResident => role == 'penghuni';
}

abstract interface class KosRepository {
  Stream<String?> get sessions;
  Future<void> login(String email, String password);
  Future<void> logout();
  Future<void> resetPassword(String email);
  Future<void> changePassword(String currentPassword, String newPassword);
  Stream<Account?> account(String uid);
  Future<void> updateProfile(String name, String phone, bool notifications);
  Future<void> changeEmail(String newEmail, String currentPassword);
  Future<void> updateNotifications(bool enabled);
  Stream<List<Resident>> residents({bool active = true});
  Stream<Resident?> resident(String id);
  Future<void> save(Resident resident);
  Future<void> addResident(Resident resident, String initialPassword);
  Future<void> changeResidentEmail(Resident resident, String residentPassword);
  Future<void> archive(Resident resident);
  Stream<Ledger> payments();
  Stream<Ledger> paymentsFor(String residentId);
  Future<String?> record(Bill bill, DateTime? paid);
  Stream<List<Message>> messages();
  Stream<List<Message>> messagesFor(String residentId);
  Future<void> remind(Bill bill);
  Future<void> publish(String title, String body, List<Resident> recipients);
}

class EmulatorRepository implements KosRepository {
  final FirebaseApp _app;
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  EmulatorRepository._(this._app, this._auth, this._db);

  static Future<EmulatorRepository> connect() async {
    // Reapply the Auth emulator before a persisted user is restored after a
    // full page reload; release web builds do not persist this by default.
    FirebaseAuthPlatform.persistWebEmulatorOrigin = true;
    final app = await Firebase.initializeApp(
      // Native Firestore resolves the default app when creating its delegate.
      // Keep the existing app name on web to preserve saved browser sessions.
      name: kIsWeb ? null : defaultFirebaseAppName,
      demoProjectId: 'demo-koskita',
    );
    final auth = FirebaseAuth.instanceFor(app: app);
    final db = FirebaseFirestore.instanceFor(app: app);
    await auth.useAuthEmulator('127.0.0.1', 9099);
    db.useFirestoreEmulator('127.0.0.1', 8080);
    return EmulatorRepository._(app, auth, db);
  }

  @override
  Stream<String?> get sessions =>
      _auth.authStateChanges().map((user) => user?.uid);

  @override
  Future<void> login(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email, password: password);

  @override
  Future<void> logout() => _auth.signOut();

  @override
  Future<void> resetPassword(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  @override
  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw const DataConflict('Sesi tidak tersedia. Silakan masuk kembali.');
    }
    // Firebase only allows a password update right after verifying the
    // current credential, so confirm the old password first.
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: currentPassword),
    );
    await user.updatePassword(newPassword);
  }

  @override
  Future<void> changeEmail(String newEmail, String currentPassword) async {
    final user = _auth.currentUser;
    final oldEmail = user?.email;
    if (user == null || oldEmail == null) {
      throw const DataConflict('Sesi tidak tersedia. Silakan masuk kembali.');
    }
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: oldEmail, password: currentPassword),
    );
    final email = newEmail.trim().toLowerCase();
    await _updateEmulatorEmail(user, email);
    await _auth.signInWithEmailAndPassword(
      email: email,
      password: currentPassword,
    );
  }

  Future<void> _updateEmulatorEmail(User user, String email) async {
    // Current FlutterFire only exposes the email verification link flow.
    // Use the local Auth API with a freshly authenticated user's own token.
    final token = await user.getIdToken(true);
    final response = await http.post(
      Uri.http(
        '127.0.0.1:9099',
        '/identitytoolkit.googleapis.com/v1/accounts:update',
        {'key': _app.options.apiKey},
      ),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'idToken': token, 'email': email}),
    );
    if (response.statusCode == 200) return;
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final code = switch (body['error']?['message']) {
      'EMAIL_EXISTS' => 'email-already-in-use',
      'INVALID_EMAIL' => 'invalid-email',
      'CREDENTIAL_TOO_OLD_LOGIN_AGAIN' => 'requires-recent-login',
      'TOO_MANY_ATTEMPTS_TRY_LATER' => 'too-many-requests',
      _ => 'email-update-failed',
    };
    throw FirebaseAuthException(code: code);
  }

  @override
  Stream<Account?> account(String uid) => _db
      .collection('users')
      .doc(uid)
      .snapshots(includeMetadataChanges: true)
      .map((snapshot) {
        final data = snapshot.data();
        if (data == null) return null;
        return Account(
          role: data['role'] as String? ?? '',
          name: data['name'] as String? ?? '',
          email: _auth.currentUser?.email ?? '',
          phone: data['phone'] as String? ?? '',
          notifications: data['notifications'] as bool? ?? false,
          residentId: data['residentId'] as String?,
        );
      });

  @override
  Future<void> updateProfile(String name, String phone, bool notifications) =>
      _db.collection('users').doc(_auth.currentUser!.uid).update({
        'name': name,
        'phone': phone,
        'notifications': notifications,
      });

  @override
  Future<void> updateNotifications(bool enabled) => _db
      .collection('users')
      .doc(_auth.currentUser!.uid)
      .update({'notifications': enabled});

  @override
  Stream<List<Resident>> residents({bool active = true}) => _db
      .collection('residents')
      .where('active', isEqualTo: active)
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.docs
                .map((doc) => Resident.fromMap(doc.id, doc.data()))
                .toList()
              ..sort((a, b) => a.room.compareTo(b.room)),
      );

  @override
  Stream<Resident?> resident(String id) =>
      _db.collection('residents').doc(id).snapshots().map((snapshot) {
        final data = snapshot.data();
        return data == null ? null : Resident.fromMap(snapshot.id, data);
      });

  @override
  Future<void> save(Resident resident) => _db
      .collection('residents')
      .doc(resident.id)
      .update(resident.toMap()..remove('email'));

  @override
  Future<void> changeResidentEmail(
    Resident resident,
    String residentPassword,
  ) async {
    final doc = _db.collection('residents').doc(resident.id!);
    final current = (await doc.get(const GetOptions(source: Source.server)))
        .data();
    if (current == null ||
        current['active'] != true ||
        current['userId'] != resident.userId ||
        resident.userId == null) {
      throw const DataConflict(
        'Data penghuni sudah berubah. Buka ulang formulir.',
      );
    }
    final oldEmail = current['email'] as String;
    final app = await Firebase.initializeApp(
      name: 'resident-email-${DateTime.now().microsecondsSinceEpoch}',
      options: _app.options,
    );
    final auth = FirebaseAuth.instanceFor(app: app);
    try {
      await auth.useAuthEmulator('127.0.0.1', 9099);
      final credential = await auth.signInWithEmailAndPassword(
        email: oldEmail,
        password: residentPassword,
      );
      final user = credential.user!;
      if (user.uid != resident.userId) {
        throw const DataConflict(
          'Akun login tidak cocok dengan data penghuni.',
        );
      }
      await _updateEmulatorEmail(user, resident.email);
      try {
        await _db.runTransaction((transaction) async {
          final latest = (await transaction.get(doc)).data();
          if (latest == null ||
              latest['email'] != oldEmail ||
              latest['userId'] != user.uid ||
              latest['active'] != true) {
            throw const DataConflict(
              'Data penghuni sudah berubah. Buka ulang formulir.',
            );
          }
          transaction.update(doc, resident.toMap());
        });
      } catch (_) {
        try {
          final updated = await auth.signInWithEmailAndPassword(
            email: resident.email,
            password: residentPassword,
          );
          if (updated.user?.uid != user.uid) {
            throw const DataConflict(
              'Akun login tidak cocok dengan data penghuni.',
            );
          }
          await _updateEmulatorEmail(updated.user!, oldEmail);
        } catch (_) {
          throw const DataConflict(
            'Email login sudah berubah, tetapi data penghuni gagal disimpan. '
            'Email lama tidak dapat dipulihkan.',
          );
        }
        rethrow;
      }
    } finally {
      try {
        await auth.signOut();
      } catch (_) {}
      try {
        await app.delete();
      } catch (_) {}
    }
  }

  @override
  Future<void> addResident(Resident resident, String initialPassword) async {
    final email = resident.email.trim().toLowerCase();
    final isNew = resident.id == null;
    final appName =
        'resident-provisioning-${DateTime.now().microsecondsSinceEpoch}';
    FirebaseApp? secondary;
    User? created;
    try {
      // A secondary app creates the login without replacing the owner session.
      // Reuse the primary app's options, including when it is named on web.
      secondary = await Firebase.initializeApp(
        name: appName,
        options: _app.options,
      );
      final auth = FirebaseAuth.instanceFor(app: secondary);
      await auth.useAuthEmulator('127.0.0.1', 9099);
      final db = FirebaseFirestore.instanceFor(app: secondary);
      db.useFirestoreEmulator('127.0.0.1', 8080);
      final credential = await auth.createUserWithEmailAndPassword(
        email: email,
        password: initialPassword,
      );
      final user = credential.user!;
      created = user;
      await user.getIdToken();
      final id = resident.id ?? _db.collection('residents').doc().id;
      final record = Resident(
        id: id,
        name: resident.name,
        email: email,
        phone: resident.phone,
        room: resident.room,
        start: resident.start,
      );
      final doc = _db.collection('residents').doc(id);
      await doc.set(record.toMap());
      try {
        // The new account links its own role document and resident marker
        // under the existing self-claim rules.
        final batch = db.batch();
        batch.set(db.collection('users').doc(user.uid), {
          'role': 'penghuni',
          'name': record.name,
          'phone': record.phone,
          'notifications': true,
          'residentId': id,
        });
        batch.update(db.collection('residents').doc(id), {'userId': user.uid});
        await batch.commit();
      } catch (_) {
        if (isNew) {
          try {
            await doc.update({'active': false});
          } catch (_) {}
        }
        try {
          await user.delete();
        } catch (_) {}
        created = null;
        throw const DataConflict(
          'Akun penghuni gagal dibuat. Silakan coba lagi.',
        );
      }
    } catch (_) {
      final user = created;
      if (user != null) {
        try {
          await user.delete();
        } catch (_) {}
      }
      rethrow;
    } finally {
      final app = secondary;
      if (app != null) {
        try {
          await FirebaseAuth.instanceFor(app: app).signOut();
        } catch (_) {}
        try {
          await app.delete();
        } catch (_) {}
      }
    }
  }

  @override
  Future<void> archive(Resident resident) =>
      _db.collection('residents').doc(resident.id!).update({'active': false});

  Ledger _ledger(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final dates = <String, DateTime>{};
    final names = <String, String?>{};
    for (final doc in snapshot.docs) {
      final data = doc.data();
      dates[doc.id] = DateTime.parse(data['paid']);
      names[doc.id] = data['ownerName'] as String?;
    }
    return Ledger(dates, names);
  }

  @override
  Stream<Ledger> payments() =>
      _db.collection('payments').snapshots().map(_ledger);

  @override
  Stream<Ledger> paymentsFor(String residentId) => _db
      .collection('payments')
      .where('residentId', isEqualTo: residentId)
      .snapshots()
      .map(_ledger);

  // Re-check the selected period on the server so another device cannot
  // accidentally overwrite a payment or remind somebody who has since paid.
  Future<void> _writeBill(
    Bill bill,
    void Function(Transaction, Map<String, dynamic>?) write,
  ) => _db.runTransaction((tx) async {
    final person = await tx.get(
      _db.collection('residents').doc(bill.resident.id!),
    );
    final payments = _db.collection('payments');
    final first = await tx.get(payments.doc('${bill.resident.id}_0'));
    final current = bill.index == 0
        ? first
        : await tx.get(payments.doc(bill.id));
    if (person.data()?['active'] != true ||
        first.data()?['paid'] != dayKey(bill.first) ||
        current.data()?['paid'] != dayKey(bill.paid)) {
      throw const DataConflict(
        'Data sudah berubah. Buka kembali daftar pembayaran.',
      );
    }
    write(tx, current.data());
  });

  @override
  Future<String?> record(Bill bill, DateTime? paid) async {
    final uid = _auth.currentUser!.uid;
    final profile = await _db.collection('users').doc(uid).get();
    final profileName = (profile.data()?['name'] as String?)?.trim();
    final fallback = profileName == null || profileName.isEmpty
        ? 'Pemilik'
        : profileName;
    String? recorded;
    await _writeBill(bill, (tx, existing) {
      final ref = _db.collection('payments').doc(bill.id);
      if (paid == null) {
        if (bill.index == 0) {
          throw const DataConflict(
            'Tanggal pembayaran pertama harus tetap tersedia.',
          );
        }
        tx.delete(ref);
        return;
      }
      // The first recorder stays on the record when a payment is corrected.
      final ownerName = existing?['ownerName'] as String? ?? fallback;
      final ownerId = existing?['ownerId'] as String? ?? uid;
      recorded = ownerName;
      tx.set(ref, {
        'residentId': bill.resident.id,
        'period': bill.index,
        'paid': dayKey(paid),
        'ownerId': ownerId,
        'ownerName': ownerName,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    return recorded;
  }

  @override
  Stream<List<Message>> messages() => _db
      .collection('messages')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.docs.map((doc) => Message.fromMap(doc.data())).toList(),
      );

  @override
  Stream<List<Message>> messagesFor(String residentId) => _db
      .collection('messages')
      .where('recipients', arrayContains: residentId)
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.docs.map((doc) => Message.fromMap(doc.data())).toList()
              ..sort((a, b) => b.date.compareTo(a.date)),
      );

  @override
  Future<void> remind(Bill bill) => _writeBill(bill, (tx, _) {
    if (bill.paid != null) throw const DataConflict('Pembayaran sudah lunas.');
    final person = bill.resident;
    tx.set(_db.collection('messages').doc('${bill.id}_${dayKey(today())}'), {
      'billId': bill.id,
      'recipients': [person.id],
      'title': 'Pengingat Pembayaran',
      'body': reminderBody(bill),
      'recipientName': person.name,
      'createdAt': FieldValue.serverTimestamp(),
    });
  });

  @override
  Future<void> publish(String title, String body, List<Resident> recipients) =>
      _db.collection('messages').doc().set({
        'title': title,
        'body': body,
        'createdAt': FieldValue.serverTimestamp(),
        'recipients': recipients.map((r) => r.id!).toList(),
      });
}

String errorText(Object error) => switch (error) {
  DataConflict() => error.message,
  FirebaseException(
    code: 'invalid-credential' ||
        'invalid-login-credentials' ||
        'wrong-password' ||
        'user-not-found' ||
        'invalid-email',
  ) =>
    'Email atau kata sandi salah.',
  FirebaseException(code: 'too-many-requests') =>
    'Terlalu banyak percobaan. Coba lagi nanti.',
  FirebaseException(code: 'email-already-in-use') =>
    'Email sudah digunakan akun lain. Gunakan email berbeda.',
  FirebaseException(code: 'weak-password') => 'Kata sandi minimal 6 karakter.',
  FirebaseException(code: 'permission-denied' || 'user-disabled') =>
    'Akun ini tidak memiliki akses.',
  FirebaseException(code: 'network-request-failed' || 'unavailable') =>
    'Tidak terhubung. Pastikan emulator Firebase aktif.',
  _ => 'Permintaan gagal. Silakan coba lagi.',
};
