import 'dart:convert';
import 'dart:math';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'address_lookup_service.dart';
import 'ask_stroyka_voice.dart';
import 'job_taxonomy_service.dart';

const vacancyVoiceLimit = Duration(minutes: 3);
const vacancyVoiceMinimum = Duration(seconds: 1);
const vacancyVoiceMaxBytes = 2 * 1024 * 1024;

String vacancyVoiceId() {
  final random = Random.secure();
  return List.generate(
      16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

enum VacancyVoiceOperation { set, append, clear }

class VacancyVoiceChange {
  const VacancyVoiceChange(this.field, this.operation, [this.value, this.unit]);

  final String field;
  final VacancyVoiceOperation operation;
  final String? value;
  final String? unit;
}

class VacancyVoicePatch {
  const VacancyVoicePatch(this.changes, this.issues);

  factory VacancyVoicePatch.fromJson(Map<String, dynamic> data) {
    return VacancyVoicePatch(
      (data['changes'] as List).map((dynamic raw) {
        final change = Map<String, dynamic>.from(raw as Map);
        return VacancyVoiceChange(
          change['field'] as String,
          VacancyVoiceOperation.values.byName(change['operation'] as String),
          change['value'] as String?,
          change['unit'] as String?,
        );
      }).toList(),
      (data['issues'] as List).cast<String>().toSet(),
    );
  }

  final List<VacancyVoiceChange> changes;
  final Set<String> issues;
}

typedef VacancyTranscript = ({String text, String proof});

class VacancyVoiceAccountChanged implements Exception {
  const VacancyVoiceAccountChanged();
}

abstract interface class VacancyVoiceService {
  Future<VacancyTranscript> transcribe(
      String draftId, String audioId, VoiceClip clip);
  Future<VacancyVoicePatch> extract(String draftId, String audioId,
      VacancyTranscript transcript, String? payContext);
}

class FirebaseVacancyVoiceService implements VacancyVoiceService {
  FirebaseVacancyVoiceService(
      {FirebaseFunctions? functions, required String employerUid})
      : _functions = functions ?? FirebaseFunctions.instance,
        _employerUid = employerUid;

  final FirebaseFunctions _functions;
  final String _employerUid;

  Future<Map<String, dynamic>> _call(
      String name, Map<String, dynamic> data) async {
    if (FirebaseAuth.instance.currentUser?.uid != _employerUid) {
      throw const VacancyVoiceAccountChanged();
    }
    final response = await _functions
        .httpsCallable(name,
            options: HttpsCallableOptions(timeout: const Duration(seconds: 65)))
        .call<dynamic>(data);
    return Map<String, dynamic>.from(response.data as Map);
  }

  @override
  Future<VacancyTranscript> transcribe(
      String draftId, String audioId, VoiceClip clip) async {
    final result = await _call('transcribeEmployerVacancyVoice', {
      'draftId': draftId,
      'audioId': audioId,
      'mimeType': 'audio/mp4',
      'durationMs': clip.duration.inMilliseconds,
      'audioBase64': base64Encode(clip.bytes),
    });
    return (text: result['text'] as String, proof: result['proof'] as String);
  }

  @override
  Future<VacancyVoicePatch> extract(String draftId, String audioId,
      VacancyTranscript transcript, String? payContext) async {
    return VacancyVoicePatch.fromJson(
        await _call('extractEmployerVacancyDraft', {
      'draftId': draftId,
      'audioId': audioId,
      'requestId': vacancyVoiceId(),
      'transcript': transcript.text,
      'proof': transcript.proof,
      'payContext': payContext,
    }));
  }
}

const _schedulePrefix = 'Work schedule: ';
const _payPrefix = 'Stated pay: ';
const vacancyVoiceAddressFields = [
  'street',
  'addressLine2',
  'addressLine3',
  'city',
  'county',
  'postcode',
  'country',
];

String vacancySiteKey(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

class VacancyVoiceSite {
  const VacancyVoiceSite(this.id, this.name, this.address);

  factory VacancyVoiceSite.fromData(String id, Map<String, dynamic> data) {
    String text(String field) => (data[field] as String? ?? '').trim();
    return VacancyVoiceSite(id, text('name'), {
      'street': text('addressLine1'),
      'addressLine2': text('addressLine2'),
      'addressLine3': text('addressLine3'),
      'city': text('city'),
      'county': text('region'),
      'postcode': text('postcode'),
      'country': text('country'),
    });
  }

  final String id;
  final String name;
  final Map<String, String> address;

  bool matchesAddress(Iterable<VacancyVoiceChange> changes) {
    String comparable(String field, String value) => field == 'postcode'
        ? vacancySiteKey(value).replaceAll(' ', '')
        : vacancySiteKey(value);
    return changes.where((change) => address.containsKey(change.field)).every(
          (change) =>
              comparable(change.field, address[change.field]!) ==
              comparable(change.field, change.value ?? ''),
        );
  }
}

String _append(String current, String addition) {
  final existing = current.trim();
  final incoming = addition.trim();
  if (existing.isEmpty) return incoming;
  if (existing == incoming ||
      existing.split('\n').contains(incoming) ||
      existing.endsWith('\n\n$incoming')) {
    return existing;
  }
  return '$existing\n\n$incoming';
}

String _tagged(String current, String prefix, VacancyVoiceChange change) {
  final lines = current.split('\n');
  final old = lines
      .where((line) => line.startsWith(prefix))
      .map((line) => line.substring(prefix.length))
      .join('\n');
  final value = switch (change.operation) {
    VacancyVoiceOperation.clear => '',
    VacancyVoiceOperation.set => change.value ?? '',
    VacancyVoiceOperation.append => _append(old, change.value ?? ''),
  };
  final remaining =
      lines.where((line) => !line.startsWith(prefix)).join('\n').trim();
  final updated = value
      .split('\n')
      .where((line) => line.trim().isNotEmpty)
      .map((line) => '$prefix$line')
      .join('\n');
  return updated.isEmpty ? remaining : _append(remaining, updated);
}

typedef VacancyVoiceReview = ({
  Map<String, String> values,
  Set<String> issues,
  List<String> missing,
  VacancyVoiceSite? linkedSite,
  bool unlinkSite,
});

VacancyVoiceReview mergeVacancyVoicePatch(
    Map<String, String> current, VacancyVoicePatch patch,
    {VacancyVoiceSite? site, bool unresolvedSite = false}) {
  final draft = Map<String, String>.from(current);
  final issues = {...patch.issues};
  const fields = {
    'trade',
    'positions',
    'site',
    ...vacancyVoiceAddressFields,
    'duration',
    'weeklyHours',
    'startDate',
    'rate',
    'jobType',
    'description',
    'responsibilities',
    'requirements',
    'documents',
    'additionalInformation',
  };
  if (site != null) {
    // Clear missing parts of the previous site's address, not unrelated form fields.
    draft.addAll(site.address);
    if (draft['country'] == '' && (current['country'] ?? '').isNotEmpty) {
      draft['country'] = current['country']!;
    }
  }
  if (unresolvedSite) issues.add('site');
  final changes = [...patch.changes];
  // Tag schedule and unsupported pay after any explicit general notes patch.
  for (final change in [
    ...changes.where(
        (change) => change.field != 'schedule' && change.field != 'payNote'),
    ...changes.where(
        (change) => change.field == 'schedule' || change.field == 'payNote'),
  ]) {
    final field = change.field;
    final value = change.value ?? '';
    if (field == 'pay') {
      if (change.operation == VacancyVoiceOperation.clear) {
        draft['rate'] = '';
      } else {
        final workFormat = switch (change.unit) {
          'hourly' => 'hourly',
          'project' => 'price',
          'negotiable' => 'negotiable',
          _ => null,
        };
        if (workFormat == null) {
          issues.add('pay');
          continue;
        }
        draft['jobType'] = workFormat;
        draft['rate'] = value;
        draft['additionalInformation'] = _tagged(
            draft['additionalInformation'] ?? '',
            _payPrefix,
            const VacancyVoiceChange('payNote', VacancyVoiceOperation.clear));
      }
    } else if (field == 'schedule' || field == 'payNote') {
      final prefix = field == 'schedule' ? _schedulePrefix : _payPrefix;
      draft['additionalInformation'] =
          _tagged(draft['additionalInformation'] ?? '', prefix, change);
    } else if (field == 'startDate' &&
        change.operation == VacancyVoiceOperation.clear) {
      // Publishing requires a start date; the existing edit API cannot clear it.
      issues.add('startDate');
    } else if (field == 'trade' &&
        change.operation != VacancyVoiceOperation.clear) {
      final ambiguous = const {'fixer', 'фиксер', 'фіксер', 'fikser'}
          .contains(value.toLowerCase().trim());
      final canonical =
          ambiguous ? null : JobTaxonomyService.roleFor(value)?.canonical;
      if (canonical == null) {
        issues.add('trade');
      } else {
        draft[field] = canonical;
      }
    } else if (fields.contains(field) &&
        field != 'rate' &&
        field != 'jobType') {
      draft[field] = switch (change.operation) {
        VacancyVoiceOperation.clear => '',
        VacancyVoiceOperation.set => value,
        VacancyVoiceOperation.append => _append(draft[field] ?? '', value),
      };
    }
  }
  if (site != null) draft['site'] = site.name;
  final changed = {
    for (final entry in draft.entries)
      if ((current[entry.key] ?? '') != entry.value) entry.key: entry.value,
  };
  final missing = [
    for (final field in [
      'trade',
      'startDate',
      'positions',
      'street',
      'city',
      'postcode',
      'country'
    ])
      if ((draft[field] ?? '').trim().isEmpty ||
          (field == 'postcode' && !isValidUkPostcode(draft[field]!)))
        field,
    if (draft['jobType'] != 'negotiable' &&
        (draft['rate'] ?? '').trim().isEmpty)
      'rate',
  ];
  return (
    values: changed,
    issues: issues,
    missing: missing,
    linkedSite: site,
    unlinkSite: site == null &&
        (changed.containsKey('site') ||
            vacancyVoiceAddressFields.any(changed.containsKey)),
  );
}
