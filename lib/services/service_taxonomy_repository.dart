import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/service_taxonomy_entry.dart';

typedef TaxonomyCall = Future<Map<String, dynamic>> Function(
  String name,
  Map<String, dynamic> data,
);

/// Shared by native and browser consumers; both query the same central catalogue.
class ServiceTaxonomyRepository {
  static final ServiceTaxonomyRepository shared = ServiceTaxonomyRepository();
  ServiceTaxonomyRepository({
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
    TaxonomyCall? call,
    String? Function()? accountId,
    DateTime Function()? clock,
  }) : _call =
           call ??
           ((name, data) async {
             final result = await (functions ?? FirebaseFunctions.instance)
                 .httpsCallable(name)
                 .call<dynamic>(data);
             return Map<String, dynamic>.from(result.data as Map);
           }),
       _accountId =
           accountId ??
           (() => (auth ?? FirebaseAuth.instance).currentUser?.uid),
       _clock = clock ?? DateTime.now;

  final TaxonomyCall _call;
  final String? Function() _accountId;
  final DateTime Function() _clock;
  final _cache = <String, ({DateTime until, ServiceTaxonomyPage page})>{};
  final _pending = <String, Future<ServiceTaxonomyPage>>{};
  String? _cachedAccount;
  DateTime? _snapshotUntil;
  Map<String, List<Map>>? _groups;
  Future<void>? _warming;
  Future<void> preload() async {
    final uid = _accountId();
    if (uid == null) return;
    if (_cachedAccount != uid) {
      _cache.clear();
      _cachedAccount = uid;
      _groups = null;
      _warming = null;
    }
    if (_groups != null && _clock().isBefore(_snapshotUntil!)) return;
    await (_warming ??= _readAll(uid).whenComplete(() => _warming = null));
  }

  Future<void> _readAll(String uid) async {
    final data = await _call(
      'getServiceTaxonomySnapshot',
      {},
    ).timeout(const Duration(seconds: 8));
    if (uid != _accountId() || uid != _cachedAccount) return;
    final groups = <String, List<Map>>{};
    for (final item in (data['items'] as List).whereType<Map>()) {
      if (item['active'] == true) {
        (groups[item['parentId'] as String? ?? ''] ??= []).add(item);
      }
    }
    _groups = groups;
    _snapshotUntil = _clock().add(const Duration(minutes: 5));
  }

  Future<ServiceTaxonomyPage> categories({
    int limit = 20,
    String? cursor,
    bool includeInactive = false,
  }) => _page(limit: limit, cursor: cursor, includeInactive: includeInactive);

  Future<ServiceTaxonomyPage> subcategories(
    String categoryId, {
    int limit = 20,
    String? cursor,
    bool includeInactive = false,
  }) => _page(
    parentId: categoryId,
    limit: limit,
    cursor: cursor,
    includeInactive: includeInactive,
  );

  Future<ServiceTaxonomyPage> services(
    String subcategoryId, {
    int limit = 20,
    String? cursor,
    bool includeInactive = false,
  }) => _page(
    parentId: subcategoryId,
    limit: limit,
    cursor: cursor,
    includeInactive: includeInactive,
  );

  Future<ServiceTaxonomyPage> search(
    String query, {
    String? rootId,
    int limit = 20,
    String? cursor,
    bool includeInactive = false,
  }) => _page(
    query: query.trim(),
    rootId: rootId,
    limit: limit,
    cursor: cursor,
    includeInactive: includeInactive,
  );

  Future<ServiceTaxonomyPage> _page({
    String? parentId,
    String? rootId,
    String? query,
    String? cursor,
    bool includeInactive = false,
    required int limit,
  }) async {
    final account = _accountId();
    if (_cachedAccount != account) {
      _cache.clear();
      _cachedAccount = account;
      _groups = null;
      _warming = null;
    }
    final cacheable = query == null && account != null && !includeInactive;
    if (account != null &&
        !includeInactive &&
        query == null &&
        rootId == null &&
        limit > 0 &&
        limit <= 30 &&
        (cursor == null || cursor.startsWith('local:'))) {
      if (_warming != null && _groups == null) {
        try {
          await _warming;
        } catch (_) {}
        if (_accountId() != account) {
          throw StateError('Catalogue account changed');
        }
      }
      if (_groups != null &&
          (_clock().isBefore(_snapshotUntil!) || cursor != null)) {
        final list = _groups![parentId ?? ''] ?? const <Map>[];
        final offset = cursor == null ? 0 : int.parse(cursor.substring(6));
        return ServiceTaxonomyPage.fromJson({
          'items': list.skip(offset).take(limit).toList(),
          'nextCursor': offset + limit < list.length
              ? 'local:${offset + limit}'
              : null,
        });
      }
    }
    final key = '$account:$parentId:$rootId:$limit:$cursor';
    final cached = cacheable ? _cache.remove(key) : null;
    if (cached != null && _clock().isBefore(cached.until)) {
      _cache[key] = cached;
      return cached.page;
    }
    if (cacheable && _pending.containsKey(key)) return _pending[key]!;
    final request =
        _call('browseServiceTaxonomy', {
          'limit': limit,
          if (parentId != null) 'parentId': parentId,
          if (rootId != null) 'rootId': rootId,
          if (query != null) 'query': query,
          if (cursor != null) 'cursor': cursor,
          if (includeInactive) 'includeInactive': true,
        }).then((data) {
          if (_accountId() != account) {
            throw StateError('Catalogue account changed');
          }
          return ServiceTaxonomyPage.fromJson(data);
        });
    if (cacheable) _pending[key] = request;
    late final ServiceTaxonomyPage result;
    try {
      result = await request;
    } finally {
      if (identical(_pending[key], request)) _pending.remove(key);
    }
    if (_accountId() != account) throw StateError('Catalogue account changed');
    if (cacheable && _cachedAccount == account) {
      _cache[key] = (
        until: _clock().add(const Duration(minutes: 5)),
        page: result,
      );
      if (_cache.length > 64) _cache.remove(_cache.keys.first);
    }
    return result;
  }

  Future<ServiceTaxonomyEntry?> get(
    String id, {
    bool includeInactive = false,
  }) async {
    final account = _accountId();
    if (!includeInactive &&
        account != null &&
        _cachedAccount == account &&
        _groups != null &&
        _clock().isBefore(_snapshotUntil!)) {
      for (final group in _groups!.values) {
        for (final entry in group) {
          if (entry['id'] == id) {
            return ServiceTaxonomyEntry.fromJson(
              Map<String, dynamic>.from(entry),
            );
          }
        }
      }
    }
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
    ServiceTaxonomyProposal proposal,
  ) async {
    final account = _accountId();
    final response = await _call(
      'proposeServiceTaxonomyEntry',
      proposal.toJson(),
    );
    if (_accountId() != account) throw StateError('Catalogue account changed');
    return ServiceTaxonomyProposalResult.fromJson(response);
  }

  Future<Map<String, dynamic>> ownProposals({
    String? cursor,
    String? id,
    String? reply,
  }) async {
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
