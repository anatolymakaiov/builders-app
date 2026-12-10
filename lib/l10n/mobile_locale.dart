import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'generated/app_localizations.dart';

class MobileLocale extends ValueNotifier<Locale> {
  static const _guestKey = 'stroyka.mobile.locale.guest';
  MobileLocale({
    required Stream<String?> accounts,
    String? initialAccount,
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  })  : _storage = storage,
        super(const Locale('en')) {
    ready = _restore(initialAccount);
    _accounts = accounts.distinct().listen((uid) => unawaited(_restore(uid)));
  }

  final FlutterSecureStorage _storage;
  final _choices = <String, Locale>{};
  late final StreamSubscription<String?> _accounts;
  late final Future<void> ready;
  String? _key;
  String? _uid;
  bool _restoring = false;
  String? _legacyCode;
  bool _disposed = false;
  int _restoreGeneration = 0;
  Future<void> _writes = Future.value();

  Future<void> _restore(String? uid) async {
    final key =
        'stroyka.mobile.locale.${uid == null ? 'guest' : 'account.$uid'}';
    if (_key == key) return;
    final generation = ++_restoreGeneration;
    _key = key;
    _uid = uid;
    _legacyCode = null;
    final cached = _choices[key];
    _restoring = cached == null;
    value = cached ?? const Locale('en');
    if (cached != null) return;
    String? code;
    try {
      code = await _storage.read(key: key);
    } catch (_) {
      // A temporarily unavailable keychain must not block app startup.
    }
    if (!_disposed && generation == _restoreGeneration) {
      _restoring = false;
      if (!_choices.containsKey(key)) {
        final saved = _supported(code);
        if (saved != null) {
          _choices[key] = saved;
          value = saved;
        } else {
          migrateLegacyChoice(uid, _legacyCode);
        }
      }
    }
  }

  Locale? _supported(String? code) => AppLocalizations.supportedLocales
      .where((locale) => locale.languageCode == code)
      .firstOrNull;

  void migrateLegacyChoice(String? uid, String? code) {
    final key = _key;
    final locale = _supported(code);
    if (_disposed ||
        uid == null ||
        uid != _uid ||
        key == null ||
        locale == null ||
        _choices.containsKey(key)) {
      return;
    }
    _legacyCode = code;
    if (!_restoring) unawaited(select(locale).catchError((Object _) {}));
  }

  void restoreAccountChoice(String uid,
      {String? legacyChoice, required bool onboarding}) {
    migrateLegacyChoice(
      uid,
      legacyChoice ?? (onboarding ? _choices[_guestKey]?.languageCode : null),
    );
  }

  Future<void> select(Locale locale) {
    final key = _key;
    if (_disposed ||
        key == null ||
        !AppLocalizations.supportedLocales.contains(locale)) {
      return Future.value();
    }
    _choices[key] = locale;
    value = locale;
    final write = _writes
        .then((_) => _storage.write(key: key, value: locale.languageCode));
    _writes = write.then<void>((_) {}, onError: (Object _) {});
    return write;
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_accounts.cancel());
    super.dispose();
  }
}

class MobileLocaleScope extends InheritedWidget {
  const MobileLocaleScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final MobileLocale controller;

  static MobileLocale? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<MobileLocaleScope>()
      ?.controller;

  static MobileLocale? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<MobileLocaleScope>()?.controller;

  @override
  bool updateShouldNotify(MobileLocaleScope oldWidget) =>
      controller != oldWidget.controller;
}
