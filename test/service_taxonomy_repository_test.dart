import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:test_app/models/service_taxonomy_entry.dart';
import 'package:test_app/services/service_taxonomy_repository.dart';

const category = {
  'id': 'category',
  'parentId': null,
  'rootId': 'category',
  'name': 'Training',
  'type': 'category',
  'active': true,
  'displayOrder': 1,
  'aliases': <String>[],
  'labels': {
    'en': 'Training',
    'ru': 'Обучение',
    'uk': 'Навчання',
    'pl': 'Szkolenia',
  },
};
const leaf = {
  'id': 'scheme_code',
  'parentId': 'subcategory',
  'rootId': 'category',
  'name': 'Canonical English',
  'type': 'card_application_assistance',
  'active': false,
  'displayOrder': 2,
  'aliases': ['official alias'],
  'officialCode': '603/0809/6',
  'replacementId': 'replacement',
};

void main() {
  test(
    'preloaded tree is shared across pages but never between accounts',
    () async {
      String uid = 'first';
      int reads = 0;
      final repo = ServiceTaxonomyRepository(
        accountId: () => uid,
        call: (name, data) async {
          reads++;
          if (name != 'getServiceTaxonomySnapshot') return {'items': []};
          return {
            'items': [
              category,
              {...leaf, 'active': true},
            ],
          };
        },
      );
      await Future.wait([repo.preload(), repo.preload()]);
      expect((await repo.categories()).items.single.id, 'category');
      expect((await repo.services('subcategory')).items.single.id, leaf['id']);
      expect(reads, 1);
      uid = 'second';
      expect((await repo.categories()).items, isEmpty);
      expect(reads, 2);
    },
  );
  test('category data is localized; leaf names and codes stay canonical', () {
    final heading = ServiceTaxonomyEntry.fromJson(category);
    expect(heading.label('pl-PL'), 'Szkolenia');
    expect(heading.label('ru'), 'Обучение');
    expect(heading.label('uk'), 'Навчання');
    expect(heading.label('de'), heading.name);
    final item = ServiceTaxonomyEntry.fromJson(leaf);
    expect(item.label('pl'), 'Canonical English');
    expect(item.type, ServiceTaxonomyType.cardApplicationAssistance);
    expect(item.officialCode, '603/0809/6');
    expect(item.replacementId, 'replacement');
  });

  test('bounded root cache expires and never carries to another UID', () async {
    var uid = 'owner-a';
    var time = DateTime.utc(2026, 12, 10);
    var calls = 0;
    final repository = ServiceTaxonomyRepository(
      accountId: () => uid,
      clock: () => time,
      call: (_, __) async {
        calls++;
        return {
          'items': [category],
          'nextCursor': null,
        };
      },
    );
    await repository.categories();
    await repository.categories();
    expect(calls, 1);
    await repository.subcategories('category');
    await repository.subcategories('category');
    expect(calls, 2);
    time = time.add(const Duration(minutes: 6));
    await repository.categories();
    expect(calls, 3);
    uid = 'owner-b';
    await repository.categories();
    expect(calls, 4);
  });

  test('pending server response is discarded across account switch', () async {
    var uid = 'a';
    final waiting = Completer<Map<String, dynamic>>();
    final repository = ServiceTaxonomyRepository(
      accountId: () => uid,
      call: (_, __) => waiting.future,
    );
    final result = repository.categories();
    uid = 'b';
    waiting.complete({
      'items': [category],
      'nextCursor': null,
    });
    await expectLater(result, throwsStateError);
  });

  test('search and proposal send only the expected contract', () async {
    final calls = <(String, Map<String, dynamic>)>[];
    final repository = ServiceTaxonomyRepository(
      accountId: () => 'uid',
      call: (name, data) async {
        calls.add((name, data));
        return name == 'browseServiceTaxonomy'
            ? {
                'items': [leaf],
                'nextCursor': 'new-page',
              }
            : {'id': 'request-id', 'status': 'pending', 'catalogEntryId': null};
      },
    );
    final page = await repository.search(
      ' 603/0809/6 ',
      cursor: 'first-page',
      rootId: 'category',
      limit: 7,
      includeInactive: true,
    );
    expect(page.nextCursor, 'new-page');
    expect(page.items.single.active, false);
    expect(calls.single.$1, 'browseServiceTaxonomy');
    expect(calls.single.$2, {
      'query': '603/0809/6',
      'cursor': 'first-page',
      'rootId': 'category',
      'limit': 7,
      'includeInactive': true,
    });
    final proposal = await repository.propose(
      const ServiceTaxonomyProposal(
        name: 'New service',
        categoryId: 'category',
      ),
    );
    expect(proposal.status, ServiceTaxonomyProposalStatus.pending);
    expect(calls.last.$1, 'proposeServiceTaxonomyEntry');
    expect(calls.last.$2, {'name': 'New service', 'categoryId': 'category'});
  });
}
