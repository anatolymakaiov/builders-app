import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../web_app/services/web_chat_media_service.dart';

/// Employment conversations have their own membership and storage rules.
/// Never write an original private attachment reference into another chat.
class ServiceForwardTargets {
  ServiceForwardTargets(this.uid);
  final String uid;
  final _db = FirebaseFirestore.instance;
  late final targets = _load();
  void _guard() {
    if (FirebaseAuth.instance.currentUser?.uid != uid)
      throw StateError('Session changed');
  }

  static List<String> members(Map row) => <String>{
    for (final key in ['participants', 'participantIds', 'members', 'userIds'])
      ...(row[key] as List? ?? const []).whereType<String>(),
    for (final key in ['workerId', 'employerId'])
      if (row[key] is String) row[key] as String,
  }.where((v) => v.isNotEmpty).toList();

  Future<List<(String, String)>> _load() async {
    _guard();
    if ((await _db
                .doc('users/$uid')
                .get(const GetOptions(source: Source.server)))
            .data()?['role'] ==
        'service_provider')
      return [];
    final unique = <(String, String)>[];
    final seen = <String>{};
    final pages = await Future.wait([
      for (final field in ['participants', 'participantIds'])
        _db
            .collection('chats')
            .where(field, arrayContains: uid)
            .limit(30)
            .get(const GetOptions(source: Source.server)),
    ]);
    _guard();
    for (final doc in pages.expand((page) => page.docs)) {
      final row = doc.data();
      if (!seen.add(doc.id) || !_available(row)) continue;
      final title = [
        row['teamName'],
        row['companyName'],
        row['employerName'],
        row['workerName'],
        row['name'],
        row['jobTitle'],
      ].whereType<String>().where((v) => v.trim().isNotEmpty).firstOrNull;
      if (title != null) unique.add((doc.id, title));
    }
    return unique;
  }

  bool _available(Map row) =>
      members(row).contains(uid) &&
      members(row).any((id) => id != uid) &&
      row['blocked'] != true &&
      row['deleted'] != true &&
      row['closed'] != true &&
      (row['blockedBy'] is! List || (row['blockedBy'] as List).isEmpty) &&
      !(row['deletedFor'] as List? ?? const []).contains(uid);

  Future<void> deliver(
    String id,
    String caption,
    List<WebPendingChatAttachment> files,
  ) async {
    _guard();
    if (!(await targets).any((row) => row.$1 == id))
      throw StateError('Not a recipient');
    final ref = _db.collection('chats').doc(id);
    final before = (await ref.get(const GetOptions(source: Source.server)))
        .data();
    if (before == null || !_available(before))
      throw StateError('No active chat');
    final msg = ref.collection('messages').doc();
    _guard();
    final media = files.isEmpty
        ? <WebChatAttachment>[]
        : await WebChatMediaService().uploadAttachments(
            chatId: id,
            messageId: msg.id,
            senderId: uid,
            attachments: files,
          );
    final text = caption.trim();
    final type = media.isEmpty
        ? 'text'
        : media.length == 1 && media.first.type == 'image'
        ? 'image'
        : 'attachments';
    if (text.isEmpty && media.isEmpty) throw StateError('Missing message');
    _guard();
    await _db.runTransaction((tx) async {
      final row = (await tx.get(ref)).data();
      _guard();
      if (row == null ||
          !_available(row) ||
          !members(before).toSet().containsAll(members(row)))
        throw StateError('Recipient changed');
      final timestamp = FieldValue.serverTimestamp();
      final worker = row['workerId'] == uid;
      tx.set(msg, {
        'senderId': uid,
        'senderRole': worker ? 'worker' : 'employer',
        'chatId': ref.id,
        'messageId': msg.id,
        'forwarded': true,
        'type': type,
        'text': text,
        'createdAt': timestamp,
        'readBy': [uid],
        if (media.isNotEmpty) ...{
          'attachments': media.map((f) => f.toMap()).toList(),
          'mediaUrl': media.first.url,
          'fileName': media.first.fileName,
          if (type == 'image') 'imageUrl': media.first.url,
        },
      });
      tx.update(ref, {
        'lastMessage': text.isNotEmpty ? text : webChatAttachmentPreview(media),
        'lastMessageType': type,
        'updatedAt': timestamp,
        'unreadFor': FieldValue.arrayUnion(
          members(row).where((v) => v != uid).toList(),
        ),
        if (row['workerId'] != null && row['employerId'] != null)
          (worker ? 'unreadCount_employer' : 'unreadCount_worker'):
              FieldValue.increment(1),
      });
    });
  }
}
