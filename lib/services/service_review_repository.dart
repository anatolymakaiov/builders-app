import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'service_directory_repository.dart';
import 'service_taxonomy_repository.dart';

class RelatedProviderAccount implements Exception {
  const RelatedProviderAccount();
}

class ServiceReviewRepository {
  ServiceReviewRepository({TaxonomyCall? call, Future<bool> Function()? verify})
      : _verify = verify ?? _refreshEmail,
        _call = call ??
            ((name, fields) async {
              final response = await FirebaseFunctions.instance
                  .httpsCallable(name)
                  .call<dynamic>(fields);
              return Map<String, dynamic>.from(response.data as Map);
            });

  final TaxonomyCall _call;
  final Future<bool> Function() _verify;

  static Future<bool> _refreshEmail() async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    if (user == null) return false;
    if (user.emailVerified) {
      await user.getIdToken(true);
      return auth.currentUser?.uid == user.uid;
    }
    await user.reload();
    final current = auth.currentUser;
    if (current?.uid != user.uid || current?.emailVerified != true) {
      return false;
    }
    await current!.getIdToken(true);
    return auth.currentUser?.uid == user.uid;
  }

  Future<bool> verifiedEmail() => _verify();

  Future<Map<String, dynamic>?> own(String providerId) async {
    final result = await _call('getOwnServiceReview', {'providerId': providerId});
    if (result['relatedAccount'] == true) throw const RelatedProviderAccount();
    return _review(result);
  }

  Future<Map<String, dynamic>?> notice(String id) async =>
      _review(await _call('getServiceReviewNotice', {'reviewId': id}));

  Map<String, dynamic>? _review(Map<String, dynamic> response) {
    final row = response['review'];
    return row is Map ? Map<String, dynamic>.from(row) : null;
  }

  Future<void> submit(String providerId, Map<String, dynamic> draft) async =>
      _call('submitServiceReview', {...draft, 'providerId': providerId});

  Future<Map<String, dynamic>> owned([String? cursor]) => _call(
      'listProviderServiceReviews', {if (cursor != null) 'cursor': cursor});

  Future<void> decide(String id, int revision, String decision) async => _call(
    'decideServiceReview',
    {'reviewId': id, 'revision': revision, 'decision': decision},
  );

  Future<void> respond(String id, int revision, String text) async => _call(
      'respondToServiceReview',
      {'reviewId': id, 'revision': revision, 'text': text});

  Future<void> report(
          String id, String subject, String reason, String note) async =>
      _call('reportServiceReview', {
        'reviewId': id,
        'subject': subject,
        'reason': reason,
        'note': note,
      });

  Future<Map<String, dynamic>> queue(String? cursor,
          {required bool published, String? filter}) =>
      _call('listServiceReviewModeration', {
        if (cursor != null) 'cursor': cursor,
        'published': published,
        if (filter != null) 'filter': filter,
      });

  Future<void> moderate(String id, int revision, String action,
          Map<String, dynamic> input) async =>
      _call('moderateServiceReview', {
        ...input,
        'caseId': id,
        'revision': revision,
        'action': action,
      });

  Future<Map<String, dynamic>> statistics(String period) =>
      _call('getServiceProviderStatistics', {'period': period});

  Future<Map<String, dynamic>> publicPage(String id, String cursor) =>
      _call('listPublicServiceReviews', {'providerId': id, 'cursor': cursor});

  Future<void> contact(String id, DirectoryContact action) async =>
      _call('recordServiceProviderContact', {
        'providerId': id,
        'action': action == DirectoryContact.call ? 'telephone' : action.name,
      });
}
