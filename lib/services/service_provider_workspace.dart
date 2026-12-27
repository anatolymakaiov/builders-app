import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image/image.dart' as image;
import 'package:image_picker/image_picker.dart';

import '../models/service_taxonomy_entry.dart';
import 'service_taxonomy_repository.dart';

/// Marker blocks the legacy resolver while Firebase Auth creates a new UID.
/// It contains only the normalized signup email, never credentials.
class ServiceProviderRegistrationIntent {
  const ServiceProviderRegistrationIntent();
  static const _storage = FlutterSecureStorage();
  static const _key = 'stroyka.services.signup.intent';
  static String? _inMemory;
  static Completer<void>? _attempt;

  static String normalize(String value) => value.trim().toLowerCase();
  static Future<void> start(String email) async {
    _inMemory = normalize(email);
    _attempt = Completer<void>();
    await _storage.write(key: _key, value: _inMemory);
  }

  static Future<bool> matches(String? email) async {
    if (email == null) return false;
    String? saved = _inMemory;
    if (saved == null) {
      try {
        saved = await _storage.read(key: _key);
      } catch (_) {
        return false;
      }
    }
    return saved == normalize(email);
  }

  static Future<void> waitForAttempt() async {
    await _attempt?.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () {},
    );
  }

  static void release() {
    final attempt = _attempt;
    _attempt = null;
    if (attempt != null && !attempt.isCompleted) attempt.complete();
  }

  static Future<void> clear() async {
    release();
    _inMemory = null;
    try {
      await _storage.delete(key: _key);
    } catch (_) {
      // The authoritative provider profile still wins on the next sign-in.
    }
  }
}

class SelectedProviderService {
  SelectedProviderService(
    this.id,
    this.name,
    this.rootId,
    this.parentId, {
    this.code,
  });
  factory SelectedProviderService.fromJson(Map data) => SelectedProviderService(
    data['id'] as String,
    data['name'] as String,
    data['rootId'] as String,
    data['parentId'] as String,
    code: data['code'] as String?,
  );
  factory SelectedProviderService.fromEntry(ServiceTaxonomyEntry value) =>
      SelectedProviderService(
        value.id,
        value.name,
        value.rootId,
        value.parentId!,
        code: value.officialCode,
      );

  final String id;
  final String name;
  final String rootId;
  final String parentId;
  final String? code;
}

class ProviderServiceBasket {
  ProviderServiceBasket(Iterable<SelectedProviderService> values)
    : _values = {for (final value in values) value.id: value};
  final Map<String, SelectedProviderService> _values;
  Iterable<SelectedProviderService> get values => _values.values;
  List<String> get ids => _values.keys.toList(growable: false);
  int count(String id) => values
      .where((value) => value.rootId == id || value.parentId == id)
      .length;
  bool contains(String id) => _values.containsKey(id);
  void add(SelectedProviderService value) => _values[value.id] = value;
  void remove(String id) => _values.remove(id);
}

class ProviderWorkspace {
  ProviderWorkspace(this.data);
  final Map<String, dynamic> data;
  int get step => (data['step'] as int? ?? 0).clamp(0, 6);
  int get revision => data['revision'] as int? ?? 0;
  bool get completed => data['completed'] == true;
  String? get preferredPlanId => data['preferredPlanId'] as String?;
  String get visibility => text('publicationState');
  Map get publication => data['publication'] as Map? ?? const {};
  String text(String key) => data[key] as String? ?? '';
  bool enabled(String key) => data[key] == true;
  List<SelectedProviderService> get selections =>
      (data['selections'] as List? ?? const [])
          .map((value) => SelectedProviderService.fromJson(value as Map))
          .toList();
  Map<String, dynamic> get preview =>
      Map<String, dynamic>.from(data['preview'] as Map? ?? const {});
}

class ProviderMediaItem {
  const ProviderMediaItem(this.id, this.kind);
  final String id;
  final String kind;
}

class ServiceProviderWorkspaceRepository {
  ServiceProviderWorkspaceRepository({
    FirebaseFunctions? functions,
    this._auth,
    TaxonomyCall? call,
    String? ownerUid,
  }) : _call =
           call ??
           ((name, data) async {
             if (ownerUid != null &&
                 (FirebaseAuth.instance.currentUser?.uid != ownerUid)) {
               throw FirebaseFunctionsException(
                 code: 'unauthenticated',
                 message: 'The active account changed.',
               );
             }
             final result = await (functions ?? FirebaseFunctions.instance)
                 .httpsCallable(name)
                 .call<dynamic>(data);
             return Map<String, dynamic>.from(result.data as Map);
           });

  final FirebaseAuth? _auth;
  final TaxonomyCall _call;

