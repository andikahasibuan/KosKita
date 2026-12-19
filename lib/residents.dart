import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'data.dart';
import 'password.dart';
import 'ui.dart';

class ResidentsPage extends StatefulWidget {
  const ResidentsPage(this.repo, this.data, this.ledger, {super.key});
  final KosRepository repo;
  final List<Resident> data;
  final Ledger ledger;

  @override
  State<ResidentsPage> createState() => _ResidentsPageState();
}

class _ResidentsPageState extends State<ResidentsPage> {
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> edit([Resident? resident]) async {
    final message = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => ResidentForm(
          widget.repo,
          resident,
          firstPayment: resident == null
              ? null
              : widget.ledger.bill(resident, 0).first,
        ),
      ),
    );
    if (message != null && mounted) {
      setState(search.clear);
      feedbackBar(context, message);
    }
  }

  Future<void> remove(Resident resident) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.all(32),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: const CircleAvatar(
          backgroundColor: Color(0xFFFEE2E2),
          radius: 26,
          child: Icon(Icons.delete_outline, color: danger),
        ),
        title: const Text(
          'Hapus Data Penghuni?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        content: Text(
          '${resident.name} (${resident.roomLabel}) akan dikeluarkan dari daftar aktif. Riwayat pembayaran tetap tersimpan.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: muted, fontSize: 13),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: danger),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Hapus'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await widget.repo.archive(resident);
      if (mounted) feedbackBar(context, 'Penghuni dihapus dari daftar aktif');
    } catch (e) {
      if (mounted) feedbackBar(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = widget.data.where((r) => r.matches(search.text)).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Data Penghuni', style: heading),
                    Text('${widget.data.length} penghuni aktif', style: label),
                  ],
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: () => edit(),
                child: const Text(
                  '+ Tambah Penghuni',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: search,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search, size: 20),
              hintText: 'Cari nama atau nomor kamar',
              suffixIcon: IconButton(
                icon: const Icon(Icons.inventory_2_outlined, size: 19),
                tooltip: 'Arsip penghuni',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => _Archive(
                      widget.repo.residents(active: false),
                      widget.ledger,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: results.isEmpty
                ? widget.data.isEmpty
                      ? const Notice(
                          Icons.people_outline,
                          'Belum ada penghuni',
                          'Pilih + Tambah Penghuni untuk memulai.',
                        )
                      : const Notice(
                          Icons.search_off,
                          'Penghuni tidak ditemukan',
                          'Periksa nama atau nomor kamar.',
                        )
                : ListView.separated(
                    itemCount: results.length,
                    padding: const EdgeInsets.only(bottom: 16),
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => ResidentCard(
                      results[i],
                      onEdit: () => edit(results[i]),
                      onRemove: () => remove(results[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Archive extends StatelessWidget {
  const _Archive(this.residents, this.ledger);
  final Stream<List<Resident>> residents;
  final Ledger ledger;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Arsip penghuni'),
      backgroundColor: background,
    ),
    body: StreamBuilder<List<Resident>>(
      stream: residents,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Notice(
            Icons.error_outline,
            'Arsip gagal dimuat',
            errorText(snapshot.error!),
          );
        }
        final data = snapshot.data;
        if (data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (data.isEmpty) {
          return const Notice(
            Icons.inventory_2_outlined,
            'Arsip kosong',
            'Penghuni yang keluar akan muncul di sini.',
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final p in data)
              Card(
                child: ExpansionTile(
                  leading: Initials(p.name),
                  title: Text(p.name, style: bold),
                  subtitle: Text(
                    '${p.roomLabel} · Mulai ${shortDate(p.start)}',
                    style: label,
                  ),
                  children: [
                    if (ledger.bill(p, 0).first == null)
                      const ListTile(title: Text('Belum ada pembayaran.')),
                    for (final bill in ledger.history(p))
                      ListTile(
                        title: Text(bill.range),
                        subtitle: Text('Dibayar ${shortDate(bill.paid!)}'),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    ),
  );
}

class ResidentCard extends StatelessWidget {
  const ResidentCard(this.resident, {super.key, this.onEdit, this.onRemove});
  final Resident resident;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  Widget detail(IconData icon, String text) => Row(
    children: [
      Icon(icon, size: 14, color: subtle),
      const SizedBox(width: 4),
      Expanded(child: Text(text, style: label)),
    ],
  );

  @override
  Widget build(BuildContext context) => Panel(
    child: Row(
      children: [
        Initials(resident.name),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(resident.name, style: bold),
              const SizedBox(height: 3),
              detail(Icons.meeting_room_outlined, resident.roomLabel),
              const SizedBox(height: 3),
              detail(
                Icons.calendar_today_outlined,
                'Mulai ${DateFormat('d MMM yyyy', 'id').format(resident.start)}',
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: pale,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'Aktif',
                style: TextStyle(
                  color: blue,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (onEdit != null) ...[
              const SizedBox(height: 5),
              Row(
                children: [
                  IconButton.filledTonal(
                    tooltip: 'Edit ${resident.name}',
                    onPressed: onEdit,
                    style: IconButton.styleFrom(
                      backgroundColor: pale,
                      foregroundColor: blue,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 17),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Hapus ${resident.name}',
                    onPressed: onRemove,
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFFEE2E2),
                      foregroundColor: danger,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.delete_outline, size: 17),
                  ),
                ],
              ),
            ],
          ],
        ),
      ],
    ),
  );
}

class ResidentForm extends StatefulWidget {
  const ResidentForm(this.repo, this.resident, {super.key, this.firstPayment});
  final DateTime? firstPayment;
  final KosRepository repo;
  final Resident? resident;

  @override
  State<ResidentForm> createState() => _ResidentFormState();
}

class _ResidentFormState extends State<ResidentForm> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.resident?.name);
  late final email = TextEditingController(text: widget.resident?.email);
  late final phone = TextEditingController(text: widget.resident?.phone);
  final password = TextEditingController();
  final confirm = TextEditingController();
  late int? room = widget.resident?.room;
  late DateTime? start = widget.resident?.start;
  bool hidden = true;
  bool busy = false;

  bool get needsAccount => widget.resident?.userId == null;
  bool get emailChanged =>
      !needsAccount &&
      email.text.trim().toLowerCase() != widget.resident!.email.toLowerCase();

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    phone.dispose();
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  String? _initialPasswordError(String? value) {
    if ((value ?? '').isEmpty) return 'Kata sandi awal wajib diisi.';
    if (value!.length < 6) return 'Kata sandi minimal 6 karakter.';
    return null;
  }

  String? _confirmPasswordError(String? value) {
    if ((value ?? '').isEmpty) return 'Ulangi kata sandi awal.';
    if (value != password.text) return 'Konfirmasi kata sandi tidak sama.';
    return null;
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    final resident = Resident(
      id: widget.resident?.id,
      userId: widget.resident?.userId,
      name: name.text.trim(),
      email: email.text.trim().toLowerCase(),
      phone: phone.text.trim(),
      room: room!,
      start: start!,
      active: widget.resident?.active ?? true,
    );
    final changeLoginEmail = emailChanged;
    setState(() => busy = true);
    try {
      if (needsAccount) {
        await widget.repo.addResident(resident, password.text);
      } else if (changeLoginEmail) {
        await widget.repo.changeResidentEmail(resident, password.text);
      } else {
        await widget.repo.save(resident);
      }
      if (mounted) {
        final message = switch ((
          widget.resident,
          needsAccount,
          changeLoginEmail,
        )) {
          (null, _, _) => 'Penghuni dan akun login berhasil dibuat',
          (_, true, _) => 'Data penghuni dan akun login berhasil disimpan',
          (_, _, true) => 'Data penghuni dan email login berhasil diperbarui',
          _ => 'Data penghuni berhasil disimpan',
        };
        Navigator.pop(context, message);
      }
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        feedbackBar(
          context,
          changeLoginEmail
              ? passwordErrorText(
                  e,
                  wrongPassword: 'Kata sandi penghuni saat ini salah.',
                )
              : errorText(e),
          error: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      body: SafeArea(
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: [
              Row(
                children: [
                  IconButton.filledTonal(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: ink,
                      side: const BorderSide(color: line),
                    ),
                    onPressed: busy ? null : () => Navigator.pop(context),
                    tooltip: 'Kembali',
                    icon: const Icon(Icons.chevron_left),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.resident == null
                          ? 'Tambah Penghuni'
                          : 'Edit Penghuni',
                      style: heading.copyWith(fontSize: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Field('Nama Lengkap', name, limit: 80, hint: 'Nama penghuni'),
              const SizedBox(height: 12),
              Field(
                'Email',
                email,
                type: TextInputType.emailAddress,
                validator: emailError,
                limit: 254,
                hint: 'nama@email.com',
                enabled: !busy,
                onChanged: needsAccount ? null : (_) => setState(() {}),
              ),
              if (!needsAccount)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'Mengubah email login memerlukan kata sandi penghuni saat ini.',
                    style: label,
                  ),
                ),
              const SizedBox(height: 12),
              Field(
                'Nomor Telepon',
                phone,
                type: TextInputType.phone,
                validator: phoneError,
                limit: 24,
                hint: '08xx-xxxx-xxxx',
              ),
              if (emailChanged) ...[
                const SizedBox(height: 12),
                Field(
                  'Kata Sandi Penghuni Saat Ini',
                  password,
                  icon: Icons.lock_outline,
                  hide: hidden,
                  enabled: !busy,
                  suffix: IconButton(
                    tooltip: hidden
                        ? 'Tampilkan kata sandi'
                        : 'Sembunyikan kata sandi',
                    onPressed: () => setState(() => hidden = !hidden),
                    icon: Icon(
                      hidden
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                    ),
                  ),
                  validator: (value) => (value ?? '').isEmpty
                      ? 'Kata sandi penghuni saat ini wajib diisi.'
                      : null,
                ),
              ],
              if (needsAccount) ...[
                const SizedBox(height: 16),
                const Text('Akun Login Penghuni', style: bold),
                const SizedBox(height: 3),
                const Text(
                  'Penghuni memakai email dan kata sandi awal ini untuk masuk pertama kali.',
                  style: label,
                ),
                const SizedBox(height: 10),
                Field(
                  'Kata Sandi Awal',
                  password,
                  icon: Icons.lock_outline,
                  hide: hidden,
                  hint: 'Minimal 6 karakter',
                  validator: _initialPasswordError,
                  suffix: IconButton(
                    tooltip: hidden
                        ? 'Tampilkan kata sandi'
                        : 'Sembunyikan kata sandi',
                    onPressed: () => setState(() => hidden = !hidden),
                    icon: Icon(
                      hidden
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Field(
                  'Ulangi Kata Sandi Awal',
                  confirm,
                  icon: Icons.lock_outline,
                  hide: hidden,
                  hint: 'Ketik ulang kata sandi awal',
                  validator: _confirmPasswordError,
                ),
              ],
              const SizedBox(height: 12),
              const Text('Nomor Kamar', style: label),
              const SizedBox(height: 6),
              DropdownButtonFormField<int>(
                initialValue: room,
                hint: const Text('Pilih kamar'),
                icon: const Icon(Icons.keyboard_arrow_down, color: subtle),
                style: const TextStyle(
                  color: ink,
                  fontFamily: 'Inter',
                  fontSize: 14,
                ),
                items: [
                  for (int i = 1; i <= roomCount; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text('Kamar ${i.toString().padLeft(2, '0')}'),
                    ),
                ],
                onChanged: (v) => room = v,
                validator: (v) => v == null ? 'Pilih nomor kamar.' : null,
              ),
              const SizedBox(height: 12),
              const Text('Tanggal Mulai Sewa', style: label),
              const SizedBox(height: 6),
              FormField<DateTime>(
                initialValue: start,
                validator: (v) =>
                    v == null ? 'Pilih tanggal mulai sewa.' : null,
                builder: (field) => InkWell(
                  onTap: () async {
                    FocusScope.of(context).unfocus();
                    final date = await showDatePicker(
                      context: context,
                      initialDate: start ?? DateTime.now(),
                      firstDate: DateTime(1900),
                      lastDate: widget.firstPayment ?? DateTime.now(),
                    );
                    if (date != null && mounted) {
                      start = date;
                      field.didChange(date);
                    }
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      errorText: field.errorText,
                      prefixIcon: const Icon(
                        Icons.calendar_today_outlined,
                        size: 18,
                      ),
                    ),
                    child: Text(
                      start == null
                          ? 'Pilih tanggal'
                          : DateFormat('d MMMM yyyy', 'id').format(start!),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : () => Navigator.pop(context),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: busy ? null : save,
                  child: Text(
                    busy
                        ? 'Menyimpan…'
                        : widget.resident == null
                        ? 'Simpan'
                        : 'Simpan Perubahan',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
