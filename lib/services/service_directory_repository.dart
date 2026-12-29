import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'geocoding_service.dart';
import 'service_taxonomy_repository.dart';

class ServiceDirectoryRepository {
  ServiceDirectoryRepository({TaxonomyCall? call, GeocodingService? geocoding})
    : _real = call == null,
      _geocoding = geocoding ?? GeocodingService(),
      _call =
          call ??
          ((name, data) async {
            final response = await FirebaseFunctions.instance
                .httpsCallable(name)
                .call<dynamic>(data)
                .timeout(const Duration(seconds: 12));
            return Map<String, dynamic>.from(response.data as Map);
          });

  final bool _real;
  String? _viewer;
  final _expires = <String, DateTime>{};
  final _cachedImages = <String, Future<Uint8List>>{};
  final TaxonomyCall _call;
  final GeocodingService _geocoding;

  Future<bool> available() async =>
      (await _call('serviceDirectoryAvailable', {}))['enabled'] == true;

  Future<List<DirectoryPlace>> places(String text) async {
    final data = await _call('findServiceDirectoryLocalities', {'name': text});
    return directoryList(data['items'])
        .map(
          (item) => DirectoryPlace(
            [item['name'], item['area']]
                .whereType<String>()
                .where((part) => part.isNotEmpty)
                .toSet()
                .join(', '),
            LatLng(
              (item['lat'] as num).toDouble(),
              (item['lng'] as num).toDouble(),
            ),
          ),
        )
        .toList();
  }

  Future<DirectoryPlace?> postcode(String text) async {
    final result = await _geocoding.lookupUKPostcode(text);
    return result == null
        ? null
        : DirectoryPlace(result.postcode, LatLng(result.lat, result.lng));
  }

  Future<LatLng?> position({bool requestPermission = true}) async {
    var permission = await Geolocator.checkPermission();
    if (requestPermission && permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }
    final result = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.low,
      timeLimit: const Duration(seconds: 12),
    );
    return LatLng(
      double.parse(result.latitude.toStringAsFixed(3)),
      double.parse(result.longitude.toStringAsFixed(3)),
    );
  }

  final _searches = <String, Future<Map<String, dynamic>>>{};
  Future<Map<String, dynamic>> search(
    Map<String, dynamic> filters, {
    String? cursor,
  }) async {
    final payload = <String, dynamic>{
      ...filters,
      if (cursor != null) 'cursor': cursor,
    };
    if (!_real) return _call('searchServiceDirectory', payload);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Sign in required');
    final key = '$uid:${jsonEncode(payload)}';
    final request = _searches.putIfAbsent(
      key,
      () => _call(
        'searchServiceDirectory',
        payload,
      ).timeout(const Duration(seconds: 10)),
    );
    try {
      final response = await request;
      if (FirebaseAuth.instance.currentUser?.uid != uid) {
        throw StateError('Session changed');
      }
      return response;
    } finally {
      if (identical(_searches[key], request)) _searches.remove(key);
    }
  }

  // Data is scoped to one signed-in session. Do not cache contact details or media permissions.
  final _profilePreview =
      <String, ({DateTime until, Map<String, dynamic> data})>{};
  Map<String, dynamic>? recentProfile(String id) {
    if (!_real) return null;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || _profileViewer != uid) return null;
    final cached = _profilePreview[id];
    if (cached == null || !DateTime.now().isBefore(cached.until)) return null;
    return Map<String, dynamic>.of(cached.data);
  }

  String? _profileViewer;
  final _inFlight = <String, Future<Map<String, dynamic>>>{};
  Future<Map<String, dynamic>> profile(String id) async {
    final uid = _real ? FirebaseAuth.instance.currentUser?.uid : '';
    if (uid == null) throw StateError('Sign in required');
    if (_profileViewer != uid) {
      _profilePreview.clear();
      _profileViewer = uid;
    }
    final key = '$uid:$id';
    final pending = _inFlight.putIfAbsent(
      key,
      () => _call('getServiceDirectoryProfile', {
        'providerId': id,
      }).timeout(const Duration(seconds: 10)),
    );
    try {
      final value = await pending;
      if (_real && FirebaseAuth.instance.currentUser?.uid != uid) {
        throw StateError('Session changed');
      }
      if (_real && _profileViewer == uid) {
        if (_profilePreview.length >= 5)
          _profilePreview.remove(_profilePreview.keys.first);
        _profilePreview[id] = (
          until: DateTime.now().add(const Duration(seconds: 20)),
          data: {
            for (final k in [
              'displayName',
              'providerType',
              'townCity',
              'bio',
              'services',
              'spokenLanguages',
              'online',
              'inPerson',
              'providerId',
            ])
              if (value.containsKey(k)) k: value[k],
          },
        );
      }
      return value;
    } finally {
      if (identical(_inFlight[key], pending)) _inFlight.remove(key);
    }
  }

  Future<Uint8List> image(String provider, String id) async {
    if (!_real) return _fetchImage(provider, id);
    final viewer = FirebaseAuth.instance.currentUser?.uid;
    if (viewer == null) throw StateError('Authentication required');
    if (_viewer != viewer) {
      _cachedImages.clear();
      _expires.clear();
      _viewer = viewer;
    }
    final key = '$viewer:$provider:$id';
    if (_expires[key]?.isBefore(DateTime.now()) == true) {
      _cachedImages.remove(key);
      _expires.remove(key);
    }
    if (_cachedImages.length >= 16 && !_cachedImages.containsKey(key)) {
      _expires.remove(_cachedImages.keys.first);
      _cachedImages.remove(_cachedImages.keys.first);
    }
    final read = _cachedImages.putIfAbsent(
      key,
      () => _fetchImage(provider, id).timeout(const Duration(seconds: 12)),
    );
    try {
      final data = await read;
      if (FirebaseAuth.instance.currentUser?.uid != viewer) {
        throw StateError('Account changed');
      }
      if (_cachedImages.containsKey(key))
        _expires.putIfAbsent(
          key,
          () => DateTime.now().add(const Duration(minutes: 2)),
        );
      return data;
    } catch (_) {
      if (identical(_cachedImages[key], read)) _cachedImages.remove(key);
      rethrow;
    }
  }

  Future<Uint8List> _fetchImage(String provider, String id) async =>
      base64Decode(
        (await _call('getServiceDirectoryImage', {
              'providerId': provider,
              'id': id,
            }))['jpegBase64']
            as String,
      );

  Future<void> report(String provider, String reason, String note) async =>
      _call('reportServiceDirectoryProvider', {
        'providerId': provider,
        'reason': reason,
        'note': note,
      });
}

