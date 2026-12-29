import 'dart:async';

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

  // Match the legacy membership fields recognized by Firestore and Storage.
  static List<String> members(Map row) => <String>{
    for (final key in ['participants', 'participantIds', 'members', 'userIds'])
      if (row[key] is List)
        ...(row[key] as List).whereType<String>()
      else if (row[key] is Map)
        ...(row[key] as Map).keys.whereType<String>(),
    for (final key in [
      'workerId',
      'employerId',
      'senderId',
      'receiverId',
      'targetProfileId',
    ])
      if (row[key] is String) row[key] as String,
  }.where((v) => v.isNotEmpty).toList();

  Future<List<(String, String)>> _load() async {
    _guard();
    final profile = await _db
        .doc('users/$uid')
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 10));
    _guard();
    if (profile.data()?['role'] == 'service_provider') {
      return [];
    }
    final unique = <(String, String)>[];
    final seen = <String>{};
    final chats = _db.collection('chats');
    final docs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
    int errors = 0;
    const fields = [
      'participants',
      'participantIds',
      'members',
      'userIds',
      'workerId',
      'employerId',
      'senderId',
      'receiverId',
      'targetProfileId',
    ];
    await Future.wait([
      for (final field in fields)
        () async {
          try {
            final array = [
              'participants',
              'participantIds',
              'members',
              'userIds',
            ].contains(field);
            final query = array
                ? chats.where(field, arrayContains: uid)
                : chats.where(field, isEqualTo: uid);
            final result = await query
                .get(const GetOptions(source: Source.server))
                .timeout(const Duration(seconds: 10));
            docs.addAll(result.docs);
          } on FirebaseException {
            errors++;
          } on TimeoutException {
            errors++;
          }
        }(),
    ]);
    _guard();
    if (errors == fields.length && docs.isEmpty) {
      throw StateError('Chat lookup failed');
    }
    for (final doc in docs) {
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
      final peer = members(row).where((id) => id != uid).first;
      final label = title ?? peer;
      unique.add((doc.id, label));
    }
    unique.sort((a, b) => a.$2.toLowerCase().compareTo(b.$2.toLowerCase()));
    return unique;
  }

  bool _available(Map row) => available(row, uid);
  static bool available(Map row, String uid) =>
      row['canSendMessages'] != false &&
      row['active'] != false &&
      row['chatStatus'] != 'inactive' &&
      members(row).contains(uid) &&
      members(row).any((id) => id != uid) &&
      row['blocked'] != true &&
      row['deleted'] != true &&
      row['closed'] != true &&
      (row['blockedBy'] is! List || (row['blockedBy'] as List).isEmpty) &&
      !excluded(row['deletedFor'], uid) &&
      !excluded(row['hiddenFor'], uid);
  static bool excluded(dynamic list, String uid) =>
      list is List && list.contains(uid);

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
