import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/service_taxonomy_entry.dart';

typedef TaxonomyCall = Future<Map<String, dynamic>> Function(
    String name, Map<String, dynamic> data);

/// Shared by native and browser consumers; both query the same central catalogue.
class ServiceTaxonomyRepository {
  ServiceTaxonomyRepository({
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
    TaxonomyCall? call,
    String? Function()? accountId,
    DateTime Function()? clock,
  })  : _call = call ??
            ((name, data) async {
              final result = await (functions ?? FirebaseFunctions.instance)
                  .httpsCallable(name)
                  .call<dynamic>(data);
              return Map<String, dynamic>.from(result.data as Map);
            }),
        _accountId = accountId ??
            (() => (auth ?? FirebaseAuth.instance).currentUser?.uid),
        _clock = clock ?? DateTime.now;

  final TaxonomyCall _call;
  final String? Function() _accountId;
  final DateTime Function() _clock;
  final _cache = <String, ({DateTime until, ServiceTaxonomyPage page})>{};
  String? _cachedAccount;

  Future<ServiceTaxonomyPage> categories(
          {int limit = 20, String? cursor, bool includeInactive = false}) =>
      _page(
          limit: limit,
          cursor: cursor,
          cacheRoots: true,
          includeInactive: includeInactive);

  Future<ServiceTaxonomyPage> subcategories(String categoryId,
          {int limit = 20, String? cursor, bool includeInactive = false}) =>
      _page(
          parentId: categoryId,
          limit: limit,
          cursor: cursor,
          includeInactive: includeInactive);

  Future<ServiceTaxonomyPage> services(String subcategoryId,
          {int limit = 20, String? cursor, bool includeInactive = false}) =>
      _page(
          parentId: subcategoryId,
          limit: limit,
          cursor: cursor,
          includeInactive: includeInactive);

  Future<ServiceTaxonomyPage> search(String query,
          {String? rootId,
          int limit = 20,
          String? cursor,
          bool includeInactive = false}) =>
      _page(
          query: query.trim(),
          rootId: rootId,
          limit: limit,
          cursor: cursor,
          includeInactive: includeInactive);

  Future<ServiceTaxonomyPage> _page({
    String? parentId,
    String? rootId,
    String? query,
    String? cursor,
    bool includeInactive = false,
    bool cacheRoots = false,
    required int limit,
  }) async {
    final account = _accountId();
    if (_cachedAccount != account) {
      _cache.clear();
      _cachedAccount = account;
    }
    final cacheable =
        cacheRoots && cursor == null && account != null && !includeInactive;
    final key = limit.toString();
    final cached = cacheable ? _cache.remove(key) : null;
    if (cached != null && _clock().isBefore(cached.until)) {
      _cache[key] = cached;
      return cached.page;
    }
    final result =
        ServiceTaxonomyPage.fromJson(await _call('browseServiceTaxonomy', {
      'limit': limit,
      if (parentId != null) 'parentId': parentId,
      if (rootId != null) 'rootId': rootId,
      if (query != null) 'query': query,
      if (cursor != null) 'cursor': cursor,
      if (includeInactive) 'includeInactive': true,
    }));
    if (_accountId() != account) throw StateError('Catalogue account changed');
    if (cacheable && _cachedAccount == account) {
      _cache[key] =
          (until: _clock().add(const Duration(seconds: 30)), page: result);
      if (_cache.length > 6) _cache.remove(_cache.keys.first);
    }
    return result;
  }

  Future<ServiceTaxonomyEntry?> get(String id,
      {bool includeInactive = false}) async {
    final account = _accountId();
    final response = await _call('getServiceTaxonomyEntry', {
      'id': id,
      if (includeInactive) 'includeInactive': true,
    });
    if (_accountId() != account) throw StateError('Catalogue account changed');
    final item = response['item'];
    return item == null
        ? null
        : ServiceTaxonomyEntry.fromJson(Map<String, dynamic>.from(item as Map));
  }

  Future<ServiceTaxonomyProposalResult> propose(
      ServiceTaxonomyProposal proposal) async {
    final account = _accountId();
    final response =
        await _call('proposeServiceTaxonomyEntry', proposal.toJson());
    if (_accountId() != account) throw StateError('Catalogue account changed');
    return ServiceTaxonomyProposalResult.fromJson(response);
  }

  Future<Map<String, dynamic>> ownProposals(
      {String? cursor, String? id, String? reply}) async {
    final account = _accountId();
    final response = await _call('manageOwnServiceProposals', {
      if (cursor != null) 'cursor': cursor,
      if (id != null) 'requestId': id,
      if (reply != null) 'reply': reply,
    });
    if (_accountId() != account) throw StateError('Catalogue account changed');
    return response;
  }
}
