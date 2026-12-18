import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../web_app/services/web_chat_media_service.dart';

typedef ServiceConversationDoc = QueryDocumentSnapshot<Map<String, dynamic>>;

class ServiceConversationRepository {
  ServiceConversationRepository(this.uid);

  final String uid;
  static const maxBytes = 8 * 1024 * 1024;
  static const messagePageSize = 30;
  static final validId = RegExp(r'^[a-f0-9]{64}$');

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _inbox => _db
      .collection('service_conversation_inbox')
      .doc(uid)
      .collection('threads');

  DocumentReference<Map<String, dynamic>> _thread(String id) =>
      _db.collection('service_conversations').doc(id);

  void _checkAccount() {
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('Service conversation account changed.');
    }
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> inbox(
    int limit, {
    String query = '',
  }) {
    final scoped = query.isEmpty
        ? _inbox
        : _inbox.where('searchTerms', arrayContains: query);
    return scoped
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .snapshots(includeMetadataChanges: true);
  }

  Query<Map<String, dynamic>> unread() =>
      _inbox.where('unread', isGreaterThan: 0);

  static Future<int> unreadCount(FirebaseFirestore db, String uid) async {
    try {
      return (await db
                  .collection('service_conversation_inbox')
                  .doc(uid)
                  .collection('threads')
                  .where('unread', isGreaterThan: 0)
                  .count()
                  .get())
              .count ??
          0;
    } catch (_) {
      // Older deployments do not yet have the Services collection rules.
      return 0;
    }
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> preview(String id) =>
      _inbox.doc(id).snapshots(includeMetadataChanges: true);

  Future<String?> existingForProvider(String providerId) async {
    _checkAccount();
    final id = sha256
        .convert(utf8.encode(jsonEncode([providerId, uid])))
        .toString();
    final row = await _inbox
        .doc(id)
        .get(const GetOptions(source: Source.server));
    _checkAccount();
    return row.exists ? id : null;
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> thread(String id) =>
      _thread(id).snapshots(includeMetadataChanges: true);

  Query<Map<String, dynamic>> _messages(String id) =>
      _thread(id)
          .collection('messages')
          .orderBy('sentAt', descending: true)
          .orderBy(FieldPath.documentId, descending: true);

  Stream<QuerySnapshot<Map<String, dynamic>>> messages(String id) =>
      _messages(id)
          .limit(messagePageSize)
          .snapshots(includeMetadataChanges: true);

  Future<List<ServiceConversationDoc>> older(
    String id,
    ServiceConversationDoc before,
  ) async {
    _checkAccount();
    final rows = await _messages(id)
        .startAfterDocument(before)
        .limit(messagePageSize)
        .get(const GetOptions(source: Source.server));
    _checkAccount();
    return rows.docs;
  }

  Future<Map<String, dynamic>> _call(
    String name,
    Map<String, dynamic> data,
  ) async {
    _checkAccount();
    final result = await FirebaseFunctions.instance
        .httpsCallable(name)
        .call(data);
    _checkAccount();
    return Map<String, dynamic>.from(result.data as Map);
  }

  static String nonce() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Future<String> send({
    String? id,
    String? providerId,
    String? serviceId,
    required String text,
    required String nonce,
    List<WebPendingChatAttachment> attachments = const [],
  }) async =>
      (await _call('sendServiceConversationMessage', {
            if (id != null) 'conversationId': id,
            if (providerId != null) 'providerId': providerId,
            if (serviceId != null) 'serviceId': serviceId,
            'text': text,
            'nonce': nonce,
            if (attachments.isNotEmpty)
              'attachments': [
                for (final item in attachments)
                  {'name': item.fileName, 'base64': base64Encode(item.bytes)},
              ],
          }))['conversationId']
          as String;

  Future<void> manage(
    String id,
    String operation, {
    String? seenMessageId,
    String? reason,
  }) async {
    await _call('manageServiceConversation', {
      'conversationId': id,
      'operation': operation,
      if (seenMessageId != null) 'seenMessageId': seenMessageId,
      if (reason != null) 'reason': reason,
    });
  }

  Future<Uint8List> attachment(
    String id,
    String messageId,
    String attachmentId,
  ) async => base64Decode(
    (await _call('readServiceConversationAttachment', {
          'conversationId': id,
          'messageId': messageId,
          'attachmentId': attachmentId,
        }))['base64']
        as String,
  );

  Future<Uint8List?> avatar(String id) async {
    final result = await _call('readServiceConversationAvatar', {
      'conversationId': id,
    });
    final encoded = result['base64'];
    return encoded is String ? base64Decode(encoded) : null;
  }

  Stream<bool> ownsSession() =>
      FirebaseAuth.instance.authStateChanges().map((user) => user?.uid == uid);
}