class DirectoryPlace {
  const DirectoryPlace(this.label, this.point);
  final String label;
  final LatLng point;
}

List<Map<String, dynamic>> directoryList(Object? value) =>
    (value as List? ?? [])
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();

enum DirectoryContact { call, email, website, address }

Map<DirectoryContact, Uri> directoryContacts(Map? data) {
  final contacts = <DirectoryContact, Uri>{};
  final phone = data?['telephone'];
  if (phone is String && RegExp(r'^[+() .0-9-]{6,35}$').hasMatch(phone)) {
    final number = phone.replaceAll(RegExp(r'[^+0-9]'), '');
    if (RegExp(r'^\+?[0-9]{7,20}$').hasMatch(number)) {
      contacts[DirectoryContact.call] = Uri(scheme: 'tel', path: number);
    }
  }
  final email = data?['businessEmail'];
  if (email is String &&
      RegExp(r'^[a-zA-Z0-9.!+_%-]+@[a-zA-Z0-9.-]+\.[a-zA-Z0-9-]+$')
          .hasMatch(email)) {
    contacts[DirectoryContact.email] = Uri(scheme: 'mailto', path: email);
  }
  final website = data?['website'];
  final url = website is String && !RegExp(r'\s').hasMatch(website)
      ? Uri.tryParse(website)
      : null;
  if (url != null &&
      url.scheme == 'https' &&
      url.host.contains('.') &&
      url.userInfo.isEmpty &&
      !url.authority.contains('@')) {
    contacts[DirectoryContact.website] = url;
  }
  final address = data?['businessAddress'];
  if (address is String && address.trim().isNotEmpty) {
    contacts[DirectoryContact.address] = Uri.https(
      'www.google.com',
      '/maps/search/',
      {'api': '1', 'query': address.trim()},
    );
  }
  return contacts;
}
