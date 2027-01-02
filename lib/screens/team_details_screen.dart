import '../l10n/mobile_strings.dart';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/chat_service.dart';
import '../services/profile_communication_service.dart';
import '../services/safe_profile_service.dart';
import '../services/stroyka_action_feedback.dart';
import '../widgets/app_photo_grid_gallery.dart';
import '../widgets/phone_link.dart';
import '../theme/app_theme.dart';
import '../theme/stroyka_background.dart';
import 'chat_screen.dart';
import 'worker_profile_screen.dart';

class TeamDetailsScreen extends StatefulWidget {
  final String teamId;
  final Map<String, dynamic> teamData;
  final bool showInternalChat;

  const TeamDetailsScreen({
    super.key,
    required this.teamId,
    required this.teamData,
    this.showInternalChat = true,
  });

  @override
  State<TeamDetailsScreen> createState() => _TeamDetailsScreenState();
}

class _TeamDetailsScreenState extends State<TeamDetailsScreen> {
  final picker = ImagePicker();
  bool uploadingTeamPortfolio = false;
  bool addingMember = false;
  bool deletingTeam = false;
  bool teamDeletedLocally = false;
  String viewerRole = "worker";
  String? localAvatarUrl;
  String? localHeaderImageUrl;

  String? get currentUserId => FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    loadViewerRole();
  }

  Future<void> loadViewerRole() async {
    final uid = currentUserId;
    if (uid == null || uid.isEmpty) return;

    final snap =
        await FirebaseFirestore.instance.collection("users").doc(uid).get();
    if (!mounted) return;
    setState(() {
      viewerRole = snap.data()?["role"]?.toString().toLowerCase() ?? "worker";
    });
  }

  List<String> memberIdsFrom(dynamic value) {
    if (value is! List) return [];

    return value
        .map((item) {
          if (item is String) return item;
          if (item is Map) return item["userId"]?.toString();
          return null;
        })
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
  }

  bool canEditTeam(Map<String, dynamic> team, List<String> members) {
    return isTeamLeader(team);
  }

  bool isTeamLeader(Map<String, dynamic> team) {
    final uid = currentUserId;
    if (uid == null || uid.isEmpty) return false;
    return team["ownerId"] == uid || team["createdBy"] == uid;
  }

  bool isTeamMember(List<String> members) {
    final uid = currentUserId;
    if (uid == null || uid.isEmpty) return false;
    return members.contains(uid);
  }

  Future<bool> confirmAction({
    required String title,
    required String message,
    required String confirmText,
    bool destructive = true,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(mobileStrings(context).cancel),
          ),
          ElevatedButton(
            style: destructive
                ? ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  )
                : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmText),
          ),
        ],
      ),
    );

    return result == true;
  }

  Future<void> updateTeamDescription(String currentDescription) async {
    final controller = TextEditingController(text: currentDescription);

    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(mobileStrings(context).teamDescription),
          content: TextField(
            controller: controller,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: mobileStrings(context).description,
              hintText: mobileStrings(context).teamSkillsHint,
              border: const StroykaInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(mobileStrings(context).cancel),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: Text(mobileStrings(context).save),
            ),
          ],
        );
      },
    );

    controller.dispose();
    if (result == null) return;

    await FirebaseFirestore.instance
        .collection("teams")
        .doc(widget.teamId)
        .set({"description": result}, SetOptions(merge: true));
  }

  Future<void> updateTeamAvatar() async {
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    if (!mounted) return;

    final cropped = await showDialog<File>(
      context: context,
      barrierDismissible: false,
      builder: (_) => TeamAvatarCropDialog(imageFile: File(picked.path)),
    );
    if (cropped == null) return;

    final ref = FirebaseStorage.instance.ref().child(
        "team_avatars/${widget.teamId}_${DateTime.now().millisecondsSinceEpoch}.png");

    await ref.putFile(
      cropped,
      SettableMetadata(contentType: "image/png"),
    );
    final url = await ref.getDownloadURL();

    await FirebaseFirestore.instance
        .collection("teams")
        .doc(widget.teamId)
        .set({
      "avatarUrl": url,
      "photo": url,
    }, SetOptions(merge: true));
    if (mounted) setState(() => localAvatarUrl = url);
  }

  Future<void> updateTeamBackground() async {
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final ref = FirebaseStorage.instance
          .ref()
          .child("team_avatars/${widget.teamId}_header_$timestamp.png");

      await ref.putFile(
        File(picked.path),
        SettableMetadata(contentType: picked.mimeType ?? "image/png"),
      );
      final url = await ref.getDownloadURL();

      await FirebaseFirestore.instance
          .collection("teams")
          .doc(widget.teamId)
          .set({
        "headerImageUrl": url,
        "profileHeaderImage": url,
        "headerImage": url,
        "backgroundUrl": url,
        "backgroundImage": url,
        "updatedAt": FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (mounted) setState(() => localHeaderImageUrl = url);
    } catch (error) {
      debugPrint("TEAM BACKGROUND UPDATE FAILED: $error");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).teamBackgroundError)),
      );
    }
  }

  Future<void> addTeamPortfolioImages() async {
    if (uploadingTeamPortfolio) return;

    try {
      final picked = await picker.pickMultiImage();
      if (picked.isEmpty) return;

      setState(() => uploadingTeamPortfolio = true);

      final batch = FirebaseFirestore.instance.batch();
      final portfolioRef = FirebaseFirestore.instance
          .collection("teams")
          .doc(widget.teamId)
          .collection("portfolio");

      for (final image in picked) {
        final ref = FirebaseStorage.instance.ref().child(
            "team_portfolio/${widget.teamId}/${DateTime.now().millisecondsSinceEpoch}_${image.name}");

        await ref.putFile(File(image.path));
        final url = await ref.getDownloadURL();
        batch.set(portfolioRef.doc(), {
          "image": url,
          "imageUrl": url,
          "createdAt": FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
    } catch (e) {
      debugPrint("TEAM PORTFOLIO UPLOAD ERROR: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).teamPhotosError)),
      );
    } finally {
      if (mounted) setState(() => uploadingTeamPortfolio = false);
    }
  }

  Future<Map<String, dynamic>?> findWorker(String query) async {
    final text = query.trim();
    if (text.isEmpty) return null;
    final result = await FirebaseFunctions.instance
        .httpsCallable('resolveTeamWorker')
        .call({'teamId': widget.teamId, 'query': text});
    final value = result.data;
    if (value is! Map) return null;
    final worker = Map<String, dynamic>.from(value);
    if (worker['data'] is Map) {
      worker['data'] = Map<String, dynamic>.from(worker['data'] as Map);
    }
    return worker;
  }

  Future<void> addMember(List<String> currentMembers) async {
    if (addingMember) return;
    if (!mounted) return;

    final query = await showDialog<String?>(
      context: context,
      builder: (_) => const _AddTeamMemberDialog(),
    );

    final searchText = query?.trim() ?? "";
    if (!mounted || searchText.isEmpty) return;

    setState(() => addingMember = true);

    try {
      final worker = await findWorker(searchText);
      if (!mounted) return;

      if (worker == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mobileStrings(context).workerNotFound)),
        );
        return;
      }

      final workerId = worker["id"]?.toString() ?? "";
      final workerData = worker["data"] as Map<String, dynamic>? ?? {};
      if (workerId.isEmpty || workerData["role"] != "worker") {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mobileStrings(context).onlyWorkers)),
        );
        return;
      }

      final teamRef =
          FirebaseFirestore.instance.collection("teams").doc(widget.teamId);
      final teamSnap = await teamRef.get();
      if (!mounted) return;

      final latestMembers = teamSnap.exists
          ? memberIdsFrom(teamSnap.data()?["members"])
          : currentMembers;

      if (latestMembers.contains(workerId)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mobileStrings(context).alreadyInTeam)),
        );
        return;
      }

      await teamRef.set({
        "members": [...latestMembers, workerId],
        "memberStatuses.$workerId": "active",
        "updatedAt": FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (!mounted) return;
      StroykaActionFeedback.showSuccess(
        context,
        semanticLabel: mobileStrings(context).teamMemberAdded,
      );
    } catch (e) {
      debugPrint("ADD TEAM MEMBER ERROR: $e");
      if (!mounted) return;
      StroykaActionFeedback.showError(
        context,
        message: mobileStrings(context).couldNotAddTeamMember,
        semanticLabel: mobileStrings(context).couldNotAddTeamMember,
      );
    } finally {
      if (mounted) setState(() => addingMember = false);
    }
  }

  Future<void> messageMember(String userId) async {
    await ProfileCommunicationService.openDirectProfileChat(
      context: context,
      targetUserId: userId,
      targetRole: "worker",
    );
  }

  Future<void> removeMember(String userId, String userName) async {
    final uid = currentUserId;
    if (uid == null || uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotManageTeam)),
      );
      return;
    }

    if (uid == userId) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mobileStrings(context).leaderCannotRemoveSelf),
        ),
      );
      return;
    }

    final teamRef =
        FirebaseFirestore.instance.collection("teams").doc(widget.teamId);
    final snap = await teamRef.get();
    if (!mounted) return;

    if (!snap.exists) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).teamUnavailable)),
      );
      return;
    }

    final data = snap.data() ?? <String, dynamic>{};
    if (!isTeamLeader(data)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mobileStrings(context).onlyLeaderManages),
        ),
      );
      return;
    }

    final latestMembers = memberIdsFrom(data["members"]);
    if (!latestMembers.contains(userId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).workerNotInTeam)),
      );
      return;
    }

    final confirmed = await confirmAction(
      title: mobileStrings(context).removeFromTeam,
      message: mobileStrings(context).removeWorkerConfirm,
      confirmText: mobileStrings(context).yes,
    );
    if (!confirmed) return;
    if (!mounted) return;

    try {
      final members = latestMembers
        ..removeWhere((memberId) => memberId == userId);

      await teamRef.set({
        "members": members,
        "memberCount": members.length,
        "memberStatuses.$userId": FieldValue.delete(),
        "membersStatus.$userId": FieldValue.delete(),
        "updatedAt": FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;
      StroykaActionFeedback.showSuccess(
        context,
        semanticLabel: mobileStrings(context).workerRemoved,
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;
      final message = e.code == "permission-denied"
          ? "Only the team leader can manage team members."
          : "Could not remove worker from team.";
      StroykaActionFeedback.showError(
        context,
        message: message,
        semanticLabel: mobileStrings(context).couldNotRemoveWorker,
      );
    } catch (_) {
      if (!mounted) return;
      StroykaActionFeedback.showError(
        context,
        message: mobileStrings(context).couldNotRemoveWorkerVariant,
        semanticLabel: mobileStrings(context).couldNotRemoveWorker,
      );
    }
  }

  Future<void> leaveTeam(
      Map<String, dynamic> team, List<String> members) async {
    final uid = currentUserId;
    if (uid == null || uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotManageTeam)),
      );
      return;
    }

    if (isTeamLeader(team)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mobileStrings(context).leaderShouldDelete),
        ),
      );
      return;
    }

    final confirmed = await confirmAction(
      title: mobileStrings(context).leaveTeam,
      message: mobileStrings(context).leaveTeamConfirm,
      confirmText: mobileStrings(context).leave,
    );
    if (!confirmed) return;

    final updatedMembers = [...members]
      ..removeWhere((memberId) => memberId == uid);

    await FirebaseFirestore.instance
        .collection("teams")
        .doc(widget.teamId)
        .set({
      "members": updatedMembers,
      "memberStatuses.$uid": FieldValue.delete(),
      "updatedAt": FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(content: Text(mobileStrings(context).youLeftTeam)),
    );
  }

  Future<void> deleteTeam() async {
    if (deletingTeam) return;

    final confirmed = await confirmAction(
      title: mobileStrings(context).deleteTeam,
      message: mobileStrings(context).deleteTeamConfirm,
      confirmText: mobileStrings(context).delete,
    );
    if (!confirmed) return;

    if (!mounted) return;
    setState(() => deletingTeam = true);

    try {
      final firestore = FirebaseFirestore.instance;
      final teamRef = firestore.collection("teams").doc(widget.teamId);
      final portfolio = await teamRef.collection("portfolio").get();
      final batch = firestore.batch();

      for (final doc in portfolio.docs) {
        batch.delete(doc.reference);
      }
      batch.delete(teamRef);

      await batch.commit();

      if (!mounted) return;
      setState(() => teamDeletedLocally = true);
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop(true);
      messenger.showSnackBar(
        SnackBar(content: Text(mobileStrings(context).teamDeleted)),
      );
    } catch (e) {
      debugPrint("DELETE TEAM ERROR: $e");
      if (!mounted) return;
      setState(() => deletingTeam = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotDeleteTeam)),
      );
    }
  }

  Future<void> openInternalChat(
    String teamName,
    List<String> members,
  ) async {
    final chatId = await ChatService.getOrCreateInternalTeamChat(
      teamId: widget.teamId,
      teamName: teamName,
      members: members,
    );

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(chatId: chatId),
      ),
    );
  }

  Widget buildTeamPortfolio(bool canEdit) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection("teams")
          .doc(widget.teamId)
          .collection("portfolio")
          .orderBy("createdAt", descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        final photos = snapshot.data?.docs ?? [];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    mobileStrings(context).teamPortfolio,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                if (canEdit)
                  IconButton(
                    tooltip: mobileStrings(context).addPhoto,
                    icon: const Icon(Icons.add_a_photo),
                    onPressed:
                        uploadingTeamPortfolio ? null : addTeamPortfolioImages,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (uploadingTeamPortfolio)
              const LinearProgressIndicator()
            else if (!snapshot.hasData)
              const LinearProgressIndicator()
            else if (photos.isEmpty)
              Text(mobileStrings(context).noTeamPortfolio)
            else
              AppPhotoGridGallery(
                imageUrls: photos
                    .map((doc) => doc.data() as Map<String, dynamic>)
                    .map((data) =>
                        (data["imageUrl"] ?? data["image"])?.toString() ?? "")
                    .toList(),
              ),
          ],
        );
      },
    );
  }

  Widget buildMemberCard(
    BuildContext context,
    String memberId,
    bool canRemove,
    bool isLeader,
  ) {
    return FutureBuilder<DocumentSnapshot>(
      future: SafeProfileService().profile(memberId).get(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return ListTile(title: Text(mobileStrings(context).loading));
        }

        final user = snapshot.data!.data() as Map<String, dynamic>?;
        final status = user?["status"]?.toString().trim().toLowerCase() ?? "";
        if (user == null ||
            user["deleted"] == true ||
            user["accountDeleted"] == true ||
            user["active"] == false ||
            status == "deleted") {
          return const SizedBox.shrink();
        }
        final userName = user["name"] ?? "User";
        final trade = user["trade"] ?? "";
        final photo = user["photo"];
        final phone = user["phone"]?.toString();

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 6,
                offset: const Offset(0, 2),
              )
            ],
          ),
          child: ListTile(
            leading: StroykaAvatar(
              imageUrl: photo?.toString(),
              fallbackIcon: Icons.person,
              size: 54,
            ),
            title: Text(userName),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (trade.toString().isNotEmpty) Text(trade.toString()),
                if (phone != null && phone.isNotEmpty)
                  PhoneLink(
                    phone: phone,
                    compact: true,
                  ),
              ],
            ),
            trailing: canRemove
                ? PopupMenuButton<String>(
                    tooltip: mobileStrings(context).memberActions,
                    icon: const Icon(Icons.more_vert),
                    onSelected: (value) {
                      if (value == "message") {
                        messageMember(memberId);
                      }
                      if (value == "remove") {
                        removeMember(memberId, userName.toString());
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: "message",
                        child: Row(
                          children: [
                            const Icon(Icons.chat_bubble_outline),
                            const SizedBox(width: 10),
                            Text(mobileStrings(context).message),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: "remove",
                        child: Row(
                          children: [
                            const Icon(Icons.person_remove_outlined),
                            const SizedBox(width: 10),
                            Text(mobileStrings(context).removeFromTeam),
                          ],
                        ),
                      ),
                    ],
                  )
                : isLeader
                    ? Chip(label: Text(mobileStrings(context).teamLeader))
                    : null,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => WorkerProfileScreen(
                    userId: memberId,
                    openedFrom: "team",
                    returnToTeamId: widget.teamId,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection("teams")
          .doc(widget.teamId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasData && !snapshot.data!.exists) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !teamDeletedLocally && Navigator.canPop(context)) {
              Navigator.pop(context, true);
            }
          });
          return Scaffold(
            body: Center(child: Text(mobileStrings(context).teamDeleted)),
          );
        }

        final liveData = snapshot.data?.data() as Map<String, dynamic>?;
        final team = liveData ?? widget.teamData;
        final members = memberIdsFrom(team["members"]);
        final name = team["name"]?.toString() ?? "Team";
        final description =
            (team["description"] ?? team["bio"])?.toString().trim() ?? "";
        final avatar = localAvatarUrl ??
            team["avatarUrl"] ??
            team["photo"] ??
            team["logo"];
        final headerImage = localHeaderImageUrl ??
            team["profileHeaderImage"] ??
            team["headerImageUrl"] ??
            team["headerImage"] ??
            team["backgroundUrl"] ??
            team["backgroundImage"];
        final canEdit = canEditTeam(team, members);
        final isMember = isTeamMember(members);

        return StroykaBackground(
          asset: AppAssets.backgroundCranesYard,
          child: Scaffold(
            appBar: AppBar(
              title: Text(mobileStrings(context).team),
              actions: [
                if (canEdit)
                  IconButton(
                    tooltip: mobileStrings(context).addMember,
                    icon: const Icon(Icons.person_add_alt),
                    onPressed: addingMember ? null : () => addMember(members),
                  ),
                if (canEdit)
                  IconButton(
                    tooltip: mobileStrings(context).deleteTeam,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: deletingTeam ? null : deleteTeam,
                  ),
              ],
            ),
            body: StroykaScreenBody(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      GestureDetector(
                        onTap: canEdit ? updateTeamBackground : null,
                        child: StroykaProfileHeader(
                          title: name,
                          subtitle: "${members.length} members",
                          avatarUrl: avatar?.toString(),
                          headerImageUrl: headerImage?.toString(),
                          fallbackIcon: Icons.groups,
                          margin: EdgeInsets.zero,
                          headerControls: canEdit
                              ? Row(
                                  children: [
                                    ProfileCommunicationService.circleAction(
                                      icon: Icons.image_outlined,
                                      tooltip: mobileStrings(context)
                                          .chooseBackground,
                                      onPressed: updateTeamBackground,
                                    ),
                                    const Spacer(),
                                    ProfileCommunicationService.circleAction(
                                      icon: Icons.photo_camera_outlined,
                                      tooltip:
                                          mobileStrings(context).chooseAvatar,
                                      onPressed: updateTeamAvatar,
                                    ),
                                  ],
                                )
                              : null,
                          leftBottomAction: viewerRole == "employer"
                              ? ProfileCommunicationService.circleAction(
                                  icon: Icons.phone,
                                  tooltip: mobileStrings(context).callTeam,
                                  onPressed: () async {
                                    final phone =
                                        await ProfileCommunicationService
                                            .teamPhone(team);
                                    if (!context.mounted) return;
                                    await ProfileCommunicationService.callPhone(
                                      context,
                                      profileData: team,
                                      phone: phone,
                                    );
                                  },
                                )
                              : null,
                          rightBottomAction: currentUserId != null
                              ? ProfileCommunicationService.circleAction(
                                  icon: Icons.chat_bubble_outline,
                                  tooltip: mobileStrings(context).messageTeam,
                                  onPressed: () => ProfileCommunicationService
                                      .openTeamProfileChat(
                                    context: context,
                                    teamId: widget.teamId,
                                    teamName: name,
                                    memberIds: members,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      if (canEdit)
                        Positioned(
                          top: 64,
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onTap: updateTeamAvatar,
                            child: const SizedBox(
                              width: 104,
                              height: 104,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (canEdit || isMember) ...[
                    Material(
                      color: Colors.white.withValues(alpha: 0.82),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: canEdit
                            ? (deletingTeam ? null : deleteTeam)
                            : () => leaveTeam(team, members),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                canEdit ? Icons.delete_outline : Icons.logout,
                                size: 18,
                                color: Colors.red,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                canEdit
                                    ? mobileStrings(context).deleteTeam
                                    : mobileStrings(context).leaveTeam,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  StroykaSurface(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                mobileStrings(context).teamDescription,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                            if (canEdit)
                              IconButton(
                                tooltip: mobileStrings(context).editDescription,
                                icon: const Icon(Icons.edit),
                                onPressed: () =>
                                    updateTeamDescription(description),
                              ),
                          ],
                        ),
                        if (description.isEmpty)
                          Text(mobileStrings(context).noTeamDescription)
                        else
                          Text(description),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  StroykaSurface(
                    padding: const EdgeInsets.all(18),
                    child: buildTeamPortfolio(canEdit),
                  ),
                  const SizedBox(height: 10),
                  StroykaSurface(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                mobileStrings(context).teamMembers,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                            if (canEdit)
                              TextButton.icon(
                                onPressed: addingMember
                                    ? null
                                    : () => addMember(members),
                                icon: const Icon(Icons.person_add_alt),
                                label: Text(mobileStrings(context).add),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (members.isEmpty)
                          Text(mobileStrings(context).noMembers)
                        else
                          ...members.map((memberId) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: buildMemberCard(
                                context,
                                memberId,
                                canEdit && memberId != currentUserId,
                                memberId == team["ownerId"] ||
                                    memberId == team["createdBy"],
                              ),
                            );
                          }),
                      ],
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
}

class _AddTeamMemberDialog extends StatefulWidget {
  const _AddTeamMemberDialog();

  @override
  State<_AddTeamMemberDialog> createState() => _AddTeamMemberDialogState();
}

class _AddTeamMemberDialogState extends State<_AddTeamMemberDialog> {
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void submit() {
    final value = controller.text.trim();
    Navigator.of(context).pop(value.isEmpty ? null : value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.all(16),
      title: Text(mobileStrings(context).addTeamMember),
      content: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: mobileStrings(context).nicknameOrPhone,
          hintText: mobileStrings(context).workerNicknameOrPhone,
        ),
        autofocus: true,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(mobileStrings(context).cancel),
        ),
        ElevatedButton(
          onPressed: submit,
          child: Text(mobileStrings(context).add),
        ),
      ],
    );
  }
}

class TeamAvatarCropDialog extends StatefulWidget {
  final File imageFile;

  const TeamAvatarCropDialog({
    super.key,
    required this.imageFile,
  });

  @override
  State<TeamAvatarCropDialog> createState() => _TeamAvatarCropDialogState();
}

class _TeamAvatarCropDialogState extends State<TeamAvatarCropDialog> {
  final TransformationController controller = TransformationController();
  bool processing = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> confirmCrop(double cropSize) async {
    if (processing) return;
    setState(() => processing = true);
    try {
      final cropped = await _cropTeamAvatarFile(
        imageFile: widget.imageFile,
        matrix: controller.value,
        cropSize: cropSize,
      );
      if (!mounted) return;
      Navigator.pop(context, cropped);
    } catch (error) {
      debugPrint("Team avatar crop error: $error");
      if (!mounted) return;
      setState(() => processing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).couldNotCrop)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final cropSize = math.min(screenWidth - 80, 300).toDouble();

    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.all(16),
      title: Text(mobileStrings(context).positionTeamAvatar),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: cropSize,
            height: cropSize,
            child: Stack(
              children: [
                ClipOval(
                  child: SizedBox(
                    width: cropSize,
                    height: cropSize,
                    child: InteractiveViewer(
                      transformationController: controller,
                      minScale: 1,
                      maxScale: 4,
                      boundaryMargin: EdgeInsets.zero,
                      clipBehavior: Clip.none,
                      child: SizedBox(
                        width: cropSize,
                        height: cropSize,
                        child: Image.file(
                          widget.imageFile,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.blueprintLine,
                        width: 3,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            mobileStrings(context).dragPinch,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: processing ? null : () => Navigator.pop(context),
          child: Text(mobileStrings(context).cancel),
        ),
        ElevatedButton(
          onPressed: processing ? null : () => confirmCrop(cropSize),
          child: processing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(mobileStrings(context).useAvatar),
        ),
      ],
    );
  }
}

Future<File> _cropTeamAvatarFile({
  required File imageFile,
  required Matrix4 matrix,
  required double cropSize,
}) async {
  final bytes = await imageFile.readAsBytes();
  final sourceImage = await _decodeTeamUiImage(bytes);
  final inverse = Matrix4.inverted(matrix);
  final topLeft = MatrixUtils.transformPoint(inverse, Offset.zero);
  final bottomRight = MatrixUtils.transformPoint(
    inverse,
    Offset(cropSize, cropSize),
  );

  final imageWidth = sourceImage.width.toDouble();
  final imageHeight = sourceImage.height.toDouble();
  final baseScale = math.max(cropSize / imageWidth, cropSize / imageHeight);
  final fittedWidth = imageWidth * baseScale;
  final fittedHeight = imageHeight * baseScale;
  final fittedLeft = (cropSize - fittedWidth) / 2;
  final fittedTop = (cropSize - fittedHeight) / 2;

  double sourceLeft = (topLeft.dx - fittedLeft) / baseScale;
  double sourceTop = (topLeft.dy - fittedTop) / baseScale;
  double sourceRight = (bottomRight.dx - fittedLeft) / baseScale;
  double sourceBottom = (bottomRight.dy - fittedTop) / baseScale;

  sourceLeft = sourceLeft.clamp(0, imageWidth - 1);
  sourceTop = sourceTop.clamp(0, imageHeight - 1);
  sourceRight = sourceRight.clamp(sourceLeft + 1, imageWidth);
  sourceBottom = sourceBottom.clamp(sourceTop + 1, imageHeight);

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const outputSize = 512.0;
  final sourceRect = Rect.fromLTRB(
    sourceLeft,
    sourceTop,
    sourceRight,
    sourceBottom,
  );
  canvas.drawImageRect(
    sourceImage,
    sourceRect,
    const Rect.fromLTWH(0, 0, outputSize, outputSize),
    Paint()..filterQuality = FilterQuality.high,
  );

  final picture = recorder.endRecording();
  final croppedImage = await picture.toImage(
    outputSize.toInt(),
    outputSize.toInt(),
  );
  final pngBytes =
      await croppedImage.toByteData(format: ui.ImageByteFormat.png);
  if (pngBytes == null) {
    throw StateError("Could not encode cropped team avatar");
  }

  final outputFile = File(
    "${Directory.systemTemp.path}/stroyka_team_avatar_${DateTime.now().millisecondsSinceEpoch}.png",
  );
  await outputFile.writeAsBytes(pngBytes.buffer.asUint8List());
  return outputFile;
}

Future<ui.Image> _decodeTeamUiImage(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  return frame.image;
}
