import '../services/service_conversation_repository.dart';
import '../services/service_forward_targets.dart';
import '../web_app/services/web_chat_media_service.dart'
    show WebPendingChatAttachment;
import '../l10n/mobile_strings.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:audioplayers/audioplayers.dart' hide Source;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:flutter/services.dart';

import 'dart:async';
import 'dart:io';

import 'image_gallery_viewer_screen.dart';
import '../models/chat_attachment_data.dart';
import '../models/chat_image_gallery.dart';
import '../services/chat_profile_navigation_service.dart';
import '../services/report_service.dart';
import '../services/chat_service.dart';
import '../services/moderation_hold_service.dart';
import '../services/notification_service.dart';
import '../services/web_chat_data_service.dart';
import '../theme/app_theme.dart';
import '../theme/stroyka_background.dart';
import '../widgets/app_cached_image.dart';
import '../widgets/mobile_chat_media_gallery.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;

  const ChatScreen({super.key, required this.chatId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final controller = TextEditingController();
  final scrollController = ScrollController();
  final picker = ImagePicker();
  final audioRecorder = AudioRecorder();
  Timer? typingTimer;

  String? workerId;
  String? employerId;
  List<String> chatMembers = [];
  bool _preloaded = false;
  bool _isTyping = false;
  bool _chatLoaded = false;
  bool isRecording = false;
  bool isUploadingMedia = false;
  final List<_PendingChatAttachment> pendingAttachments = [];
  final Set<String> _markedRead = {};
  _ReplyDraft? replyDraft;
  final _documentStreams =
      <String, Stream<DocumentSnapshot<Map<String, dynamic>>>>{};
  String? _messagesChatId;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _messagesStream;

  Stream<DocumentSnapshot<Map<String, dynamic>>> _watchDocument(String path) =>
      _documentStreams.putIfAbsent(
        path,
        () => FirebaseFirestore.instance.doc(path).snapshots(),
      );

  Stream<QuerySnapshot<Map<String, dynamic>>> _watchMessages() {
    if (_messagesChatId != widget.chatId) {
      _messagesChatId = widget.chatId;
      _messagesStream = FirebaseFirestore.instance
          .collection('chats')
          .doc(widget.chatId)
          .collection('messages')
          .orderBy('createdAt', descending: true)
          .snapshots();
    }
    return _messagesStream!;
  }

  @override
  void initState() {
    super.initState();
    NotificationService.setActiveChat(widget.chatId);
    initChat();
  }

  @override
  void dispose() {
    dismissKeyboard();
    NotificationService.setActiveChat(null);
    typingTimer?.cancel();
    updateTyping(false);
    audioRecorder.dispose();
    controller.dispose();
    scrollController.dispose();
    super.dispose();
  }

  void dismissKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  String chatAttachmentPreview(List<Map<String, dynamic>> attachments) {
    if (attachments.isEmpty) return "";
    if (attachments.length == 1) {
      final type = attachments.first["type"]?.toString();
      if (type == "image") return "Photo";
      if (type == "video") return "Video";
      return "File";
    }
    return "${attachments.length} attachments";
  }

  Future<void> initChat() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final chatDoc = await FirebaseFirestore.instance
        .collection("chats")
        .doc(widget.chatId)
        .get();

    final data = chatDoc.data();
    if (data == null) return;

    setChatData(data);
    await ensureRuleFriendlyParticipants(data, user.uid);

    final isWorker = user.uid == workerId;

    await FirebaseFirestore.instance.collection("chats").doc(widget.chatId).set(
      {
        if (isWorker) "unreadCount_worker": 0 else "unreadCount_employer": 0,
        "unreadFor": FieldValue.arrayRemove([user.uid]),
      },
      SetOptions(merge: true),
    );
  }

  void setChatData(Map<String, dynamic> data) {
    workerId = data["workerId"]?.toString();
    employerId = data["employerId"]?.toString();
    chatMembers = chatRecipientIds(data);
    _chatLoaded = true;
  }

  bool containsUserId(dynamic value, String uid) {
    if (value is List) {
      return value.map((item) => item.toString()).contains(uid);
    }
    if (value is Map) {
      return value.containsKey(uid) ||
          value.values.any((item) {
            if (item is String) return item == uid;
            if (item is Map) return item["userId"]?.toString() == uid;
            return false;
          });
    }
    return false;
  }

  Future<void> ensureRuleFriendlyParticipants(
    Map<String, dynamic> data,
    String uid,
  ) async {
    final participantIds = chatRecipientIds(data).toSet().toList();
    final isSenderParticipant = participantIds.contains(uid);
    debugPrint(
      "ATTACHMENT AUTH DEBUG "
      "authUid=$uid "
      "chatId=${widget.chatId} "
      "chatParticipantIds=$participantIds "
      "isSenderParticipant=$isSenderParticipant",
    );
    if (!isSenderParticipant || participantIds.isEmpty) return;

    final alreadyRuleFriendly =
        containsUserId(data["participantIds"], uid) &&
        containsUserId(data["participants"], uid);
    if (alreadyRuleFriendly) return;

    try {
      await FirebaseFirestore.instance
          .collection("chats")
          .doc(widget.chatId)
          .set({
            "participantIds": participantIds,
            "participants": participantIds,
            "members": participantIds,
          }, SetOptions(merge: true));
    } on FirebaseException catch (error) {
      debugPrint(
        "ATTACHMENT AUTH DEBUG participant backfill failed "
        "chatId=${widget.chatId} error=${error.code}",
      );
    }
  }

  Future<bool> ensureChatDataLoaded() async {
    if (_chatLoaded && chatMembers.isNotEmpty) return true;

    final chatDoc = await FirebaseFirestore.instance
        .collection("chats")
        .doc(widget.chatId)
        .get();
    final data = chatDoc.data();
    if (data == null) return false;

    setChatData(data);
    return chatMembers.isNotEmpty;
  }

  List<String> chatRecipientIds(Map<String, dynamic> data) {
    final ids = <String>{};

    void addIds(dynamic value) {
      if (value is List) {
        ids.addAll(
          value.map((item) {
            if (item is Map) return item["userId"]?.toString() ?? "";
            return item.toString();
          }),
        );
      } else if (value is Map) {
        ids.addAll(value.keys.map((key) => key.toString()));
        ids.addAll(
          value.values.map((item) {
            if (item is Map) return item["userId"]?.toString() ?? "";
            return item is String ? item : "";
          }),
        );
      }
    }

    addIds(data["members"]);
    addIds(data["participants"]);
    addIds(data["participantIds"]);
    addIds(data["userIds"]);

    final worker = data["workerId"]?.toString();
    final employer = data["employerId"]?.toString();
    final sender = data["senderId"]?.toString();
    final receiver = data["receiverId"]?.toString();
    final target = data["targetProfileId"]?.toString();
    if (worker != null && worker.isNotEmpty) ids.add(worker);
    if (employer != null && employer.isNotEmpty) ids.add(employer);
    if (sender != null && sender.isNotEmpty) ids.add(sender);
    if (receiver != null && receiver.isNotEmpty) ids.add(receiver);
    if (target != null && target.isNotEmpty) ids.add(target);

    return ids.where((id) => id.isNotEmpty).toList();
  }

  String? otherParticipantId(Map<String, dynamic> data, String uid) {
    final targetProfileId = data["targetProfileId"]?.toString();
    if (targetProfileId != null &&
        targetProfileId.isNotEmpty &&
        targetProfileId != uid) {
      return targetProfileId;
    }

    for (final key in const ["participantIds", "participants", "members"]) {
      final value = data[key];
      if (value is! List) continue;
      for (final item in value) {
        final id = item.toString();
        if (id.isNotEmpty && id != uid) return id;
      }
    }

    return null;
  }

  List<String> unreadRecipients(String senderId) {
    final recipients = chatMembers
        .where((id) => id.isNotEmpty && id != senderId)
        .toSet()
        .toList();
    return recipients;
  }

  bool isChatInactive(Map<String, dynamic> data) {
    return data["active"] == false ||
        data["canSendMessages"] == false ||
        data["chatStatus"]?.toString() == "inactive";
  }

  String inactiveChatMessage(Map<String, dynamic> data) {
    final role = data["participantDeletedRole"]?.toString();
    if (role == "employer") {
      return "Conversation inactive. This employer has deleted their profile.";
    }
    return "Conversation inactive. This user has deleted their profile.";
  }

  void preloadImages(List<QueryDocumentSnapshot> messages) {
    if (_preloaded) return;

    int count = 0;

    for (var doc in messages) {
      if (count >= 10) break;

      final data = doc.data() as Map<String, dynamic>;

      if (data["type"] == "image" && data["imageUrl"] != null) {
        precacheAppRemoteImage(context, data["imageUrl"].toString());
        count++;
      }
    }

    _preloaded = true;
  }

  void markUnreadMessagesRead(
    List<QueryDocumentSnapshot> messages,
    String uid,
  ) {
    final unread = messages.where((doc) {
      if (_markedRead.contains(doc.id)) return false;
      final data = doc.data() as Map<String, dynamic>;
      final readBy = List<String>.from(data["readBy"] ?? []);
      return !readBy.contains(uid);
    }).toList();

    if (unread.isEmpty) return;

    for (final doc in unread) {
      _markedRead.add(doc.id);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final batch = FirebaseFirestore.instance.batch();
        for (final doc in unread) {
          batch.update(doc.reference, {
            "readBy": FieldValue.arrayUnion([uid]),
          });
        }
        await batch.commit();
      } on FirebaseException catch (error) {
        debugPrint("Mark messages read failed: ${error.code}");
      }
    });
  }

  String messagePreview(Map<String, dynamic> data) {
    if (data["deletedForEveryone"] == true) return "Message deleted";

    final attachments = attachmentsFromMessage(data);
    if (attachments.isNotEmpty) {
      final text = data["text"]?.toString().trim() ?? "";
      if (text.isNotEmpty) return text;
      return chatAttachmentPreview(attachments);
    }

    final type = data["type"]?.toString() ?? "text";
    switch (type) {
      case "image":
        return "Photo";
      case "video":
        return "Video";
      case "audio":
        return "Voice message";
      default:
        return data["text"]?.toString() ?? "";
    }
  }

  String senderNameForMessage(Map<String, dynamic> data, String uid) {
    if (data["senderId"]?.toString() == uid) return "You";
    final senderName = data["senderName"]?.toString().trim();
    if (senderName != null && senderName.isNotEmpty) return senderName;
    final role = data["senderRole"]?.toString();
    if (role == "employer") return "Employer";
    if (role == "worker") return "Worker";
    return "User";
  }

  String attachmentCopyText(List<Map<String, dynamic>> attachments) {
    final names = attachments
        .map((item) => item["fileName"]?.toString().trim() ?? "")
        .where((name) => name.isNotEmpty)
        .toList();
    return names.join("\n");
  }

  _ReplyDraft replyDraftFromMessage({
    required QueryDocumentSnapshot message,
    required Map<String, dynamic> data,
    required String uid,
  }) {
    final attachments = attachmentsFromMessage(data);
    final textPreview = messagePreview(data).trim();
    return _ReplyDraft(
      messageId: message.id,
      chatId: widget.chatId,
      senderId: data["senderId"]?.toString() ?? "",
      senderName: senderNameForMessage(data, uid),
      textPreview: textPreview.length > 90
          ? "${textPreview.substring(0, 90).trim()}..."
          : textPreview,
      attachmentPreview: attachments.isEmpty
          ? null
          : chatAttachmentPreview(attachments),
    );
  }

  Map<String, dynamic> replyMetadata(_ReplyDraft draft) {
    return {
      "replyToMessageId": draft.messageId,
      "replyToChatId": draft.chatId,
      "replyToSenderId": draft.senderId,
      "replyToSenderName": draft.senderName,
      "replyToTextPreview": draft.textPreview,
      if (draft.attachmentPreview != null)
        "replyToAttachmentPreview": draft.attachmentPreview,
    };
  }

  List<Map<String, dynamic>> attachmentsFromMessage(Map<String, dynamic> data) {
    return chatAttachmentsFromMessage(data);
  }

  Future<void> refreshChatLastMessage() async {
    final latest = await FirebaseFirestore.instance
        .collection("chats")
        .doc(widget.chatId)
        .collection("messages")
        .orderBy("createdAt", descending: true)
        .limit(20)
        .get();

    QueryDocumentSnapshot<Map<String, dynamic>>? latestVisible;
    for (final doc in latest.docs) {
      final data = doc.data();
      if (data["deletedForEveryone"] == true) continue;
      latestVisible = doc;
      break;
    }

    await FirebaseFirestore.instance.collection("chats").doc(widget.chatId).set(
      {
        "lastMessage": latestVisible == null
            ? ""
            : messagePreview(latestVisible.data()),
        "lastMessageType": latestVisible == null
            ? "text"
            : latestVisible.data()["type"] ?? "text",
      },
      SetOptions(merge: true),
    );
  }

  Future<bool> isLatestGlobalMessage(String messageId) async {
    final latest = await FirebaseFirestore.instance
        .collection("chats")
        .doc(widget.chatId)
        .collection("messages")
        .orderBy("createdAt", descending: true)
        .limit(20)
        .get();

    for (final doc in latest.docs) {
      final data = doc.data();
      if (data["deletedForEveryone"] == true) continue;
      return doc.id == messageId;
    }

    return false;
  }

  Future<void> editTextMessage(
    QueryDocumentSnapshot message,
    Map<String, dynamic> data,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final type = data["type"]?.toString() ?? "text";
    final isSender = data["senderId"]?.toString() == user.uid;
    final deletedForEveryone = data["deletedForEveryone"] == true;
    if (!isSender || type != "text" || deletedForEveryone) return;

    final currentText = data["text"]?.toString() ?? "";
    if (currentText.trim().isEmpty) return;

    final editController = TextEditingController(text: currentText);

    final editedText = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(mobileStrings(dialogContext).editMessage),
          content: TextField(
            controller: editController,
            autofocus: true,
            minLines: 1,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: mobileStrings(dialogContext).message,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(null),
              child: Text(mobileStrings(dialogContext).cancel),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(editController.text),
              child: Text(mobileStrings(dialogContext).save),
            ),
          ],
        );
      },
    );

    editController.dispose();

    final text = editedText?.trim() ?? "";
    if (!mounted || editedText == null) return;
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).emptyMessage)),
      );
      return;
    }
    if (text == currentText) return;

    final latestMessage = await message.reference.get();
    final latestData = latestMessage.data() as Map<String, dynamic>?;
    if (latestData == null ||
        latestData["senderId"]?.toString() != user.uid ||
        (latestData["type"]?.toString() ?? "text") != "text" ||
        latestData["deletedForEveryone"] == true) {
      return;
    }

    await message.reference.update({
      "text": text,
      "editedAt": FieldValue.serverTimestamp(),
    });

    if (await isLatestGlobalMessage(message.id)) {
      await FirebaseFirestore.instance
          .collection("chats")
          .doc(widget.chatId)
          .set({
            "lastMessage": text,
            "lastMessageType": "text",
          }, SetOptions(merge: true));
    }
  }

  Future<void> deleteMessageForMe(String messageId, String uid) async {
    await FirebaseFirestore.instance
        .collection("chats")
        .doc(widget.chatId)
        .collection("messages")
        .doc(messageId)
        .set({
          "hiddenFor": FieldValue.arrayUnion([uid]),
        }, SetOptions(merge: true));
  }

  Future<void> deleteMessageForEveryone(
    QueryDocumentSnapshot message,
    String uid,
  ) async {
    await message.reference.set({
      "deletedForEveryone": true,
      "deletedAt": FieldValue.serverTimestamp(),
      "deletedBy": uid,
      "editedAt": FieldValue.delete(),
    }, SetOptions(merge: true));

    await refreshChatLastMessage();
  }

  Future<void> copyMessageText(Map<String, dynamic> data) async {
    final text = data["text"]?.toString().trim() ?? "";
    final copyText = text.isNotEmpty
        ? text
        : attachmentCopyText(attachmentsFromMessage(data));
    if (!mounted) return;
    if (copyText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).nothingToCopy)),
      );
      return;
    }

    await Clipboard.setData(ClipboardData(text: copyText));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mobileStrings(context).copied)));
  }

  void startReply({
    required QueryDocumentSnapshot message,
    required Map<String, dynamic> data,
    required String uid,
  }) {
    setState(() {
      replyDraft = replyDraftFromMessage(
        message: message,
        data: data,
        uid: uid,
      );
    });
  }

  String cleanText(dynamic value) => value?.toString().trim() ?? "";

  String firstNonEmpty(List<dynamic> values, {String fallback = ""}) {
    for (final value in values) {
      final text = cleanText(value);
      if (text.isNotEmpty) return text;
    }
    return fallback;
  }

  String normalizeSearch(String value) => value.toLowerCase().trim();

  List<String> idsFrom(dynamic value) {
    if (value is List) {
      return value
          .map((item) => item.toString())
          .where((id) => id.isNotEmpty)
          .toList();
    }
    if (value is Map) {
      return [
        ...value.keys.map((key) => key.toString()),
        ...value.values.map((item) {
          if (item is Map) return item["userId"]?.toString() ?? "";
          return item is String ? item : "";
        }),
      ].where((id) => id.isNotEmpty).toList();
    }
    return const [];
  }

  bool isInactiveProfile(Map<String, dynamic> data) {
    final status = cleanText(data["status"]).toLowerCase();
    return data["deleted"] == true ||
        data["accountDeleted"] == true ||
        data["anonymised"] == true ||
        data["companyDeleted"] == true ||
        data["active"] == false ||
        status == "deleted" ||
        status == "inactive" ||
        status == "suspended";
  }

  List<String> chatRecipientIdsFromData(Map<String, dynamic> data) {
    final ids = <String>{};
    ids.addAll(idsFrom(data["participants"]));
    ids.addAll(idsFrom(data["participantIds"]));
    ids.addAll(idsFrom(data["members"]));
    ids.addAll(idsFrom(data["userIds"]));
    for (final key in const [
      "workerId",
      "employerId",
      "senderId",
      "receiverId",
      "targetProfileId",
    ]) {
      final id = cleanText(data[key]);
      if (id.isNotEmpty) ids.add(id);
    }
    return ids.toList();
  }

  Future<List<_ForwardRecipient>> loadRecentForwardChats(String uid) async {
    final s = mobileStrings(context);
    final results = <_ForwardRecipient>[];
    var failed = 0;
    await Future.wait([
      () async {
        try {
          final threads = await ServiceConversationRepository(uid)
              .forwardThreads();
          for (final doc in threads) {
            final row = doc.data();
            final label = row['peerName']?.toString().trim() ?? '';
            results.add(
              _ForwardRecipient(
                id: doc.id,
                name: label.isEmpty ? s.serviceChatLabel : label,
                subtitle: s.serviceChatLabel,
                role: 'service',
                existingChatId: doc.id,
                icon: Icons.handshake_outlined,
              ),
            );
          }
        } on FirebaseException {
          failed++;
        } on TimeoutException {
          failed++;
        }
      }(),
      () async {
        try {
          for (final to in await ServiceForwardTargets(uid).targets) {
            results.add(
              _ForwardRecipient(
                id: to.$1,
                name: to.$2,
                subtitle: s.chat,
                role: 'chat',
                existingChatId: to.$1,
                icon: Icons.chat_outlined,
              ),
            );
          }
        } on FirebaseException {
          failed++;
        } on TimeoutException {
          failed++;
        } on StateError {
          failed++;
        }
      }(),
    ]);
    if (FirebaseAuth.instance.currentUser?.uid != uid ||
        (failed > 0 && results.isEmpty))
      throw StateError('Chat lookup failed');
    return results;
  }

  Future<List<_ForwardRecipient>> searchForwardRecipients(
    String query,
    String uid,
  ) async {
    final normalizedQuery = normalizeSearch(query);
    final strings = mobileStrings(context);
    final currentUserSnap = await FirebaseFirestore.instance
        .collection("users")
        .doc(uid)
        .get();
    final currentRole = cleanText(currentUserSnap.data()?["role"])
        .toLowerCase();

    final results = <_ForwardRecipient>[];
    final users = await FirebaseFirestore.instance
        .collection("public_profiles")
        .limit(250)
        .get();
    for (final doc in users.docs) {
      if (doc.id == uid) continue;
      final data = doc.data();
      if (isInactiveProfile(data)) continue;
      final role = cleanText(data["role"]).toLowerCase();
      if (role == "admin" || role == "service_provider") continue;
      final firstName = cleanText(data["firstName"]);
      final lastName = cleanText(data["lastName"]);
      final name = role == "employer"
          ? firstNonEmpty([
              data["companyName"],
              data["name"],
              data["displayName"],
              "$firstName $lastName",
            ], fallback: "Company")
          : firstNonEmpty([
              data["name"],
              data["displayName"],
              "$firstName $lastName",
              data["nickname"],
            ], fallback: "Worker");
      final haystack = normalizeSearch(
        [
          doc.id,
          name,
          firstName,
          lastName,
          data["nickname"],
          data["companyName"],
        ].whereType<Object>().join(" "),
      );
      if (!haystack.contains(normalizedQuery)) continue;

      final recipient = _ForwardRecipient(
        id: doc.id,
        name: name,
        subtitle: role == "employer" ? strings.employer : strings.worker,
        role: role == "employer" ? "employer" : "worker",
        phone: "",
        avatarUrl: firstNonEmpty([
          data["avatarUrl"],
          data["profilePhotoUrl"],
          data["photo"],
          data["companyLogo"],
        ]),
        existingChatId: await findExistingForwardChat(uid, doc.id),
      );
      results.add(recipient);
    }

    final teams = await FirebaseFirestore.instance
        .collection("teams")
        .limit(150)
        .get();
    for (final doc in teams.docs) {
      final data = doc.data();
      if (isInactiveProfile(data)) continue;
      final members = idsFrom(data["members"]);
      if (currentRole == "worker" && !members.contains(uid)) continue;
      final name = firstNonEmpty([
        data["name"],
        data["teamName"],
      ], fallback: "Team");
      final haystack = normalizeSearch(
        [
          doc.id,
          name,
          data["description"],
          data["trade"],
        ].whereType<Object>().join(" "),
      );
      if (!haystack.contains(normalizedQuery)) continue;
      results.add(
        _ForwardRecipient(
          id: doc.id,
          name: name,
          subtitle: strings.team,
          role: "team",
          avatarUrl: firstNonEmpty([
            data["avatarUrl"],
            data["photo"],
            data["teamLogo"],
          ]),
          memberIds: members,
          existingChatId: await findExistingForwardChat(uid, doc.id),
          icon: Icons.group,
        ),
      );
    }

    return results.take(25).toList();
  }

  Future<String?> findExistingForwardChat(String uid, String targetId) async {
    final snap = await FirebaseFirestore.instance
        .collection("chats")
        .where("participants", arrayContains: uid)
        .limit(100)
        .get();
    for (final doc in snap.docs) {
      final data = doc.data();
      if (data["teamId"]?.toString() == targetId) return doc.id;
      final ids = chatRecipientIdsFromData(data);
      if (ids.contains(targetId)) return doc.id;
    }
    return null;
  }

  Future<String> openOrCreateForwardChat(
    _ForwardRecipient recipient,
    String uid,
  ) async {
    if (recipient.existingChatId != null) return recipient.existingChatId!;
    if (recipient.role == "chat") return recipient.id;

    final currentUserSnap = await FirebaseFirestore.instance
        .collection("users")
        .doc(uid)
        .get();
    final currentRole = cleanText(currentUserSnap.data()?["role"])
        .toLowerCase();

    if (recipient.role == "team") {
      if (currentRole == "employer") {
        return ChatService.getOrCreateTeamChat(
          teamId: recipient.id,
          employerId: uid,
          jobId: "",
          members: recipient.memberIds,
        );
      }
      return ChatService.getOrCreateInternalTeamChat(
        teamId: recipient.id,
        teamName: recipient.name,
        members: recipient.memberIds.contains(uid)
            ? recipient.memberIds
            : [uid],
      );
    }

    final currentUserIsEmployer = currentRole == "employer";
    return ChatService.getOrCreateChat(
      workerId: currentUserIsEmployer ? recipient.id : uid,
      employerId: currentUserIsEmployer ? uid : recipient.id,
      jobId: "",
      jobTitle: "General",
    );
  }

  Future<void> openForwardPicker(
    Map<String, dynamic> source,
    String uid,
  ) async {
    dismissKeyboard();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final searchController = TextEditingController();
        var query = "";
        var searching = false;
        var searchResults = <_ForwardRecipient>[];
        final recent = loadRecentForwardChats(uid);
        Timer? debounce;

        Future<void> runSearch(
          String value,
          void Function(void Function()) setSheetState,
        ) async {
          debounce?.cancel();
          debounce = Timer(const Duration(milliseconds: 300), () async {
            final trimmed = value.trim();
            if (trimmed.isEmpty) {
              setSheetState(() {
                query = "";
                searchResults = [];
                searching = false;
              });
              return;
            }
            setSheetState(() {
              query = trimmed;
              searching = true;
            });
            try {
              final existing = await recent;
              if (!sheetContext.mounted || query != trimmed) return;
              final results = [
                ...existing.where(
                  (r) => r.name.toLowerCase().contains(trimmed.toLowerCase()),
                ),
                ...await searchForwardRecipients(trimmed, uid).catchError((
                  Object e,
                ) {
                  if (existing.isEmpty) throw e;
                  return <_ForwardRecipient>[];
                }),
              ];
              if (!mounted || !sheetContext.mounted || query != trimmed) return;
              setSheetState(() {
                searchResults = results;
                searching = false;
              });
            } catch (error) {
              debugPrint("FORWARD SEARCH ERROR: $error");
              if (!mounted) return;
              setSheetState(() => searching = false);
            }
          });
        }

        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.78,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: TextField(
                        controller: searchController,
                        autofocus: true,
                        onChanged: (value) => runSearch(value, setSheetState),
                        decoration: InputDecoration(
                          hintText: mobileStrings(context).searchChatTargets,
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: searchController.text.trim().isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    searchController.clear();
                                    setSheetState(() {
                                      query = "";
                                      searchResults = [];
                                      searching = false;
                                    });
                                  },
                                ),
                        ),
                      ),
                    ),
                    if (searching)
                      const Padding(
                        padding: EdgeInsets.all(18),
                        child: CircularProgressIndicator(),
                      )
                    else
                      Expanded(
                        child: query.isEmpty
                            ? FutureBuilder<List<_ForwardRecipient>>(
                                future: recent,
                                builder: (context, snapshot) {
                                  if (snapshot.hasError)
                                    return Center(
                                      child: Text(
                                        mobileStrings(context).serviceChatError,
                                      ),
                                    );
                                  if (!snapshot.hasData) {
                                    return const Center(
                                      child: CircularProgressIndicator(),
                                    );
                                  }
                                  return buildForwardRecipientList(
                                    snapshot.data!,
                                    source,
                                    uid,
                                    emptyText: "No recent chats.",
                                  );
                                },
                              )
                            : buildForwardRecipientList(
                                searchResults,
                                source,
                                uid,
                                emptyText: "No matches.",
                              ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget buildForwardRecipientList(
    List<_ForwardRecipient> recipients,
    Map<String, dynamic> source,
    String uid, {
    required String emptyText,
  }) {
    if (recipients.isEmpty) {
      return Center(child: Text(emptyText));
    }
    return ListView.builder(
      itemCount: recipients.length,
      itemBuilder: (context, index) {
        final recipient = recipients[index];
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: AppColors.surfaceAlt,
            child: recipient.avatarUrl == null || recipient.avatarUrl!.isEmpty
                ? Icon(recipient.icon, color: AppColors.greenDark)
                : ClipOval(
                    child: AppCachedImage(
                      imageUrl: recipient.avatarUrl!,
                      width: 40,
                      height: 40,
                      fit: BoxFit.cover,
                      placeholder: Icon(
                        recipient.icon,
                        color: AppColors.greenDark,
                      ),
                      errorWidget: Icon(
                        recipient.icon,
                        color: AppColors.greenDark,
                      ),
                    ),
                  ),
          ),
          title: Text(
            recipient.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            [
              recipient.subtitle,
              recipient.phone,
            ].where((item) => item.trim().isNotEmpty).join(" · "),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () async {
            Navigator.pop(context);
            await forwardMessage(source, recipient, uid);
          },
        );
      },
    );
  }

  Future<void> forwardMessage(
    Map<String, dynamic> source,
    _ForwardRecipient recipient,
    String uid,
  ) async {
    try {
      if (FirebaseAuth.instance.currentUser?.uid != uid) return;
      if (recipient.role == 'service') {
        // Re-read at selection time and copy only files readable in this source chat.
        final repo = ServiceConversationRepository(uid);
        final msg = await FirebaseFirestore.instance
            .collection('chats')
            .doc(widget.chatId)
            .collection('messages')
            .doc(source['messageId'] as String)
            .get(const GetOptions(source: Source.server));
        final row = msg.data();
        if (row == null ||
            row['deletedForEveryone'] == true ||
            (row['hiddenFor'] as List? ?? []).contains(uid))
          throw StateError('Source unavailable');
        final files = <WebPendingChatAttachment>[];
        final originals = attachmentsFromMessage(row);
        if (originals.length > 4 ||
            (row['attachments'] is List &&
                originals.length != (row['attachments'] as List).length))
          throw StateError('Invalid file count');
        int remaining = ServiceConversationRepository.maxBytes;
        for (final item in originals) {
          final path = item['storagePath'];
          final storage = FirebaseStorage.instance;
          final ref = path is String && path.isNotEmpty
              ? storage.ref(path)
              : storage.refFromURL(item['url'] as String);
          if (ref.bucket != storage.ref().bucket ||
              !['chat_attachments/', 'chat_media/', 'chat_voice/'].any(
                (prefix) =>
                    ref.fullPath.startsWith(prefix + widget.chatId + '/'),
              ) ||
              remaining <= 0)
            throw StateError('Invalid source');
          final bytes = await ref.getData(remaining);
          if (bytes == null || bytes.isEmpty) throw StateError('Missing file');
          remaining -= bytes.length;
          var name = item['fileName'].toString();
          if (!name.contains('.')) name = ref.name;
          if (!name.contains('.') && item['type'] == 'image') {
            name = bytes.first == 0x89
                ? 'photo.png'
                : bytes.first == 0xff
                ? 'photo.jpg'
                : bytes.first == 0x47
                ? 'photo.gif'
                : 'photo.webp';
          }
          files.add(
            WebPendingChatAttachment(
              type: item['type'] as String,
              fileName: name,
              bytes: bytes,
              mimeType: item['mimeType'] as String?,
            ),
          );
        }
        if (!mounted || FirebaseAuth.instance.currentUser?.uid != uid) return;
        await repo.send(
          id: recipient.id,
          nonce: ServiceConversationRepository.nonce(),
          text: row['text']?.toString() ?? '',
          attachments: files,
          forwarded: true,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(mobileStrings(context).messageForwarded)),
          );
        }
        return;
      }
      final targetChatId = await openOrCreateForwardChat(recipient, uid);
      final targetChatRef = FirebaseFirestore.instance
          .collection("chats")
          .doc(targetChatId);
      final targetChat = await targetChatRef.get();
      final targetData = targetChat.data();
      if (targetData == null) throw StateError("Target chat not found.");
      final targetMembers = chatRecipientIdsFromData(targetData);
      if (!targetMembers.contains(uid) ||
          isChatInactive(targetData) ||
          FirebaseAuth.instance.currentUser?.uid != uid) {
        throw StateError("Current user is not a participant of target chat.");
      }

      final sourceAttachments = attachmentsFromMessage(source);
      final text = source["text"]?.toString().trim() ?? "";
      final audioUrl = firstNonEmpty([source["audioUrl"], source["mediaUrl"]]);
      if (text.isEmpty && sourceAttachments.isEmpty && audioUrl.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mobileStrings(context).nothingToForward)),
        );
        return;
      }

      final firstAttachment = sourceAttachments.isNotEmpty
          ? sourceAttachments.first
          : <String, dynamic>{};
      final attachmentType = firstAttachment["type"]?.toString();
      final sourceType = source["type"]?.toString() ?? "text";
      final messageType = audioUrl.isNotEmpty && sourceType == "audio"
          ? "audio"
          : sourceAttachments.isEmpty
          ? "text"
          : sourceAttachments.length == 1 && attachmentType != "file"
          ? attachmentType
          : "attachments";
      final messageRef = targetChatRef.collection("messages").doc();
      final isWorker = uid == targetData["workerId"]?.toString();
      final unread = targetMembers.where((id) => id != uid).toList();
      final originalSenderName = firstNonEmpty([
        source["senderName"],
      ], fallback: senderNameForMessage(source, uid));

      await messageRef.set({
        "messageId": messageRef.id,
        "chatId": targetChatId,
        "type": messageType,
        "text": text,
        "attachments": sourceAttachments,
        if (audioUrl.isNotEmpty) "audioUrl": audioUrl,
        if (audioUrl.isNotEmpty) "mediaUrl": audioUrl,
        if (sourceAttachments.isNotEmpty) "mediaUrl": firstAttachment["url"],
        if (attachmentType == "image") "imageUrl": firstAttachment["url"],
        if (attachmentType == "video") "videoUrl": firstAttachment["url"],
        if (firstAttachment["fileName"] != null)
          "fileName": firstAttachment["fileName"],
        "senderId": uid,
        "senderRole": isWorker ? "worker" : "employer",
        "createdAt": FieldValue.serverTimestamp(),
        "readBy": [uid],
        "forwarded": true,
        "forwardedFromMessageId": source["messageId"]?.toString() ?? "",
        "forwardedFromChatId": source["chatId"]?.toString() ?? widget.chatId,
        "forwardedFromSenderId": source["senderId"]?.toString() ?? "",
        "forwardedFromSenderName": originalSenderName,
      });

      final preview = text.isNotEmpty
          ? "Forwarded: $text"
          : audioUrl.isNotEmpty
          ? "Forwarded: Voice message"
          : "Forwarded: ${chatAttachmentPreview(sourceAttachments)}";
      await targetChatRef.set({
        "lastMessage": preview,
        "lastMessageType": messageType,
        "updatedAt": FieldValue.serverTimestamp(),
        "unreadFor": FieldValue.arrayUnion(unread),
        if (isWorker)
          "unreadCount_employer": FieldValue.increment(1)
        else
          "unreadCount_worker": FieldValue.increment(1),
      }, SetOptions(merge: true));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).messageForwarded)),
      );
    } catch (error) {
      debugPrint("FORWARD MESSAGE ERROR: $error");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotForward)),
      );
    }
  }

  Future<void> showMessageActions({
    required QueryDocumentSnapshot message,
    required Map<String, dynamic> data,
    required String uid,
  }) async {
    dismissKeyboard();
    final isMe = data["senderId"] == uid;
    final type = data["type"]?.toString() ?? "text";
    final deletedForEveryone = data["deletedForEveryone"] == true;
    final canEdit = isMe && type == "text" && !deletedForEveryone;

    if (deletedForEveryone) return;

    await showModalBottomSheet<void>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (canEdit)
                ListTile(
                  leading: const Icon(Icons.edit),
                  title: Text(mobileStrings(context).editMessage),
                  onTap: () async {
                    Navigator.pop(context);
                    await Future<void>.delayed(
                      const Duration(milliseconds: 120),
                    );
                    if (!mounted) return;
                    editTextMessage(message, data);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.reply),
                title: Text(mobileStrings(context).reply),
                onTap: () {
                  Navigator.pop(context);
                  startReply(message: message, data: data, uid: uid);
                },
              ),
              ListTile(
                leading: const Icon(Icons.copy),
                title: Text(mobileStrings(context).copy),
                onTap: () {
                  Navigator.pop(context);
                  copyMessageText(data);
                },
              ),
              ListTile(
                leading: const Icon(Icons.forward),
                title: Text(mobileStrings(context).forward),
                onTap: () {
                  Navigator.pop(context);
                  openForwardPicker({
                    ...data,
                    "messageId": message.id,
                    "chatId": widget.chatId,
                  }, uid);
                },
              ),
              ListTile(
                leading: const Icon(Icons.visibility_off_outlined),
                title: Text(mobileStrings(context).deleteForMe),
                onTap: () {
                  Navigator.pop(context);
                  deleteMessageForMe(message.id, uid);
                },
              ),
              if (isMe)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: Text(mobileStrings(context).deleteForEveryone),
                  textColor: Colors.red,
                  onTap: () async {
                    Navigator.pop(context);
                    await deleteMessageForEveryone(message, uid);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  /// 🔤 TEXT
  Future<void> sendMessage() async {
    dismissKeyboard();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    if (!await ModerationHoldService().ensureCurrentUserNotHeld(context)) {
      return;
    }
    if (!await ensureChatDataLoaded()) return;

    final chatDoc = await FirebaseFirestore.instance
        .collection("chats")
        .doc(widget.chatId)
        .get();
    final chatData = chatDoc.data();
    if (chatData == null || isChatInactive(chatData)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).recipientDeleted)),
      );
      return;
    }

    final text = controller.text.trim();
    if (text.isEmpty && pendingAttachments.isEmpty) return;
    if (isUploadingMedia) return;
    final activeReplyDraft = replyDraft;

    final isWorker = user.uid == workerId;
    final messageRef = FirebaseFirestore.instance
        .collection("chats")
        .doc(widget.chatId)
        .collection("messages")
        .doc();
    var uploadedAttachments = <Map<String, dynamic>>[];

    try {
      if (mounted) setState(() => isUploadingMedia = true);

      uploadedAttachments = await uploadPendingAttachments(
        messageId: messageRef.id,
        senderId: user.uid,
      );
      final firstAttachment = uploadedAttachments.isNotEmpty
          ? uploadedAttachments.first
          : <String, dynamic>{};
      final attachmentType = firstAttachment["type"]?.toString();
      final messageType = uploadedAttachments.isEmpty
          ? "text"
          : uploadedAttachments.length == 1 && attachmentType != "file"
          ? attachmentType
          : "attachments";
      final preview = text.isNotEmpty
          ? text
          : uploadedAttachments.isNotEmpty
          ? "Sent an attachment"
          : "";

      debugPrint(
        "CHAT MESSAGE FIRESTORE WRITE START "
        "path=chats/${widget.chatId}/messages/${messageRef.id} "
        "operation=create "
        "authUid=${user.uid} "
        "senderId=${user.uid} "
        "chatId=${widget.chatId} "
        "participantIds=$chatMembers "
        "messageId=${messageRef.id}",
      );
      final messageData = <String, dynamic>{
        "messageId": messageRef.id,
        "chatId": widget.chatId,
        "type": messageType,
        "text": text,
        "attachments": uploadedAttachments,
        if (uploadedAttachments.isNotEmpty) "mediaUrl": firstAttachment["url"],
        if (attachmentType == "image") "imageUrl": firstAttachment["url"],
        if (attachmentType == "video") "videoUrl": firstAttachment["url"],
        if (firstAttachment["fileName"] != null)
          "fileName": firstAttachment["fileName"],
        "senderId": user.uid,
        "senderRole": isWorker ? "worker" : "employer",
        "createdAt": FieldValue.serverTimestamp(),
        "readBy": [user.uid],
        if (activeReplyDraft != null) ...replyMetadata(activeReplyDraft),
      };

      final chatRef = FirebaseFirestore.instance
          .collection("chats")
          .doc(widget.chatId);
      final chatUpdate = <String, dynamic>{
        "lastMessage": preview,
        "lastMessageType": messageType,
        "updatedAt": FieldValue.serverTimestamp(),
        "unreadFor": FieldValue.arrayUnion(unreadRecipients(user.uid)),
        if (isWorker)
          "unreadCount_employer": FieldValue.increment(1)
        else
          "unreadCount_worker": FieldValue.increment(1),
        "typing_worker": false,
        "typing_employer": false,
      };

      if (uploadedAttachments.isNotEmpty) {
        final batch = FirebaseFirestore.instance.batch();
        batch.set(messageRef, messageData);
        batch.update(chatRef, chatUpdate);
        await batch.commit();
      } else {
        await messageRef.set(messageData);

        debugPrint(
          "CHAT MESSAGE FIRESTORE WRITE START "
          "path=chats/${widget.chatId} "
          "operation=update "
          "authUid=${user.uid} "
          "senderId=${user.uid} "
          "chatId=${widget.chatId} "
          "participantIds=$chatMembers "
          "messageId=${messageRef.id}",
        );
        await chatRef.update(chatUpdate);
      }

      controller.clear();
      typingTimer?.cancel();
      _isTyping = false;
      if (mounted) {
        setState(() {
          pendingAttachments.clear();
          replyDraft = null;
        });
      }
      scrollToBottom();
    } on FirebaseException catch (e) {
      debugPrint("SEND MESSAGE ERROR: [${e.plugin}/${e.code}] ${e.message}");
      if (uploadedAttachments.isNotEmpty) {
        await cleanupUploadedAttachments(uploadedAttachments);
      }
      if (mounted) {
        final isStorageError = e.plugin == "firebase_storage";
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isStorageError
                  ? mobileStrings(context).couldNotUploadAttachment
                  : mobileStrings(context).couldNotSendMessage,
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint("SEND MESSAGE ERROR: $e");
      if (uploadedAttachments.isNotEmpty) {
        await cleanupUploadedAttachments(uploadedAttachments);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mobileStrings(context).couldNotSendMessage)),
        );
      }
    } finally {
      if (mounted) setState(() => isUploadingMedia = false);
    }
  }

  Future<void> cleanupUploadedAttachments(
    List<Map<String, dynamic>> attachments,
  ) async {
    for (final attachment in attachments) {
      final storagePath = attachment["storagePath"]?.toString();
      if (storagePath == null || storagePath.isEmpty) continue;
      try {
        await FirebaseStorage.instance.ref(storagePath).delete();
      } catch (error) {
        debugPrint(
          "CHAT ATTACHMENT CLEANUP FAILED "
          "storagePath=$storagePath "
          "error=$error",
        );
      }
    }
  }

  Uri? normalizeUrl(String text) {
    final match = RegExp(r'(https?:\/\/[^\s]+|www\.[^\s]+)')
        .firstMatch(text.trim());
    if (match == null) return null;

    final value = match.group(0)?.replaceAll(RegExp(r'[.,!?;:]+$'), '') ?? "";
    if (value.isEmpty) return null;

    final normalized = value.startsWith("www.") ? "https://$value" : value;

    final uri = Uri.tryParse(normalized);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
    return uri;
  }

  String extensionForPickedFile(XFile picked, String fallback) {
    final namePart = picked.name.split(".").last;
    if (namePart != picked.name && namePart.trim().isNotEmpty) {
      return namePart.toLowerCase();
    }

    final pathPart = picked.path.split(".").last;
    if (pathPart != picked.path && pathPart.trim().isNotEmpty) {
      return pathPart.toLowerCase();
    }

    return fallback;
  }

  String mediaContentType(String type, String extension) {
    final ext = extension.toLowerCase();

    if (type == "image") {
      if (ext == "jpg") return "image/jpeg";
      if (ext == "heic" || ext == "heif") return "image/heic";
      return "image/$ext";
    }

    if (type == "video") {
      if (ext == "mov") return "video/quicktime";
      if (ext == "m4v") return "video/x-m4v";
      return "video/$ext";
    }

    return "application/octet-stream";
  }

  String sanitizeStorageName(String value) {
    final name = value.trim().isEmpty ? "attachment" : value.trim();
    return name.replaceAll(RegExp(r"[^A-Za-z0-9._-]+"), "_");
  }

  String fileContentType(String extension) {
    final ext = extension.toLowerCase();
    const types = {
      "pdf": "application/pdf",
      "doc": "application/msword",
      "docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
      "xls": "application/vnd.ms-excel",
      "xlsx":
          "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
      "ppt": "application/vnd.ms-powerpoint",
      "pptx": "application/vnd.openxmlformats-officedocument.presentationml.presentation",
      "txt": "text/plain",
      "csv": "text/csv",
      "zip": "application/zip",
    };
    return types[ext] ?? "application/octet-stream";
  }

  Future<List<Map<String, dynamic>>> uploadPendingAttachments({
    required String messageId,
    required String senderId,
  }) async {
    final authUid = FirebaseAuth.instance.currentUser?.uid ?? "";
    final isSenderParticipant = chatMembers.contains(senderId);
    debugPrint(
      "ATTACHMENT AUTH DEBUG "
      "authUid=$authUid "
      "senderId=$senderId "
      "chatId=${widget.chatId} "
      "chatParticipantIds=$chatMembers "
      "isSenderParticipant=$isSenderParticipant",
    );
    if (authUid != senderId) {
      throw FirebaseException(
        plugin: "firebase_storage",
        code: "unauthorized",
        message: "Authenticated user does not match attachment sender.",
      );
    }
    if (!isSenderParticipant) {
      throw FirebaseException(
        plugin: "firebase_storage",
        code: "unauthorized",
        message: "Sender is not a participant of this chat.",
      );
    }

    final uploaded = <Map<String, dynamic>>[];

    for (final attachment in pendingAttachments) {
      final extension = attachment.extension;
      final fileName = sanitizeStorageName(attachment.fileName);
      final storagePath =
          "chat_attachments/${widget.chatId}/$messageId/$senderId/${DateTime.now().microsecondsSinceEpoch}_$fileName";
      final ref = FirebaseStorage.instance.ref().child(storagePath);
      final contentType =
          attachment.mimeType ??
          (attachment.type == "file"
              ? fileContentType(extension)
              : mediaContentType(attachment.type, extension));
      final attachmentMetadata = <String, String>{
        "chatId": widget.chatId,
        "senderId": senderId,
      };
      for (final memberId in chatMembers) {
        attachmentMetadata[memberId] = "true";
      }
      final metadata = SettableMetadata(
        contentType: contentType,
        customMetadata: attachmentMetadata,
      );

      debugPrint(
        "CHAT ATTACHMENT UPLOAD START "
        "chatId=${widget.chatId} "
        "messageId=$messageId "
        "senderId=$senderId "
        "storagePath=$storagePath",
      );

      try {
        if (attachment.path != null) {
          await ref.putFile(File(attachment.path!), metadata);
        } else if (attachment.bytes != null) {
          await ref.putData(attachment.bytes!, metadata);
        } else {
          throw StateError("Selected attachment has no readable file data");
        }
      } catch (error) {
        debugPrint(
          "CHAT ATTACHMENT UPLOAD FAILED "
          "storagePath=$storagePath "
          "error=$error",
        );
        rethrow;
      }

      final url = await ref.getDownloadURL();
      debugPrint("CHAT ATTACHMENT UPLOAD SUCCESS storagePath=$storagePath");
      uploaded.add({
        "type": attachment.type,
        "url": url,
        "storagePath": storagePath,
        "fileName": attachment.fileName,
        "mimeType": contentType,
        if (attachment.size != null) "size": attachment.size,
        "uploadedAt": DateTime.now().toIso8601String(),
        "uploadedBy": senderId,
      });
    }

    return uploaded;
  }

  Future<void> updateChatAfterMedia({
    required String lastMessage,
    required String lastMessageType,
    required bool isWorker,
    required String senderId,
  }) async {
    if (!await ensureChatDataLoaded()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotOpenChat)),
      );
      return;
    }

    await FirebaseFirestore.instance.collection("chats").doc(widget.chatId).set(
      {
        "lastMessage": lastMessage,
        "lastMessageType": lastMessageType,
        "updatedAt": FieldValue.serverTimestamp(),
        "unreadFor": FieldValue.arrayUnion(unreadRecipients(senderId)),
        if (isWorker)
          "unreadCount_employer": FieldValue.increment(1)
        else
          "unreadCount_worker": FieldValue.increment(1),
        if (isWorker) "typing_worker": false else "typing_employer": false,
      },
      SetOptions(merge: true),
    );
  }

  Future<void> sendPickedMedia({
    required XFile picked,
    required String type,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    if (isUploadingMedia) return;
    if (!await ensureChatDataLoaded()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotOpenChat)),
      );
      return;
    }

    final file = File(picked.path);
    if (!file.existsSync()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotReadFile)),
      );
      return;
    }

    final extension = extensionForPickedFile(
      picked,
      type == "video" ? "mp4" : "jpg",
    );

    try {
      if (mounted) setState(() => isUploadingMedia = true);

      final ref = FirebaseStorage.instance.ref().child(
        "chat_media/${widget.chatId}/${DateTime.now().millisecondsSinceEpoch}.$extension",
      );

      await ref.putFile(
        file,
        SettableMetadata(contentType: mediaContentType(type, extension)),
      );
      final url = await ref.getDownloadURL();

      final isWorker = user.uid == workerId;
      final fileName = picked.name;

      await FirebaseFirestore.instance
          .collection("chats")
          .doc(widget.chatId)
          .collection("messages")
          .add({
            "type": type,
            "mediaUrl": url,
            if (type == "image") "imageUrl": url,
            if (type == "video") "videoUrl": url,
            "fileName": fileName,
            "senderId": user.uid,
            "createdAt": FieldValue.serverTimestamp(),
            "readBy": [user.uid],
          });

      await updateChatAfterMedia(
        lastMessage: type == "video" ? "Video" : "Photo",
        lastMessageType: type,
        isWorker: isWorker,
        senderId: user.uid,
      );

      scrollToBottom();
    } catch (e) {
      debugPrint("MEDIA ERROR: $e");
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Could not send $type")));
      }
    } finally {
      if (mounted) setState(() => isUploadingMedia = false);
    }
  }

  Future<void> sendImage() async {
    dismissKeyboard();
    List<XFile> picked = [];
    try {
      picked = await picker.pickMultiImage();
      if (picked.isEmpty) return;
    } catch (e) {
      debugPrint("PICK IMAGE ERROR: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotSelectPhoto)),
      );
      return;
    }

    setState(() {
      pendingAttachments.addAll(
        picked.map(
          (item) => _PendingChatAttachment(
            type: "image",
            fileName: item.name,
            path: item.path,
            mimeType: mediaContentType(
              "image",
              extensionForPickedFile(item, "jpg"),
            ),
          ),
        ),
      );
    });
  }

  Future<void> sendVideo() async {
    dismissKeyboard();
    FilePickerResult? picked;
    try {
      picked = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.video,
        withData: false,
      );
      if (picked == null) return;
    } catch (e) {
      debugPrint("PICK VIDEO ERROR: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotSelectVideo)),
      );
      return;
    }

    setState(() {
      pendingAttachments.addAll(
        picked!.files
            .where((item) => item.path != null || item.bytes != null)
            .map(
              (item) => _PendingChatAttachment(
                type: "video",
                fileName: item.name,
                path: item.path,
                bytes: item.bytes,
                size: item.size,
                mimeType: mediaContentType("video", item.extension ?? "mp4"),
              ),
            ),
      );
    });
  }

  Future<void> sendFiles() async {
    dismissKeyboard();
    FilePickerResult? picked;
    try {
      picked = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.any,
        withData: false,
      );
      if (picked == null) return;
    } catch (e) {
      debugPrint("PICK FILE ERROR: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotSelectFile)),
      );
      return;
    }

    setState(() {
      pendingAttachments.addAll(
        picked!.files
            .where((item) => item.path != null || item.bytes != null)
            .map(
              (item) => _PendingChatAttachment(
                type: "file",
                fileName: item.name,
                path: item.path,
                bytes: item.bytes,
                size: item.size,
                mimeType: item.extension == null
                    ? null
                    : fileContentType(item.extension!),
              ),
            ),
      );
    });
  }

  Future<void> toggleRecording() async {
    dismissKeyboard();
    if (isRecording) {
      await stopRecordingAndSend();
    } else {
      await startRecording();
    }
  }

  Future<void> startRecording() async {
    try {
      if (!await ensureChatDataLoaded()) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mobileStrings(context).couldNotOpenChat)),
        );
        return;
      }

      final hasPermission = await audioRecorder.hasPermission();
      if (!hasPermission) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mobileStrings(context).microphoneRequired)),
        );
        return;
      }

      final dir = await getTemporaryDirectory();
      final path =
          "${dir.path}/voice_${widget.chatId}_${DateTime.now().millisecondsSinceEpoch}.m4a";

      await audioRecorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );

      setState(() {
        isRecording = true;
      });
    } catch (e) {
      debugPrint("START RECORDING ERROR: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotStartRecording)),
      );
    }
  }

  Future<void> stopRecordingAndSend() async {
    String? path;
    try {
      path = await audioRecorder.stop();
    } catch (e) {
      debugPrint("STOP RECORDING ERROR: $e");
    } finally {
      if (mounted) {
        setState(() {
          isRecording = false;
        });
      }
    }

    if (path == null) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    if (!await ensureChatDataLoaded()) return;

    final file = File(path);
    if (!file.existsSync()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotReadRecording)),
      );
      return;
    }

    try {
      if (mounted) setState(() => isUploadingMedia = true);

      final ref = FirebaseStorage.instance.ref().child(
        "chat_voice/${widget.chatId}/${DateTime.now().millisecondsSinceEpoch}.m4a",
      );

      await ref.putFile(file, SettableMetadata(contentType: "audio/mp4"));
      final url = await ref.getDownloadURL();

      final isWorker = user.uid == workerId;

      await FirebaseFirestore.instance
          .collection("chats")
          .doc(widget.chatId)
          .collection("messages")
          .add({
            "type": "audio",
            "audioUrl": url,
            "mediaUrl": url,
            "senderId": user.uid,
            "createdAt": FieldValue.serverTimestamp(),
            "readBy": [user.uid],
          });

      await updateChatAfterMedia(
        lastMessage: "Voice message",
        lastMessageType: "audio",
        isWorker: isWorker,
        senderId: user.uid,
      );

      scrollToBottom();
    } catch (e) {
      debugPrint("SEND AUDIO ERROR: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotSendVoice)),
      );
    } finally {
      if (mounted) setState(() => isUploadingMedia = false);
    }
  }

  Future<void> showAttachmentMenu() async {
    dismissKeyboard();
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(mobileStrings(context).photos),
                onTap: () {
                  Navigator.pop(context);
                  sendImage();
                },
              ),
              ListTile(
                leading: const Icon(Icons.videocam),
                title: Text(mobileStrings(context).videos),
                onTap: () {
                  Navigator.pop(context);
                  sendVideo();
                },
              ),
              ListTile(
                leading: const Icon(Icons.attach_file),
                title: Text(mobileStrings(context).files),
                onTap: () {
                  Navigator.pop(context);
                  sendFiles();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void scrollToBottom() async {
    await Future.delayed(const Duration(milliseconds: 100));
    if (scrollController.hasClients) {
      scrollController.animateTo(
        scrollController.position.minScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> updateTyping(bool isTyping) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    if (workerId == null || employerId == null) return;
    if (_isTyping == isTyping) return;

    _isTyping = isTyping;

    final isWorker = user.uid == workerId;

    await FirebaseFirestore.instance
        .collection("chats")
        .doc(widget.chatId)
        .update({
          if (isWorker)
            "typing_worker": isTyping
          else
            "typing_employer": isTyping,
        });
  }

  void handleTypingChanged(String value) {
    final hasText = value.trim().isNotEmpty;

    updateTyping(hasText);
    typingTimer?.cancel();

    if (!hasText) return;

    typingTimer = Timer(const Duration(seconds: 2), () {
      updateTyping(false);
    });
  }

  String formatLastSeen(Timestamp? ts) {
    if (ts == null) return "offline";

    final dt = ts.toDate();
    final diff = DateTime.now().difference(dt);

    if (diff.inMinutes < 1) return "online";
    if (diff.inMinutes < 60) return "${diff.inMinutes} min ago";
    if (diff.inHours < 24) return "${diff.inHours} h ago";

    return "${dt.day}.${dt.month}";
  }

  String formatTime(Timestamp? ts) {
    if (ts == null) return "";
    final dt = ts.toDate();
    return "${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}";
  }

  String formatAttachmentSize(dynamic value) {
    final bytes = value is int ? value : int.tryParse(value?.toString() ?? "");
    if (bytes == null || bytes <= 0) return "";
    if (bytes < 1024) return "$bytes B";
    if (bytes < 1024 * 1024) return "${(bytes / 1024).toStringAsFixed(1)} KB";
    return "${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB";
  }

  Widget buildAttachmentPreview(
    Map<String, dynamic> attachment,
    List<Map<String, dynamic>> messageAttachments,
    int attachmentIndex, {
    double imageWidth = 200,
    double imageHeight = 150,
  }) {
    final type = attachment["type"]?.toString() ?? "file";
    final url = attachment["url"]?.toString() ?? "";
    final fileName = attachment["fileName"]?.toString() ?? "Attachment";

    if (ChatImageGallery.isPreviewableImage(attachment)) {
      return GestureDetector(
        onTap: () {
          final gallery = ChatImageGallery.fromAttachments(
            messageAttachments,
            attachmentIndex,
          );
          if (gallery == null) return;
          showImageGallery(
            context,
            imageUrls: gallery.urls,
            initialIndex: gallery.initialIndex,
          );
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: AppCachedImage(
            imageUrl: url,
            width: imageWidth,
            height: imageHeight,
            fit: BoxFit.contain,
            memCacheWidth: 512,
            errorWidget: Container(
              width: imageWidth,
              height: imageHeight,
              alignment: Alignment.center,
              color: AppColors.surfaceAlt,
              child: const Icon(Icons.broken_image, color: AppColors.muted),
            ),
          ),
        ),
      );
    }

    if (type == "video") {
      return VideoMessagePreview(url: url);
    }

    final sizeLabel = formatAttachmentSize(attachment["size"]);
    return InkWell(
      onTap: () async {
        final uri = Uri.tryParse(url);
        if (uri == null) return;
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      },
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.blueprintLine),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.insert_drive_file_outlined, size: 26),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    fileName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (sizeLabel.isNotEmpty)
                    Text(
                      sizeLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.muted,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildMessageAttachments(List<Map<String, dynamic>> attachments) {
    if (attachments.isEmpty) return const SizedBox.shrink();
    return MobileChatMediaGallery(
      attachments: attachments,
      itemBuilder: (index, width, height) => buildAttachmentPreview(
        attachments[index],
        attachments,
        index,
        imageWidth: width,
        imageHeight: height,
      ),
    );
  }

  Widget buildPendingAttachments() {
    if (pendingAttachments.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < pendingAttachments.length; i++)
            InputChip(
              avatar: Icon(
                pendingAttachments[i].icon,
                size: 18,
                color: AppColors.navy,
              ),
              label: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Text(
                  pendingAttachments[i].fileName,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              onDeleted: isUploadingMedia
                  ? null
                  : () {
                      setState(() => pendingAttachments.removeAt(i));
                    },
            ),
        ],
      ),
    );
  }

  Widget buildComposerReplyPreview() {
    final draft = replyDraft;
    if (draft == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
        border: const Border(
          left: BorderSide(color: AppColors.greenDark, width: 4),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.reply, size: 18, color: AppColors.greenDark),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  draft.senderName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                Text(
                  draft.textPreview.isNotEmpty
                      ? draft.textPreview
                      : draft.attachmentPreview ?? "Attachment",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.muted),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: mobileStrings(context).cancelReply,
            icon: const Icon(Icons.close),
            onPressed: () => setState(() => replyDraft = null),
          ),
        ],
      ),
    );
  }

  Widget buildReplyQuote(Map<String, dynamic> data) {
    final sender = data["replyToSenderName"]?.toString().trim() ?? "";
    final text = data["replyToTextPreview"]?.toString().trim() ?? "";
    final attachment =
        data["replyToAttachmentPreview"]?.toString().trim() ?? "";
    if (sender.isEmpty && text.isEmpty && attachment.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(8),
        border: const Border(
          left: BorderSide(color: AppColors.greenDark, width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (sender.isNotEmpty)
            Text(
              sender,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
          Text(
            text.isNotEmpty ? text : attachment,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ],
      ),
    );
  }

  Widget buildForwardedLabel(Map<String, dynamic> data) {
    if (data["forwarded"] != true) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.forward, size: 14, color: AppColors.muted),
          const SizedBox(width: 4),
          Text(
            mobileStrings(context).forwarded,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.muted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  String formatDateLabel(DateTime date) {
    final now = DateTime.now();
    final diff = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(date.year, date.month, date.day)).inDays;

    if (diff == 0) return mobileStrings(context).today;
    if (diff == 1) return mobileStrings(context).yesterday;

    return "${date.day}.${date.month}.${date.year}";
  }

  List<Map<String, String>> contactPhones(Map<String, dynamic>? userData) {
    if (userData == null) return [];

    final contacts = <Map<String, String>>[];

    void addPhone(String label, dynamic value) {
      final phone = value?.toString().trim() ?? "";
      if (phone.isEmpty) return;
      if (contacts.any((item) => item["phone"] == phone)) return;

      contacts.add({"label": label, "phone": phone});
    }

    addPhone("Main phone", userData["phone"]);

    final extraPhones = userData["phones"];
    if (extraPhones is List) {
      for (var i = 0; i < extraPhones.length; i++) {
        addPhone("Phone ${i + 2}", extraPhones[i]);
      }
    }

    final contactPeople = userData["contacts"];
    if (contactPeople is List) {
      for (final contact in contactPeople) {
        if (contact is! Map) continue;
        final name = contact["name"]?.toString().trim();
        addPhone(
          name == null || name.isEmpty ? "Contact" : name,
          contact["phone"],
        );
      }
    }

    return contacts;
  }

  Future<void> callPhone(String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9+]'), "");
    if (cleanPhone.isEmpty) return;

    final uri = Uri(scheme: "tel", path: cleanPhone);
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);

    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotCall)),
      );
    }
  }

  Future<void> showCallOptions(
    BuildContext context,
    Map<String, dynamic>? userData,
  ) async {
    final phones = contactPhones(userData);

    if (phones.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(mobileStrings(context).noPhone)));
      return;
    }

    if (phones.length == 1) {
      await callPhone(phones.first["phone"]!);
      return;
    }

    await showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: phones.map((item) {
              return ListTile(
                leading: const Icon(Icons.call),
                title: Text(item["label"]!),
                subtitle: Text(item["phone"]!),
                onTap: () {
                  Navigator.pop(context);
                  callPhone(item["phone"]!);
                },
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Widget buildWebChat(BuildContext context, String uid) {
    return StreamBuilder<WebChatThreadData?>(
      stream: WebChatDataService().chatThread(widget.chatId, uid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final thread = snapshot.data;
        if (thread == null) {
          return Scaffold(
            appBar: AppBar(title: Text(mobileStrings(context).chat)),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      mobileStrings(context).chatLoadError,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: () => setState(() {}),
                      icon: const Icon(Icons.refresh),
                      label: Text(mobileStrings(context).tryAgain),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final chatData = thread.chatData;
        final userData = thread.profileData;
        final jobData = thread.jobData;
        final inactive = isChatInactive(chatData);
        final inactiveMessage = inactiveChatMessage(chatData);

        final isInternalTeamChat = chatData["type"] == "internal_team";
        final isTeamChat =
            chatData["type"] == "team" || chatData["teamId"] != null;
        final isWorker = uid == chatData["workerId"];
        final showTeamHeader =
            isInternalTeamChat ||
            (isTeamChat && uid == chatData["employerId"]?.toString());
        final otherUserId = showTeamHeader
            ? chatData["teamId"]
            : (isWorker
                  ? chatData["employerId"]
                  : chatData["workerId"] ?? otherParticipantId(chatData, uid));
        final isGenericDirectChat =
            !isTeamChat &&
            chatData["workerId"] == null &&
            chatData["employerId"] == null;
        final isOnline = showTeamHeader
            ? false
            : userData?["isOnline"] ?? false;
        final lastSeenRaw = userData?["lastSeen"];
        final Timestamp? lastSeen = lastSeenRaw is Timestamp
            ? lastSeenRaw
            : null;
        final typingWorker = chatData["typing_worker"] ?? false;
        final typingEmployer = chatData["typing_employer"] ?? false;
        final isTyping =
            !isInternalTeamChat &&
            (isWorker ? typingEmployer : typingWorker) &&
            isOnline;
        final name = isGenericDirectChat
            ? ChatService.directChatDisplayName(
                chatData: chatData,
                participantData: userData,
                jobData: jobData,
              )
            : ChatService.chatDisplayName(
                chatData: chatData,
                participantData: userData,
                jobData: jobData,
                currentUserIsWorker: isWorker,
                isInternalTeamChat: isInternalTeamChat,
                showTeamAvatar: showTeamHeader,
              );
        final messages = thread.messages;
        preloadImages(messages);
        markUnreadMessagesRead(messages, uid);

        return StroykaBackground(
          asset: AppAssets.backgroundWorkersCity,
          child: Scaffold(
            appBar: AppBar(
              titleSpacing: 4,
              title: InkWell(
                onTap: () => ChatProfileNavigationService.openFromChat(
                  context,
                  chatData: chatData,
                  currentUserId: uid,
                  preferTeamTarget: showTeamHeader,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 18),
                    ),
                    Text(
                      isTyping
                          ? mobileStrings(context).typing
                          : isOnline
                          ? mobileStrings(context).online
                          : formatLastSeen(lastSeen),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              actions: [
                if (!isInternalTeamChat)
                  IconButton(
                    tooltip: mobileStrings(context).call,
                    icon: const Icon(Icons.call),
                    onPressed: () => showCallOptions(context, userData),
                  ),
                IconButton(
                  tooltip: mobileStrings(context).reportChat,
                  icon: const Icon(Icons.flag_outlined),
                  onPressed: () => ReportService.showReportDialog(
                    context,
                    type: "chat",
                    againstUserId: isInternalTeamChat
                        ? null
                        : otherUserId?.toString(),
                    chatId: widget.chatId,
                    jobId: chatData["jobId"]?.toString(),
                  ),
                ),
              ],
            ),
            body: StroykaScreenBody(
              child: Column(
                children: [
                  Expanded(
                    child: messages.isEmpty
                        ? StroykaNotice(mobileStrings(context).noMessages)
                        : ListView.builder(
                            controller: scrollController,
                            reverse: true,
                            padding: const EdgeInsets.all(10),
                            itemCount: messages.length,
                            itemBuilder: (context, index) {
                              final doc = messages[index];
                              final data = doc.data();

                              final isMe = data["senderId"] == uid;
                              final type = data["type"] ?? "text";
                              final deletedForEveryone =
                                  data["deletedForEveryone"] == true;
                              final attachments = attachmentsFromMessage(data);
                              final text = data["text"]?.toString() ?? "";
                              final editedAt = data["editedAt"];
                              final isEdited =
                                  type == "text" && editedAt != null;

                              final ts = data["createdAt"] as Timestamp?;
                              final date = ts?.toDate();
                              final time = formatTime(ts);

                              bool showDate = index == messages.length - 1;

                              if (!showDate && index < messages.length - 1) {
                                final prev = messages[index + 1].data();
                                final prevDate =
                                    (prev["createdAt"] as Timestamp?)?.toDate();

                                if (date != null && prevDate != null) {
                                  showDate =
                                      date.day != prevDate.day ||
                                      date.month != prevDate.month ||
                                      date.year != prevDate.year;
                                }
                              }

                              final readBy = List<String>.from(
                                data["readBy"] ?? [],
                              );
                              final isRead = readBy.length > 1;

                              return Column(
                                children: [
                                  if (showDate && date != null)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      child: Text(
                                        formatDateLabel(date),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          shadows: [
                                            Shadow(
                                              blurRadius: 3,
                                              color: Colors.black,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  Align(
                                    alignment: isMe
                                        ? Alignment.centerRight
                                        : Alignment.centerLeft,
                                    child: GestureDetector(
                                      onLongPress: () => showMessageActions(
                                        message: doc,
                                        data: data,
                                        uid: uid,
                                      ),
                                      child: Container(
                                        margin: const EdgeInsets.symmetric(
                                          vertical: 4,
                                        ),
                                        padding:
                                            attachments.any(
                                              ChatImageGallery
                                                  .isPreviewableImage,
                                            )
                                            ? const EdgeInsets.all(4)
                                            : const EdgeInsets.all(12),
                                        constraints: const BoxConstraints(
                                          maxWidth: 260,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isMe
                                              ? AppColors.surfaceAlt
                                              : AppColors.surface,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            if (!deletedForEveryone)
                                              buildForwardedLabel(data),
                                            if (!deletedForEveryone)
                                              buildReplyQuote(data),
                                            if (deletedForEveryone)
                                              Text(
                                                mobileStrings(context)
                                                    .messageDeleted,
                                                style: const TextStyle(
                                                  fontStyle: FontStyle.italic,
                                                  color: AppColors.muted,
                                                ),
                                              ),
                                            if (!deletedForEveryone &&
                                                (attachments.isNotEmpty ||
                                                    (text.trim().isNotEmpty &&
                                                        type != "audio")))
                                              MobileChatMediaThenText(
                                                media: attachments.isEmpty
                                                    ? null
                                                    : buildMessageAttachments(
                                                        attachments,
                                                      ),
                                                text:
                                                    text.trim().isEmpty ||
                                                        type == "audio"
                                                    ? null
                                                    : _TextMessageContent(
                                                        text: text,
                                                        normalizeUrl:
                                                            normalizeUrl,
                                                      ),
                                              ),
                                            if (!deletedForEveryone &&
                                                type == "audio" &&
                                                (data["audioUrl"] != null ||
                                                    data["mediaUrl"] != null))
                                              AudioMessageBubble(
                                                url:
                                                    data["audioUrl"] ??
                                                    data["mediaUrl"],
                                              ),
                                            if (!deletedForEveryone &&
                                                type == "link" &&
                                                (data["url"] != null ||
                                                    data["text"] != null))
                                              InkWell(
                                                onTap: () async {
                                                  final raw =
                                                      data["url"] ??
                                                      data["text"];
                                                  final uri = normalizeUrl(
                                                    raw.toString(),
                                                  );
                                                  if (uri == null) return;
                                                  await launchUrl(
                                                    uri,
                                                    mode: LaunchMode
                                                        .externalApplication,
                                                  );
                                                },
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                      Icons.link,
                                                      size: 18,
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Flexible(
                                                      child: Text(
                                                        (data["url"] ??
                                                                data["text"])
                                                            .toString(),
                                                        style: const TextStyle(
                                                          decoration:
                                                              TextDecoration
                                                                  .underline,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            const SizedBox(height: 4),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (isEdited) ...[
                                                  Text(
                                                    mobileStrings(context)
                                                        .edited,
                                                    style: const TextStyle(
                                                      fontSize: 10,
                                                      color: AppColors.muted,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 4),
                                                ],
                                                Text(
                                                  time,
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                if (isMe)
                                                  Icon(
                                                    Icons.done_all,
                                                    size: 16,
                                                    color: isRead
                                                        ? AppColors.greenDark
                                                        : Colors.grey,
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                  ),
                  if (isTyping)
                    Padding(
                      padding: const EdgeInsets.only(left: 12, bottom: 6),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(mobileStrings(context).typing),
                      ),
                    ),
                  if (inactive)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Color.alphaBlend(
                          AppColors.warning.withValues(alpha: 0.10),
                          AppColors.surface,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.warning.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        inactiveMessage,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  SafeArea(
                    child: Container(
                      color: AppColors.navy,
                      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isUploadingMedia)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 8),
                              child: LinearProgressIndicator(),
                            ),
                          buildComposerReplyPreview(),
                          buildPendingAttachments(),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              IconButton.filled(
                                style: IconButton.styleFrom(
                                  backgroundColor: AppColors.action,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.add),
                                onPressed: isUploadingMedia || inactive
                                    ? null
                                    : showAttachmentMenu,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: controller,
                                  onChanged: handleTypingChanged,
                                  keyboardType: TextInputType.multiline,
                                  textInputAction: TextInputAction.newline,
                                  minLines: 1,
                                  maxLines: 6,
                                  decoration: InputDecoration(
                                    hintText: mobileStrings(context)
                                        .typeMessage,
                                    filled: true,
                                    fillColor: Colors.white,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  isRecording ? Icons.stop_circle : Icons.mic,
                                  color: isRecording
                                      ? Colors.red
                                      : Colors.white,
                                ),
                                onPressed: isUploadingMedia || inactive
                                    ? null
                                    : toggleRecording,
                              ),
                              IconButton.filled(
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.white70,
                                  foregroundColor: AppColors.navy,
                                ),
                                icon: const Icon(Icons.send),
                                onPressed: isUploadingMedia || inactive
                                    ? null
                                    : sendMessage,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return Scaffold(
        body: Center(child: Text(mobileStrings(context).notLoggedIn)),
      );
    }

    final uid = user.uid;

    if (kIsWeb) {
      return buildWebChat(context, uid);
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: _watchDocument('chats/${widget.chatId}'),
      builder: (context, chatSnapshot) {
        if (!chatSnapshot.hasData || !chatSnapshot.data!.exists) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final chatData = chatSnapshot.data!.data() as Map<String, dynamic>;
        final inactive = isChatInactive(chatData);
        final inactiveMessage = inactiveChatMessage(chatData);

        final isInternalTeamChat = chatData["type"] == "internal_team";
        final isTeamChat =
            chatData["type"] == "team" || chatData["teamId"] != null;
        final isWorker = uid == chatData["workerId"];
        final showTeamHeader =
            isInternalTeamChat ||
            (isTeamChat && uid == chatData["employerId"]?.toString());
        final otherUserId = showTeamHeader
            ? chatData["teamId"]
            : (isWorker
                  ? chatData["employerId"]
                  : chatData["workerId"] ?? otherParticipantId(chatData, uid));
        final otherProfileId = otherUserId?.toString() ?? "__missing_profile__";
        final profileCollection = showTeamHeader ? "teams" : "public_profiles";
        final jobId = chatData["jobId"]?.toString();

        return StreamBuilder<DocumentSnapshot>(
          stream: _watchDocument('$profileCollection/$otherProfileId'),
          builder: (context, userSnapshot) {
            final userData = userSnapshot.data?.data() as Map<String, dynamic>?;

            final isOnline = showTeamHeader
                ? false
                : userData?["isOnline"] ?? false;

            final lastSeenRaw = userData?["lastSeen"];
            final Timestamp? lastSeen = lastSeenRaw is Timestamp
                ? lastSeenRaw
                : null;

            final typingWorker = chatData["typing_worker"] ?? false;
            final typingEmployer = chatData["typing_employer"] ?? false;
            final isTyping =
                !isInternalTeamChat &&
                (isWorker ? typingEmployer : typingWorker) &&
                isOnline;

            return StreamBuilder<DocumentSnapshot>(
              stream: jobId == null || jobId.isEmpty
                  ? null
                  : _watchDocument('jobs/$jobId'),
              builder: (context, jobSnapshot) {
                final jobData =
                    jobSnapshot.data?.data() as Map<String, dynamic>?;
                final isGenericDirectChat =
                    !isTeamChat &&
                    chatData["workerId"] == null &&
                    chatData["employerId"] == null;
                final name = isGenericDirectChat
                    ? ChatService.directChatDisplayName(
                        chatData: chatData,
                        participantData: userData,
                        jobData: jobData,
                      )
                    : ChatService.chatDisplayName(
                        chatData: chatData,
                        participantData: userData,
                        jobData: jobData,
                        currentUserIsWorker: isWorker,
                        isInternalTeamChat: isInternalTeamChat,
                        showTeamAvatar: showTeamHeader,
                      );

                return StroykaBackground(
                  asset: AppAssets.backgroundWorkersCity,
                  child: Scaffold(
                    appBar: AppBar(
                      titleSpacing: 4,
                      title: InkWell(
                        onTap: () => ChatProfileNavigationService.openFromChat(
                          context,
                          chatData: chatData,
                          currentUserId: uid,
                          preferTeamTarget: showTeamHeader,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 18),
                            ),
                            Text(
                              isTyping
                                  ? mobileStrings(context).typing
                                  : isOnline
                                  ? mobileStrings(context).online
                                  : formatLastSeen(lastSeen),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      actions: [
                        if (!isInternalTeamChat)
                          IconButton(
                            tooltip: mobileStrings(context).call,
                            icon: const Icon(Icons.call),
                            onPressed: () => showCallOptions(context, userData),
                          ),
                        IconButton(
                          tooltip: mobileStrings(context).reportChat,
                          icon: const Icon(Icons.flag_outlined),
                          onPressed: () => ReportService.showReportDialog(
                            context,
                            type: "chat",
                            againstUserId: isInternalTeamChat
                                ? null
                                : otherUserId?.toString(),
                            chatId: widget.chatId,
                            jobId: chatData["jobId"]?.toString(),
                          ),
                        ),
                      ],
                    ),
                    body: StroykaScreenBody(
                      child: Column(
                        children: [
                          Expanded(
                            child: StreamBuilder<QuerySnapshot>(
                              stream: _watchMessages(),
                              builder: (context, snapshot) {
                                if (!snapshot.hasData) {
                                  return const Center(
                                    child: CircularProgressIndicator(),
                                  );
                                }

                                final messages = snapshot.data!.docs.where((
                                  doc,
                                ) {
                                  final data =
                                      doc.data() as Map<String, dynamic>;
                                  final hiddenFor = List<String>.from(
                                    data["hiddenFor"] ?? [],
                                  );
                                  return !hiddenFor.contains(uid);
                                }).toList();
                                preloadImages(messages);
                                markUnreadMessagesRead(messages, uid);

                                return ListView.builder(
                                  controller: scrollController,
                                  reverse: true,
                                  padding: const EdgeInsets.all(10),
                                  itemCount: messages.length,
                                  itemBuilder: (context, index) {
                                    final doc = messages[index];
                                    final data =
                                        doc.data() as Map<String, dynamic>;

                                    final isMe = data["senderId"] == uid;
                                    final type = data["type"] ?? "text";
                                    final deletedForEveryone =
                                        data["deletedForEveryone"] == true;
                                    final attachments = attachmentsFromMessage(
                                      data,
                                    );
                                    final text = data["text"]?.toString() ?? "";
                                    final editedAt = data["editedAt"];
                                    final isEdited =
                                        type == "text" && editedAt != null;

                                    final ts = data["createdAt"] as Timestamp?;
                                    final date = ts?.toDate();
                                    final time = formatTime(ts);

                                    bool showDate =
                                        index == messages.length - 1;

                                    if (!showDate &&
                                        index < messages.length - 1) {
                                      final prev =
                                          messages[index + 1].data()
                                              as Map<String, dynamic>;
                                      final prevDate =
                                          (prev["createdAt"] as Timestamp?)
                                              ?.toDate();

                                      if (date != null && prevDate != null) {
                                        showDate =
                                            date.day != prevDate.day ||
                                            date.month != prevDate.month ||
                                            date.year != prevDate.year;
                                      }
                                    }

                                    final readBy = List<String>.from(
                                      data["readBy"] ?? [],
                                    );
                                    final isRead = readBy.length > 1;

                                    return Column(
                                      children: [
                                        if (showDate && date != null)
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 10,
                                            ),
                                            child: Text(
                                              formatDateLabel(date),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                shadows: [
                                                  Shadow(
                                                    blurRadius: 3,
                                                    color: Colors.black,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        Align(
                                          alignment: isMe
                                              ? Alignment.centerRight
                                              : Alignment.centerLeft,
                                          child: GestureDetector(
                                            onLongPress: () =>
                                                showMessageActions(
                                                  message: doc,
                                                  data: data,
                                                  uid: uid,
                                                ),
                                            child: Container(
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 4,
                                                  ),
                                              padding:
                                                  attachments.any(
                                                    ChatImageGallery
                                                        .isPreviewableImage,
                                                  )
                                                  ? const EdgeInsets.all(4)
                                                  : const EdgeInsets.all(12),
                                              constraints: const BoxConstraints(
                                                maxWidth: 260,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isMe
                                                    ? AppColors.surfaceAlt
                                                    : AppColors.surface,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.end,
                                                children: [
                                                  if (!deletedForEveryone)
                                                    buildForwardedLabel(data),
                                                  if (!deletedForEveryone)
                                                    buildReplyQuote(data),
                                                  if (deletedForEveryone)
                                                    Text(
                                                      mobileStrings(context)
                                                          .messageDeleted,
                                                      style: const TextStyle(
                                                        fontStyle:
                                                            FontStyle.italic,
                                                        color: AppColors.muted,
                                                      ),
                                                    ),
                                                  if (!deletedForEveryone &&
                                                      (attachments.isNotEmpty ||
                                                          (text
                                                                  .trim()
                                                                  .isNotEmpty &&
                                                              type != "audio")))
                                                    MobileChatMediaThenText(
                                                      media: attachments.isEmpty
                                                          ? null
                                                          : buildMessageAttachments(
                                                              attachments,
                                                            ),
                                                      text:
                                                          text.trim().isEmpty ||
                                                              type == "audio"
                                                          ? null
                                                          : _TextMessageContent(
                                                              text: text,
                                                              normalizeUrl:
                                                                  normalizeUrl,
                                                            ),
                                                    ),
                                                  if (!deletedForEveryone &&
                                                      type == "audio" &&
                                                      (data["audioUrl"] !=
                                                              null ||
                                                          data["mediaUrl"] !=
                                                              null))
                                                    AudioMessageBubble(
                                                      url:
                                                          data["audioUrl"] ??
                                                          data["mediaUrl"],
                                                    ),
                                                  if (!deletedForEveryone &&
                                                      type == "link" &&
                                                      (data["url"] != null ||
                                                          data["text"] != null))
                                                    InkWell(
                                                      onTap: () async {
                                                        final raw =
                                                            data["url"] ??
                                                            data["text"];
                                                        final uri =
                                                            normalizeUrl(
                                                              raw.toString(),
                                                            );
                                                        if (uri == null) return;
                                                        await launchUrl(
                                                          uri,
                                                          mode: LaunchMode
                                                              .externalApplication,
                                                        );
                                                      },
                                                      child: Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          const Icon(
                                                            Icons.link,
                                                            size: 18,
                                                          ),
                                                          const SizedBox(
                                                            width: 6,
                                                          ),
                                                          Flexible(
                                                            child: Text(
                                                              (data["url"] ??
                                                                      data["text"])
                                                                  .toString(),
                                                              style: const TextStyle(
                                                                decoration:
                                                                    TextDecoration
                                                                        .underline,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  const SizedBox(height: 4),
                                                  Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      if (isEdited) ...[
                                                        Text(
                                                          mobileStrings(context)
                                                              .edited,
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 10,
                                                                color:
                                                                    Colors.grey,
                                                              ),
                                                        ),
                                                        const SizedBox(
                                                          width: 4,
                                                        ),
                                                      ],
                                                      Text(
                                                        time,
                                                        style: const TextStyle(
                                                          fontSize: 10,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      if (isMe)
                                                        Icon(
                                                          Icons.done_all,
                                                          size: 16,
                                                          color: isRead
                                                              ? AppColors
                                                                    .greenDark
                                                              : Colors.grey,
                                                        ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                          if (isTyping)
                            Padding(
                              padding: const EdgeInsets.only(
                                left: 12,
                                bottom: 6,
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(mobileStrings(context).typing),
                              ),
                            ),
                          if (inactive)
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Color.alphaBlend(
                                  AppColors.warning.withValues(alpha: 0.10),
                                  AppColors.surface,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: AppColors.warning.withValues(
                                    alpha: 0.4,
                                  ),
                                ),
                              ),
                              child: Text(
                                inactiveMessage,
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          SafeArea(
                            child: Container(
                              color: AppColors.navy,
                              padding: const EdgeInsets.fromLTRB(
                                10,
                                10,
                                10,
                                10,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isUploadingMedia)
                                    const Padding(
                                      padding: EdgeInsets.only(bottom: 8),
                                      child: LinearProgressIndicator(),
                                    ),
                                  buildComposerReplyPreview(),
                                  buildPendingAttachments(),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      IconButton.filled(
                                        style: IconButton.styleFrom(
                                          backgroundColor: AppColors.action,
                                          foregroundColor: Colors.white,
                                        ),
                                        icon: const Icon(Icons.add),
                                        onPressed: isUploadingMedia || inactive
                                            ? null
                                            : showAttachmentMenu,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextField(
                                          controller: controller,
                                          onChanged: handleTypingChanged,
                                          keyboardType: TextInputType.multiline,
                                          textInputAction:
                                              TextInputAction.newline,
                                          minLines: 1,
                                          maxLines: 6,
                                          decoration: InputDecoration(
                                            hintText: mobileStrings(context)
                                                .typeMessage,
                                            filled: true,
                                            fillColor: Colors.white,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 16,
                                                  vertical: 12,
                                                ),
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        icon: Icon(
                                          isRecording
                                              ? Icons.stop_circle
                                              : Icons.mic,
                                          color: isRecording
                                              ? Colors.red
                                              : Colors.white,
                                        ),
                                        onPressed: isUploadingMedia || inactive
                                            ? null
                                            : toggleRecording,
                                      ),
                                      IconButton.filled(
                                        style: IconButton.styleFrom(
                                          backgroundColor: Colors.white70,
                                          foregroundColor: AppColors.navy,
                                        ),
                                        icon: const Icon(Icons.send),
                                        onPressed: isUploadingMedia || inactive
                                            ? null
                                            : sendMessage,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _ReplyDraft {
  final String messageId;
  final String chatId;
  final String senderId;
  final String senderName;
  final String textPreview;
  final String? attachmentPreview;

  const _ReplyDraft({
    required this.messageId,
    required this.chatId,
    required this.senderId,
    required this.senderName,
    required this.textPreview,
    this.attachmentPreview,
  });
}

class _ForwardRecipient {
  final String id;
  final String name;
  final String subtitle;
  final String role;
  final String phone;
  final String? avatarUrl;
  final String? existingChatId;
  final List<String> memberIds;
  final IconData icon;

  const _ForwardRecipient({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.role,
    this.phone = "",
    this.avatarUrl,
    this.existingChatId,
    this.memberIds = const [],
    this.icon = Icons.person_outline,
  });
}

class _PendingChatAttachment {
  final String type;
  final String fileName;
  final String? path;
  final Uint8List? bytes;
  final int? size;
  final String? mimeType;

  const _PendingChatAttachment({
    required this.type,
    required this.fileName,
    this.path,
    this.bytes,
    this.size,
    this.mimeType,
  });

  String get extension {
    final parts = fileName.split(".");
    if (parts.length > 1 && parts.last.trim().isNotEmpty) {
      return parts.last.toLowerCase();
    }
    if (type == "image") return "jpg";
    if (type == "video") return "mp4";
    return "bin";
  }

  IconData get icon {
    if (type == "image") return Icons.image_outlined;
    if (type == "video") return Icons.videocam_outlined;
    return Icons.insert_drive_file_outlined;
  }
}

class _TextMessageContent extends StatelessWidget {
  final String text;
  final Uri? Function(String text) normalizeUrl;

  const _TextMessageContent({required this.text, required this.normalizeUrl});

  @override
  Widget build(BuildContext context) {
    final uri = normalizeUrl(text);
    if (uri == null) return Text(text);

    return InkWell(
      onTap: () => launchUrl(uri, mode: LaunchMode.externalApplication),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.link, size: 18),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(decoration: TextDecoration.underline),
            ),
          ),
        ],
      ),
    );
  }
}

class AudioMessageBubble extends StatefulWidget {
  final String url;

  const AudioMessageBubble({super.key, required this.url});

  @override
  State<AudioMessageBubble> createState() => _AudioMessageBubbleState();
}

class _AudioMessageBubbleState extends State<AudioMessageBubble> {
  final player = AudioPlayer();
  bool isPlaying = false;

  @override
  void initState() {
    super.initState();
    player.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          isPlaying = false;
        });
      }
    });
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  Future<void> togglePlayback() async {
    if (isPlaying) {
      await player.pause();
      setState(() {
        isPlaying = false;
      });
      return;
    }

    await player.play(UrlSource(widget.url));
    setState(() {
      isPlaying = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: togglePlayback,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isPlaying ? Icons.pause_circle : Icons.play_circle, size: 28),
          const SizedBox(width: 8),
          Text(mobileStrings(context).voiceMessage),
        ],
      ),
    );
  }
}

class VideoMessagePreview extends StatefulWidget {
  final String url;

  const VideoMessagePreview({super.key, required this.url});

  @override
  State<VideoMessagePreview> createState() => _VideoMessagePreviewState();
}

class _VideoMessagePreviewState extends State<VideoMessagePreview> {
  late final VideoPlayerController controller;
  bool initialized = false;

  @override
  void initState() {
    super.initState();
    controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) {
        if (mounted) {
          setState(() {
            initialized = true;
          });
        }
      });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> togglePlayback() async {
    if (!initialized) return;

    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }

    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!initialized) {
      return Container(
        width: 200,
        height: 120,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(strokeWidth: 2),
      );
    }

    return GestureDetector(
      onTap: togglePlayback,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 200,
            child: AspectRatio(
              aspectRatio: controller.value.aspectRatio,
              child: VideoPlayer(controller),
            ),
          ),
          if (!controller.value.isPlaying)
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.play_arrow, color: Colors.white),
            ),
        ],
      ),
    );
  }
}
