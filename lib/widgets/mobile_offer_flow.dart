import '../l10n/mobile_strings.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/mobile_offer_service.dart';
import '../services/notification_service.dart';
import '../services/offer_prefill_service.dart';
import '../services/stroyka_action_feedback.dart';
import 'make_offer_dialog.dart';

final _openOffers = <String>{};

Future<void> showMobileOfferReview(
  BuildContext context, {
  required String applicationId,
  required Map<String, dynamic> application,
  List<String> selectedWorkerIds = const [],
  List<String> selectedWorkerNames = const [],
}) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  final jobId = application['jobId'];
  if (uid == null ||
      uid != application['employerId'] ||
      jobId is! String ||
      jobId.trim().isEmpty) {
    return;
  }
  final key = '$uid/$applicationId';
  if (!_openOffers.add(key)) return;
  try {
    final prefill = await OfferPrefillService().load(application);
    if (!context.mounted || FirebaseAuth.instance.currentUser?.uid != uid) {
      return;
    }
    final terms = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => MakeOfferDialog(
        prefill: prefill,
        recipient: selectedWorkerNames.isNotEmpty
            ? selectedWorkerNames.join(', ')
            : (application['workerName'] ?? '').toString().trim(),
      ),
    );
    if (terms == null || !context.mounted) return;
    final sent = await MobileOfferService().send(
      applicationId: applicationId,
      expectedEmployerId: uid,
      expectedJobId: jobId,
      terms: terms,
      selectedWorkerIds: selectedWorkerIds,
      selectedWorkerNames: selectedWorkerNames,
    );
    try {
      if (FirebaseAuth.instance.currentUser?.uid == uid) {
        await NotificationService().notifyOfferCreated(
          applicationId: applicationId,
          applicationData: sent.application,
          offer: sent.offer,
        );
      }
    } catch (error) {
      debugPrint('OFFER NOTIFICATION ERROR: $error');
    }
    if (context.mounted) {
      StroykaActionFeedback.showSuccess(context,
          semanticLabel: mobileStrings(context).offerSent);
    }
  } catch (error) {
    debugPrint('MAKE OFFER ERROR: $error');
    if (context.mounted) {
      StroykaActionFeedback.showError(
        context,
        message: error is MobileOfferException
            ? error.message
            : mobileStrings(context).couldNotSendOffer,
        semanticLabel: mobileStrings(context).couldNotSendOffer,
      );
    }
  } finally {
    _openOffers.remove(key);
  }
}
