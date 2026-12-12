import 'package:cloud_firestore/cloud_firestore.dart';

Query<Map<String, dynamic>> chatsForParticipant(
  FirebaseFirestore firestore,
  String uid,
) {
  return firestore
      .collection('chats')
      .where(
        Filter.or(
          Filter('workerId', isEqualTo: uid),
          Filter('employerId', isEqualTo: uid),
          Filter('senderId', isEqualTo: uid),
          Filter('receiverId', isEqualTo: uid),
          Filter('targetProfileId', isEqualTo: uid),
          Filter('participants', arrayContains: uid),
          Filter('participantIds', arrayContains: uid),
          Filter('members', arrayContains: uid),
          Filter('userIds', arrayContains: uid),
        ),
      );
}

bool chatIsUnread(Map<String, dynamic> data, String uid) {
  final unread = data['unreadFor'];
  final hidden = data['hiddenForUsers'];
  return unread is List &&
      unread.contains(uid) &&
      (hidden is! List || !hidden.contains(uid));
}
