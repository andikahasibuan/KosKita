import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'data.dart';
import 'resident_ui.dart';
import 'ui.dart';

Future<void> openMessageDetail(BuildContext context, Message message) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ResidentMessageDetail(message)),
    );

class ResidentAnnouncements extends StatefulWidget {
  const ResidentAnnouncements(this.repository, this.residentId, {super.key});

  final KosRepository repository;
  final String residentId;

  @override
  State<ResidentAnnouncements> createState() => _ResidentAnnouncementsState();
}

class _ResidentAnnouncementsState extends State<ResidentAnnouncements> {
  late final Stream<List<Message>> messages = widget.repository.messagesFor(
    widget.residentId,
  );

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Message>>(
    stream: messages,
    builder: (context, snapshot) {
      final List<Widget> body;
      if (snapshot.hasError) {
        body = [
          ResidentErrorPanel(snapshot.error!, title: 'Pengumuman gagal dimuat'),
        ];
      } else if (snapshot.connectionState == ConnectionState.waiting &&
          !snapshot.hasData) {
        body = const [ResidentLoadingPanel('Memuat pengumuman…')];
      } else {
        final posts = snapshot.data ?? const <Message>[];
        if (posts.isEmpty) {
          body = const [
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Belum ada pengumuman', style: bold),
                  SizedBox(height: 4),
                  Text(
                    'Pengingat dan pengumuman dari pemilik akan muncul di sini.',
                    style: label,
                  ),
                ],
              ),
            ),
          ];
        } else {
          body = [
            for (final (index, message) in posts.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _AnnouncementCard(message, isNew: index == 0),
              ),
          ];
        }
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          const Text('Pengumuman', style: residentTitle),
          const SizedBox(height: 2),
          Text(
            'Informasi dari pemilik kos',
            style: label.copyWith(fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          ...body,
        ],
      );
    },
  );
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard(this.message, {required this.isNew});
  final Message message;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final preview = message.body.replaceAll(RegExp(r'\s+'), ' ').trim();
    return ResidentCard(
      border: isNew ? Border.all(color: blue, width: 1.2) : null,
      onTap: () => openMessageDetail(context, message),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Text(
                    messageDisplayTitle(message),
                    style: bold.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (isNew)
                Container(
                  margin: const EdgeInsets.only(left: 8, top: 1),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: blue,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Baru',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right, size: 20, color: subtle),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 12,
                color: subtle,
              ),
              const SizedBox(width: 6),
              Text(
                DateFormat('d MMM yyyy', 'id').format(message.date),
                style: residentSubtle,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            preview,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, color: slate, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class ResidentMessageDetail extends StatelessWidget {
  const ResidentMessageDetail(this.message, {super.key});
  final Message message;

  @override
  Widget build(BuildContext context) {
    final reminder = message.billId != null;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Row(
              children: [
                const ResidentBackButton(),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    reminder ? 'Detail Pengingat' : 'Detail Pengumuman',
                    style: residentTitle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Panel(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 21,
                        backgroundColor: reminder ? paleOrange : pale,
                        child: Icon(
                          reminder
                              ? Icons.notifications_none
                              : Icons.campaign_outlined,
                          color: reminder ? orange : blue,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pemilik Kos',
                              style: bold.copyWith(fontSize: 14),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'Pemilik Kos Alin Biru',
                              style: label.copyWith(fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    messageDisplayTitle(message),
                    style: const TextStyle(
                      color: ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 14,
                        color: subtle,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Dipublikasikan ${DateFormat('d MMMM yyyy', 'id').format(message.date)}',
                          style: label,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 26, color: line),
                  Text(
                    message.body,
                    style: residentBody.copyWith(fontSize: 13.5, height: 1.65),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