  Future<bool> available() async =>
      (await _call('serviceProviderRegistrationAvailable', {}))['enabled'] ==
      true;
  Future<bool> canBeginTesterRegistration() async =>
      (await _call('serviceProviderRegistrationAvailable', {}))['canBegin'] ==
      true;
  Future<void> begin({
    required String termsVersion,
    required String language,
  }) async => _call('beginServiceProviderRegistration', {
    'terms': {'version': termsVersion, 'language': language},
  });
  Future<ProviderWorkspace> get() async =>
      ProviderWorkspace(await _call('getServiceProviderWorkspace', {}));
  Future<ProviderWorkspace> save(
    int revision, {
    Map<String, dynamic> fields = const {},
    List<String>? serviceIds,
    int? step,
    String? action,
    String? preferredPlanId,
  }) async => ProviderWorkspace(
    await _call('saveServiceProviderWorkspace', {
      'revision': revision,
      'fields': fields,
      if (serviceIds != null) 'serviceIds': serviceIds,
      if (step != null) 'step': step,
      if (action != null) 'action': action,
      if (preferredPlanId != null) 'preferredPlanId': preferredPlanId,
    }),
  );
  Future<void> refreshIdentity() async {
    final user = (_auth ?? FirebaseAuth.instance).currentUser;
    await user?.reload();
    await (_auth ?? FirebaseAuth.instance).currentUser?.getIdToken(true);
  }

  Future<Map<String, dynamic>?> publicProfile(String uid) async =>
      (await FirebaseFirestore.instance
              .collection('service_provider_public_profiles')
              .doc(uid)
              .get(const GetOptions(source: Source.server)))
          .data();

  Future<List<ProviderMediaItem>> media() async {
    final response = await _call('listServiceProviderMedia', {});
    return (response['items'] as List).map((value) {
      final item = value as Map;
      return ProviderMediaItem(item['id'] as String, item['kind'] as String);
    }).toList();
  }

  Future<Uint8List> imageBytes(String id) async => base64Decode(
    (await _call('readServiceProviderMedia', {'id': id}))['jpegBase64']
        as String,
  );

  Future<bool> pickAndUpload(String kind) async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 2000,
      maxHeight: 2000,
      imageQuality: 90,
    );
    if (file == null) return false;
    await uploadPhoto(file, kind);
    return true;
  }

  Future<List<XFile>> selectPhotos() => ImagePicker().pickMultiImage(
    maxWidth: 1440,
    maxHeight: 1440,
    imageQuality: 80,
    requestFullMetadata: false,
  );

  Future<Uint8List?> selectHeaderPhoto() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1440,
      maxHeight: 1440,
      imageQuality: 80,
      requestFullMetadata: false,
    );
    return file == null ? null : await preparePhoto(file);
  }

  Future<Uint8List> preparePhoto(XFile file) async {
    if (await file.length() > 15 * 1024 * 1024) throw const FormatException();
    return compute(encodeProviderImage, await file.readAsBytes());
  }

  String photoKey(Uint8List bytes) => sha256.convert(bytes).toString();

  Future<void> uploadPhoto(XFile file, String kind) async =>
      uploadPreparedPhoto(await preparePhoto(file), kind);

  Future<void> uploadPreparedPhoto(Uint8List bytes, String kind) async {
    await savePhoto(bytes, kind);
  }

  Future<String> savePhoto(Uint8List bytes, String kind) async {
    final result = await _call('addServiceProviderMedia', {
      if (['logo', 'cover', 'gallery'].contains(kind)) 'publicPhoto': true,
      'kind': kind,
      'jpegBase64': base64Encode(bytes),
    });
    return result['id'] as String;
  }

  Future<void> removeImage(String id) async =>
      _call('removeServiceProviderMedia', {'id': id});
}

Uint8List encodeProviderImage(Uint8List bytes) {
  final decoder = image.findDecoderForData(bytes);
  final info = decoder?.startDecode(bytes);
  if (info == null || info.width * info.height > 20000000) {
    throw const FormatException();
  }
  final decoded = decoder!.decodeFrame(0);
  if (decoded == null) throw const FormatException();
  final oriented = image.bakeOrientation(decoded);
  final scaled = oriented.width <= 1440 && oriented.height <= 1440
      ? oriented
      : image.copyResize(
          oriented,
          width: oriented.width >= oriented.height ? 1440 : null,
          height: oriented.height > oriented.width ? 1440 : null,
        );
  final output = image.Image(
    width: scaled.width,
    height: scaled.height,
    numChannels: 3,
  );
  image.fill(output, color: image.ColorRgb8(255, 255, 255));
  image.compositeImage(output, scaled);
  final jpeg = image.encodeJpg(output, quality: 78);
  if (jpeg.length > 3 * 1024 * 1024) throw const FormatException();
  return jpeg;
}
