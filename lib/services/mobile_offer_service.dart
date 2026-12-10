import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/job.dart';
import 'application_status_utils.dart';
import 'moderation_hold_service.dart';
import 'registration_lifecycle.dart';

class MobileOfferException implements Exception {
  const MobileOfferException(this.message);

  final String message;
}

class MobileOfferService {
  static bool isTeam(Map<String, dynamic> application) =>
      (application['applicationType'] ?? application['type'])
              ?.toString()
              .trim()
              .toLowerCase() ==
          'team' ||
      (application['teamId']?.toString().trim().isNotEmpty ?? false);

  static List<String> recipientsFor({
    required String? uid,
    required String? role,
    required Map<String, dynamic> application,
    required Map<String, dynamic> vacancy,
    required String jobId,
    List<String> selectedWorkerIds = const [],
  }) {
    final job = Job.fromFirestore(jobId, vacancy);
    if (uid == null ||
        !const {'employer', 'company'}.contains(role) ||
        job.ownerId != uid ||
        application['employerId'] != uid ||
        application['jobId'] != jobId) {
      throw const MobileOfferException(
          'This application is not available to this account.');
    }
    final status =
        ApplicationStatusUtils.normalizeStatus(application['status']);
    if (application['active'] == false ||
        application['inactiveReason'] != null ||
        application['slotDecrementApplied'] == true ||
        !const {'pending', 'negotiation', 'offer_withdrawn', 'offer_rejected'}
            .contains(status)) {
      throw const MobileOfferException(
          'This application can no longer receive an offer.');
    }

    final selected = selectedWorkerIds.toSet().toList();
    final workerId = (application['workerId'] ?? application['applicantId'])
        ?.toString()
        .trim();
    final team = isTeam(application);
    final members = application['members'];
    if ((team &&
            (selected.isEmpty ||
                members is! List ||
                !selected.every(members.contains))) ||
        (!team &&
            (workerId == null || workerId.isEmpty || selected.isNotEmpty))) {
      throw const MobileOfferException(
          'Select a valid recipient for this offer.');
    }
    final targets = team ? selected : [workerId!];
    if (!job.isOpenForHiring ||
        ModerationHoldService.isJobHeld(vacancy) ||
        vacancy['billingSuspended'] == true ||
        job.remainingPositions < (team ? targets.length : 1)) {
      throw const MobileOfferException(
          'This vacancy no longer has enough open positions.');
    }
    return targets;
  }

  static Map<String, dynamic> snapshot({
    required Map<String, dynamic> terms,
    required String applicationId,
    required Map<String, dynamic> application,
    List<String> selectedWorkerIds = const [],
    List<String> selectedWorkerNames = const [],
  }) {
    final start = terms['startDateTimestamp'];
    if (start is! DateTime) {
      throw const MobileOfferException('Select a start date.');
    }
    final deadline = terms['validUntilTimestamp'];
    return {
      ...terms,
      'workFormat': switch (terms['jobType']) {
        'hourly' => 'Daywork',
        'price' => 'Price',
        'negotiable' => 'Negotiable',
        _ => '',
      },
      'startDateTimestamp': Timestamp.fromDate(start),
      if (deadline is DateTime)
        'validUntilTimestamp': Timestamp.fromDate(deadline),
      'startDate': terms['startDateTime'],
      'fullAddress': terms['siteAddress'],
      'message': terms['description'],
      if (selectedWorkerIds.isNotEmpty) ...{
        'applicationId': applicationId,
        'jobId': application['jobId'],
        'employerId': application['employerId'],
        'teamId': application['teamId'],
        'selectedWorkerIds': selectedWorkerIds,
        'selectedWorkerNames': selectedWorkerNames,
        'selectedWorkersCount': selectedWorkerIds.length,
      },
    };
  }

  Future<({Map<String, dynamic> application, Map<String, dynamic> offer})>
      send({
    required String applicationId,
    required String expectedEmployerId,
    required String expectedJobId,
    required Map<String, dynamic> terms,
    List<String> selectedWorkerIds = const [],
    List<String> selectedWorkerNames = const [],
  }) async {
    final db = FirebaseFirestore.instance;
    final auth = FirebaseAuth.instance;
    final reference = db.collection('applications').doc(applicationId);
    return db.runTransaction((tx) async {
      final application = (await tx.get(reference)).data();
      final jobId = application?['jobId'];
      if (application == null ||
          jobId is! String ||
          jobId.trim().isEmpty ||
          jobId != expectedJobId) {
        throw const MobileOfferException(
            'This application is no longer available.');
      }
      final vacancy = (await tx.get(db.collection('jobs').doc(jobId))).data();
      if (vacancy == null) {
        throw const MobileOfferException(
            'This vacancy is no longer available.');
      }
      final uid = auth.currentUser?.uid;
      if (uid == null || uid != expectedEmployerId) {
        throw const MobileOfferException(
            'This application is not available to this account.');
      }
      final profile = (await tx.get(db.collection('users').doc(uid))).data();
      if (profile == null ||
          !RegistrationLifecycle.isComplete(profile) ||
          profile['active'] == false ||
          profile['deleted'] == true ||
          profile['accountDeleted'] == true ||
          ModerationHoldService.isProfileHeld(profile)) {
        throw const MobileOfferException('This account cannot send offers.');
      }
      final recipients = recipientsFor(
          uid: uid,
          role: profile['role']?.toString().trim().toLowerCase(),
          application: application,
          vacancy: vacancy,
          jobId: jobId,
          selectedWorkerIds: selectedWorkerIds);
      for (final recipient in recipients) {
        final data =
            (await tx.get(db.collection('public_profiles').doc(recipient)))
                .data();
        if (data == null ||
            data['active'] == false ||
            data['deleted'] == true ||
            data['accountDeleted'] == true ||
            ModerationHoldService.isProfileHeld(data)) {
          throw const MobileOfferException(
              'An offer recipient is no longer active.');
        }
      }
      if (auth.currentUser?.uid != uid) {
        throw const MobileOfferException(
            'This application is not available to this account.');
      }
      final offer = snapshot(
          terms: terms,
          applicationId: applicationId,
          application: application,
          selectedWorkerIds: selectedWorkerIds,
          selectedWorkerNames: selectedWorkerNames);
      tx.update(reference, {
        'status': 'offer_sent',
        'applicationActivityAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'unreadFor': FieldValue.arrayUnion(recipients),
        // Replace the whole snapshot so withdrawn terms cannot leak into a new offer.
        'offer': {...offer, 'createdAt': FieldValue.serverTimestamp()},
        if (selectedWorkerIds.isNotEmpty) ...{
          'selectedWorkerIds': selectedWorkerIds,
          'selectedWorkerNames': selectedWorkerNames,
        },
      });
      return (
        application: {...application, 'members': recipients},
        offer: offer
      );
    });
  }
}
