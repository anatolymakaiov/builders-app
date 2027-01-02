import '../web_app/widgets/web_page_container.dart';
import '../web_app/widgets/web_panel.dart';
import '../web_app/theme/web_breakpoints.dart';
import '../web_app/widgets/web_design_components.dart' show WebPageHeader;
import 'service_chat_document.dart';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../web_app/theme/web_theme.dart' show WebToolbar, WebTheme;

import 'dart:async';

import 'private_chat_media.dart';

import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/mobile_strings.dart';
import '../models/service_taxonomy_entry.dart';
import '../services/address_lookup_service.dart';
import '../services/service_directory_repository.dart';
import '../services/service_review_repository.dart';
import '../services/service_taxonomy_repository.dart';
import '../theme/app_theme.dart';
import '../theme/stroyka_background.dart';
import 'service_provider_profile_content.dart';
import 'service_conversation_views.dart';
import 'service_review_views.dart';
import 'service_spoken_languages.dart';

class ServiceDirectoryEntry extends StatefulWidget {
  const ServiceDirectoryEntry({
    super.key,
    required this.uid,
    this.iconOnly = false,
    this.inProfileToolbar = false,
    this.mobileCatalogue = false,
    this.initialLocality,
    this.repository,
    this.catalogue,
    this.authIds,
  });
  final String uid;
  final bool iconOnly;
  final bool inProfileToolbar;
  final bool mobileCatalogue;
  final String? initialLocality;
  final ServiceDirectoryRepository? repository;
  final ServiceTaxonomyRepository? catalogue;
  final Stream<String?>? authIds;

  @override
  State<ServiceDirectoryEntry> createState() => _EntryState();
}

class _EntryState extends State<ServiceDirectoryEntry> {
  late final _repository = widget.repository ?? ServiceDirectoryRepository();
  late final _catalogue = widget.catalogue ?? ServiceTaxonomyRepository.shared;
  late final _available = _repository.available().onError((_, __) => false);
  @override
  void initState() {
    super.initState();
    if (widget.catalogue == null && widget.repository == null) {
      _available
          .then((allowed) async {
            if (allowed && mounted) await _catalogue.preload();
          })
          .catchError((Object _) {});
    }
  }

  late final _authIds =
      widget.authIds ??
      FirebaseAuth.instance.authStateChanges().map((user) => user?.uid);

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _available,
    builder: (context, snapshot) {
      if (snapshot.data != true) return const SizedBox.shrink();
      final name = mobileStrings(context).servicesDirectory;
      void open() => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => directoryHostPage(
            context,
            _DirectoryAccount(
              uid: widget.uid,
              authIds: _authIds,
              child: ServiceDirectoryPage(
                repository: _repository,
                catalogue: _catalogue,
                uid: widget.uid,
                authIds: _authIds,
                mobileCatalogue: widget.mobileCatalogue,
                initialLocality: widget.initialLocality,
              ),
            ),
          ),
        ),
      );
      const icon = Icon(Icons.handshake_outlined);
      if (widget.inProfileToolbar && !widget.iconOnly) {
        return FilledButton.tonalIcon(
          onPressed: open,
          icon: icon,
          label: Text(name),
        );
      }
      if (widget.mobileCatalogue && widget.iconOnly) {
        return IconButton(tooltip: name, onPressed: open, icon: icon);
      }
      return widget.iconOnly
          ? IconButton.filledTonal(tooltip: name, onPressed: open, icon: icon)
          : Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: open,
                icon: icon,
                label: Text(name),
              ),
            );
    },
  );
}

class DirectoryWebHost extends InheritedWidget {
  const DirectoryWebHost({
    super.key,
    required this.header,
    required super.child,
  });
  final WidgetBuilder header;
  @override
  bool updateShouldNotify(DirectoryWebHost oldWidget) =>
      header != oldWidget.header;
}

Widget directoryHostPage(BuildContext origin, Widget child) {
  final host = origin.getInheritedWidgetOfExactType<DirectoryWebHost>();
  if (!kIsWeb || host == null) return child;
  return DirectoryWebHost(
    header: host.header,
    child: Scaffold(
      body: Column(
        children: [
          Builder(builder: host.header),
          Expanded(child: child),
        ],
      ),
    ),
  );
}

class _DirectoryAccount extends StatelessWidget {
  const _DirectoryAccount({
    required this.uid,
    required this.authIds,
    required this.child,
  });
  final String uid;
  final Stream<String?> authIds;
  final Widget child;

  @override
  Widget build(BuildContext context) => StreamBuilder<String?>(
    stream: authIds,
    initialData: uid,
    builder: (context, snapshot) => snapshot.data == uid
        ? child
        : Scaffold(
            appBar: AppBar(
              title: Text(mobileStrings(context).servicesDirectory),
            ),
          ),
  );
}

class ServiceDirectoryPage extends StatefulWidget {
  const ServiceDirectoryPage({
    super.key,
    required this.repository,
    this.catalogue,
    this.uid,
    this.authIds,
    this.mobileCatalogue = false,
    this.initialLocality,
    this.advancedSearch = false,
    this.initialScope,
    this.initialOrigin,
    this.initialOnline = true,
    this.initialRatingOrder = false,
  });
  final ServiceDirectoryRepository repository;
  final ServiceTaxonomyRepository? catalogue;
  final String? uid;
  final Stream<String?>? authIds;
  final bool mobileCatalogue;
  final String? initialLocality;
  final bool advancedSearch;
  final ServiceTaxonomyEntry? initialScope;
  final DirectoryPlace? initialOrigin;
  final bool initialOnline, initialRatingOrder;

  @override
  State<ServiceDirectoryPage> createState() => _DirectoryState();
}

class _DirectoryState extends State<ServiceDirectoryPage> {
  static const _radii = [5, 10, 25, 50, 100];
  late final _catalogue = widget.catalogue ?? ServiceTaxonomyRepository.shared;
  final _query = TextEditingController();
  final _location = TextEditingController();
  final _language = TextEditingController();
  final _path = <ServiceTaxonomyEntry>[];
  final _catalogueRows = <ServiceTaxonomyEntry>[];
  final _selectedServices = <String, ServiceTaxonomyEntry>{};
  bool _matchAny = false;
  Set<String>? _availableLanguages;
  Timer? _suggestionsDelay;
  final _rows = <Map<String, dynamic>>[];
  final _images = <(String, String), Future<Uint8List>>{};
  List<DirectoryPlace> _places = [];
  ServiceTaxonomyEntry? _target;
  DirectoryPlace? _origin;
  bool _online = true, _locating = false, _busy = false, _searched = false;
  bool _advanced = false, _ratingOrder = false;
  bool _autoLocating = false;
  bool _loadingCatalogue = true,
      _catalogueFailed = false,
      _showCatalogue = true;
  int _radius = 25, _browsing = 0, _searching = 0, _locatingAt = 0;
  String? _cursor, _catalogueCursor, _catalogueQuery, _error, _locationError;
  Map<String, dynamic> _applied = const {};

  @override
  void initState() {
    super.initState();
    _advanced = widget.advancedSearch;
    _target = widget.initialScope;
    _origin = widget.initialOrigin;
    _online = widget.initialOnline;
    _ratingOrder =
        widget.initialRatingOrder || (widget.mobileCatalogue && _online);
    _location.text = widget.initialLocality?.trim() ?? '';
    if (_advanced && _target != null && _branch(_target!)) _path.add(_target!);
    _browse();
  }

  @override
  void dispose() {
    _suggestionsDelay?.cancel();
    _query.dispose();
    _location.dispose();
    _language.dispose();
    super.dispose();
  }

  Future<void> _browse({bool next = false}) async {
    final version = ++_browsing;
    final parent = _path.lastOrNull;
    final term = _catalogueQuery;
    final cursor = next ? _catalogueCursor : null;
    setState(() {
      _loadingCatalogue = true;
      _catalogueFailed = false;
      if (!next) {
        _catalogueRows.clear();
        _catalogueCursor = null;
      }
    });
    try {
      final page = term != null
          ? await _catalogue.search(term, cursor: cursor)
          : parent == null
          ? await _catalogue.categories(cursor: cursor)
          : parent.type == ServiceTaxonomyType.category
          ? await _catalogue.subcategories(parent.id, cursor: cursor)
          : await _catalogue.services(parent.id, cursor: cursor);
      if (!mounted || version != _browsing) return;
      setState(() {
        _catalogueRows.addAll(page.items);
        _catalogueCursor = page.nextCursor;
      });
    } catch (_) {
      if (mounted && version == _browsing) {
        setState(() => _catalogueFailed = true);
      }
    } finally {
      if (mounted && version == _browsing) {
        setState(() => _loadingCatalogue = false);
      }
    }
  }

  bool _branch(ServiceTaxonomyEntry item) =>
      item.type == ServiceTaxonomyType.category ||
      item.type == ServiceTaxonomyType.subcategory;

  void _clearResults() {
    _availableLanguages = null;
    _searching++;
    _busy = false;
    _searched = false;
    _rows.clear();
    _cursor = null;
    _error = null;
  }

  void _chooseScope(ServiceTaxonomyEntry item) {
    if (_advanced && !_branch(item)) {
      setState(() {
        if (_selectedServices.length < 12) _selectedServices[item.id] = item;
        _target = null;
        _query.clear();
        _catalogueQuery = null;
        _clearResults();
      });
      _browse();
      return;
    }
    setState(() {
      _clearResults();
      _target = item;
      _catalogueQuery = null;
      if (!_advanced || !_branch(item)) _query.clear();
      if (_branch(item)) {
        final parent = _path.indexWhere((part) => part.id == item.parentId);
        if (parent >= 0) {
          _path.removeRange(parent + 1, _path.length);
        } else if (_path.lastOrNull?.id != item.parentId) {
          _path.clear();
        }
        _path.add(item);
      } else if (!widget.mobileCatalogue) {
        _showCatalogue = false;
      }
    });
    if (_branch(item)) _browse();
    if (!_advanced) _automaticSearch();
  }

  void _backCatalogue() {
    setState(() {
      if (_target == _path.lastOrNull && _path.isNotEmpty) _path.removeLast();
      _target = _path.lastOrNull;
      _catalogueQuery = null;
      _clearResults();
    });
    _browse();
    _automaticSearch();
  }

  Future<void> _automaticSearch() async {
    if (_target == null) return;
    if (!_online && _origin == null) {
      final request = ++_locatingAt;
      setState(() => _autoLocating = true);
      try {
        final point = await widget.repository.position(
          requestPermission: false,
        );
        if (!mounted || request != _locatingAt || _online) return;
        if (point != null) {
          _chooseOrigin(
            DirectoryPlace(
              mobileStrings(context).servicesDirectoryCurrent,
              point,
            ),
          );
        }
      } catch (_) {
        // A saved locality remains usable when device positioning is unavailable.
      } finally {
        if (mounted && request == _locatingAt) {
          setState(() => _autoLocating = false);
        }
      }
      if (!mounted || request != _locatingAt || _online) return;
      if (_origin == null && _location.text.trim().length >= 2) {
        await _locate();
        if (!mounted || _online) return;
      }
      if (_origin == null) return;
    }
    await _search();
  }

  void _chooseOrigin(DirectoryPlace origin) {
    setState(() {
      _clearResults();
      _origin = origin;
      _online = false;
      _places = [];
      _locationError = null;
    });
  }

  Future<void> _locate({bool current = false}) async {
    final version = ++_locatingAt;
    final input = _location.text.trim();
    final s = mobileStrings(context);
    setState(() {
      _clearResults();
      _origin = null;
      _locating = true;
      _locationError = null;
      _places = [];
    });
    try {
      DirectoryPlace? single;
      var matches = <DirectoryPlace>[];
      if (current) {
        final point = await widget.repository.position();
        if (point != null) {
          single = DirectoryPlace(s.servicesDirectoryCurrent, point);
        }
      } else if (isValidUkPostcode(input)) {
        single = await widget.repository.postcode(input);
      } else if (input.length > 1) {
        matches = await widget.repository.places(input);
      }
      if (!mounted || version != _locatingAt) return;
      if (single != null || matches.length == 1) {
        _chooseOrigin(single ?? matches.single);
      } else {
        setState(() {
          _places = matches;
          if (matches.isEmpty) {
            _locationError = current ? 'denied' : 'not_found';
          }
        });
      }
    } catch (_) {
      if (mounted && version == _locatingAt) {
        setState(() => _locationError = current ? 'denied' : 'lookup_failed');
      }
    } finally {
      if (mounted && version == _locatingAt) setState(() => _locating = false);
    }
  }

  Future<void> _search({bool append = false, bool online = false}) async {
    if (!append && !_online && !online && _origin == null) {
      await _locate();
      if (!mounted || _origin == null) return;
    }
    if (!mounted) return;
    final version = ++_searching;
    final s = mobileStrings(context);
    if (!append) {
      final target = _target;
      final term = _query.text.trim();
      final point = _origin?.point;
      _applied = {
        'mode': _online || online ? 'online' : 'local',
        if (!_online && !online && point != null) ...{
          'origin': {'lat': point.latitude, 'lng': point.longitude},
          'radius': _radius,
        },
        if (term.length >= 2 && _selectedServices.isEmpty) 'query': term,
        if (_selectedServices.isNotEmpty)
          'serviceIds': _selectedServices.keys.toList(),
        if (_selectedServices.isNotEmpty) 'matchAny': _matchAny,
        if (_language.text.trim().isNotEmpty) 'language': _language.text.trim(),
        if (widget.mobileCatalogue && _ratingOrder) 'sort': 'rating',
        if (target != null && _selectedServices.isEmpty)
          switch (target.type) {
            ServiceTaxonomyType.category => 'categoryId',
            ServiceTaxonomyType.subcategory => 'subcategoryId',
            _ => 'serviceId',
          }: target.id,
      };
    }
    setState(() {
      _busy = true;
      _error = null;
      _searched = true;
      if (!append) {
        _rows.clear();
        _cursor = null;
        _images.clear();
      }
    });
    try {
      final response = await widget.repository.search(
        _applied,
        cursor: append ? _cursor : null,
      );
      if (!mounted || version != _searching) return;
      setState(() {
        final seen = _rows.map((row) => row['providerId']).toSet();
        _rows.addAll(
          directoryList(response['items'])
              .where((row) => seen.add(row['providerId'])),
        );
        _cursor = response['nextCursor'] as String?;
        if (response['availableLanguages'] is List) {
          _availableLanguages = (response['availableLanguages'] as List)
              .whereType<String>()
              .toSet();
        }
      });
    } on FirebaseFunctionsException catch (error) {
      if (mounted && version == _searching) {
        setState(
          () => _error = error.code == 'resource-exhausted'
              ? s.servicesDirectoryRefine
              : s.servicesDirectoryError,
        );
      }
    } catch (_) {
      if (mounted && version == _searching) {
        setState(() => _error = s.servicesDirectoryError);
      }
    } finally {
      if (mounted && version == _searching) setState(() => _busy = false);
    }
  }

  Future<Uint8List>? _image(Object? provider, Object? id) =>
      provider is String && id is String
      ? _images.putIfAbsent((
          provider,
          id,
        ), () => widget.repository.image(provider, id))
      : null;

  void _openAdvanced() {
    final uid = widget.uid;
    final ids = widget.authIds;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) {
          final page = ServiceDirectoryPage(
            repository: widget.repository,
            catalogue: _catalogue,
            uid: uid,
            authIds: ids,
            mobileCatalogue: true,
            advancedSearch: true,
            initialScope: _target,
            initialLocality: _location.text,
            initialOrigin: _origin,
            initialOnline: _online,
            initialRatingOrder: _ratingOrder,
          );
          return directoryHostPage(
            context,
            uid == null || ids == null
                ? page
                : _DirectoryAccount(uid: uid, authIds: ids, child: page),
          );
        },
      ),
    );
  }

  void _changeMode(bool online) {
    if (_online == online) return;
    setState(() {
      _online = online;
      _clearResults();
      _locatingAt++;
      _autoLocating = _locating = false;
      if (online) _ratingOrder = true;
      if (!online) _ratingOrder = false;
    });
    if (!_advanced) _automaticSearch();
  }

  void _resetAdvancedFilters() {
    setState(() {
      _query.clear();
      _selectedServices.clear();
      _language.clear();
      _location.clear();
      _path.clear();
      _target = null;
      _origin = null;
      _places = [];
      _locationError = null;
      _radius = 25;
      _locatingAt++;
      _locating = false;
      _catalogueQuery = null;
      _clearResults();
    });
    _browse();
  }

  Widget _providerCard(Map<String, dynamic> row) => _DirectoryCard(
    key: ValueKey(row['providerId']),
    row: row,
    image: () => _image(row['providerId'], row['logo']),
    onOpen: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) {
          final page = ServiceDirectoryProfilePage(
            repository: widget.repository,
            providerId: row['providerId'] as String,
            serviceId: _target != null && !_branch(_target!)
                ? _target!.id
                : null,
            reviews: ServiceReviewRepository(),
          );
          final uid = widget.uid;
          final ids = widget.authIds;
          return directoryHostPage(
            context,
            uid == null || ids == null
                ? page
                : _DirectoryAccount(uid: uid, authIds: ids, child: page),
          );
        },
      ),
    ),
  );

  Widget _sortControl() {
    final s = mobileStrings(context);
    if (kIsWeb && _online)
      return SizedBox(
        height: WebToolbar.controlHeight,
        child: OutlinedButton.icon(
          onPressed: () {
            setState(() => _ratingOrder = true);
            _search();
          },
          icon: const Icon(Icons.sort),
          label: Text(s.servicesSortRating),
        ),
      );
    if (kIsWeb)
      return SizedBox(
        height: WebToolbar.controlHeight,
        child: SegmentedButton<bool>(
          showSelectedIcon: false,
          selected: {_ratingOrder},
          style: WebToolbar.segmentStyle,
          onSelectionChanged: (value) {
            setState(() => _ratingOrder = value.single);
            _search();
          },
          segments: [
            if (!_online)
              ButtonSegment(value: false, label: Text(s.servicesSortDistance)),
            ButtonSegment(value: true, label: Text(s.servicesSortRating)),
          ],
        ),
      );
    return Wrap(
      spacing: 8,
      children: [
        if (!_online)
          ChoiceChip(
            label: Text(s.servicesSortDistance),
            selected: !_ratingOrder,
            onSelected: (_) {
              setState(() => _ratingOrder = false);
              _search();
            },
          ),
        ChoiceChip(
          label: Text(s.servicesSortRating),
          selected: _ratingOrder,
          onSelected: (selected) {
            setState(() => _ratingOrder = selected);
            _search();
          },
        ),
      ],
    );
  }

  Widget _catalogueTile(ServiceTaxonomyEntry entry, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        minVerticalPadding: 12,
        horizontalTitleGap: 12,
        leading: Icon(switch (entry.rootId) {
          'accounting_tax' => Icons.calculate_outlined,
          'legal_support' => Icons.gavel_outlined,
          'training_certification' => Icons.school_outlined,
          _ => Icons.handshake_outlined,
        }, color: AppColors.navy),
        title: Text(
          label,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        trailing: const Icon(Icons.chevron_right, color: AppColors.navy),
        onTap: () => _chooseScope(entry),
      ),
    ),
  );

  Widget _mobileBrowser(BuildContext context) {
    final s = mobileStrings(context);
    final selected = _target;
    final working = _busy || _autoLocating || _locating;
    final showChildren = selected == null || _branch(selected);
    Widget section(String title) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(color: Colors.white),
      ),
    );
    return PopScope(
      canPop: selected == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && selected != null) _backCatalogue();
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.navy,
          foregroundColor: Colors.white,
          title: Text(s.servicesDirectory),
          leading: selected == null
              ? null
              : BackButton(onPressed: _backCatalogue),
          actions: [
            IconButton(
              tooltip: s.servicesAdvancedSearch,
              onPressed: _openAdvanced,
              icon: const Icon(Icons.search),
            ),
          ],
        ),
        body: CustomPaint(
          painter: const BlueprintDecorationPainter(
            fillColor: AppColors.deep,
            lineColor: AppColors.blueprintLine,
            gridColor: AppColors.blueprintLine,
            radius: 0,
            subtle: true,
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        ChoiceChip(
                          backgroundColor: AppColors.surface,
                          selectedColor: AppColors.action,
                          checkmarkColor: Colors.white,
                          labelStyle: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: !_online ? Colors.white : AppColors.ink,
                          ),
                          label: Text(s.servicesDirectoryLocal),
                          selected: !_online,
                          onSelected: (_) => _changeMode(false),
                        ),
                        ChoiceChip(
                          backgroundColor: AppColors.surface,
                          selectedColor: AppColors.action,
                          checkmarkColor: Colors.white,
                          labelStyle: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: _online ? Colors.white : AppColors.ink,
                          ),
                          label: Text(s.servicesDirectoryOnline),
                          selected: _online,
                          onSelected: (_) => _changeMode(true),
                        ),
                      ],
                    ),
                    section(selected?.name ?? s.servicesCategoryHeading),
                    if (showChildren) ...[
                      if (_loadingCatalogue) const LinearProgressIndicator(),
                      if (_catalogueFailed)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton.tonal(
                            onPressed: _browse,
                            child: Text(s.retry),
                          ),
                        ),
                      for (final entry in _catalogueRows)
                        _catalogueTile(entry, entry.name),
                      if (_catalogueCursor != null && !_loadingCatalogue)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton.tonal(
                            onPressed: () => _browse(next: true),
                            child: Text(s.servicesMore),
                          ),
                        ),
                    ],
                    if (selected != null) ...[
                      section(s.servicesMatchingProviders),
                      if (working) const LinearProgressIndicator(),
                      if (!working && !_online && _origin == null)
                        ListTile(
                          tileColor: AppColors.surfaceAlt,
                          leading: const Icon(Icons.place_outlined),
                          title: Text(s.servicesDirectoryChoosePlace),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _openAdvanced,
                        ),
                      if (_searched && _error == null)
                        Align(alignment: Alignment.centerLeft, child: _sortControl()),
                      if (_error != null)
                        Text(_error!, style: const TextStyle(color: Colors.white)),
                      if (_searched && !working && _error == null && _rows.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            s.servicesMobileNoProviders,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      for (final row in _rows) _providerCard(row),
                      if (_cursor != null && !working)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton.tonal(
                            onPressed: () => _search(append: true),
                            child: Text(s.servicesMore),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_advanced) return _mobileBrowser(context);
    final s = mobileStrings(context);
    final locale = Localizations.localeOf(context).languageCode;
    final scope = _target;
    final localError = switch (_locationError) {
      'denied' => s.servicesDirectoryCurrentDenied,
      'not_found' => s.servicesDirectoryNoPlace,
      'lookup_failed' => s.servicesDirectoryLocationFailed,
      _ => null,
    };
    return Scaffold(
      backgroundColor: _advanced ? AppColors.surface : null,
      appBar: kIsWeb
          ? null
          : AppBar(
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
              titleSpacing: 4,
              title: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _advanced ? s.servicesAdvancedSearch : s.servicesDirectory,
                ),
              ),
              actions: _advanced
                  ? [
                      IconButton(
                        tooltip: s.clearFilters,
                        onPressed: _resetAdvancedFilters,
                        icon: const Icon(Icons.filter_alt_off_outlined),
                      ),
                    ]
                  : null,
            ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kIsWeb ? 1280 : 960),
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(16),
              children: [
                if (kIsWeb)
                  WebPageHeader(
                    title: _advanced
                        ? s.servicesAdvancedSearch
                        : s.servicesDirectory,
                    leading: IconButton.outlined(
                      tooltip: s.back,
                      onPressed: () => Navigator.maybePop(context),
                      icon: const Icon(Icons.arrow_back),
                    ),
                    actions: [
                      if (_advanced)
                        IconButton(
                          tooltip: s.clearFilters,
                          icon: const Icon(Icons.filter_alt_off_outlined),
                          onPressed: _resetAdvancedFilters,
                        ),
                    ],
                  ),
                if (kIsWeb) const SizedBox(height: 12),
                TextField(
                  controller: _query,
                  maxLength: 40,
                  textInputAction: TextInputAction.search,
                  onChanged: (value) {
                    setState(_clearResults);
                    _suggestionsDelay?.cancel();
                    _suggestionsDelay = Timer(
                      const Duration(milliseconds: 280),
                      () {
                        if (!mounted) return;
                        setState(() {
                          _catalogueQuery = value.trim().length >= 2
                              ? value.trim()
                              : null;
                          _showCatalogue = true;
                        });
                        _browse();
                      },
                    );
                  },
                  onSubmitted: (_) => _search(),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: s.servicesSearchOnly,
                    isDense: kIsWeb ? true : null,
                    constraints: kIsWeb
                        ? const BoxConstraints.tightFor(
                            height: WebToolbar.controlHeight,
                          )
                        : null,
                    contentPadding: kIsWeb ? WebToolbar.fieldPadding : null,
                    border: kIsWeb ? const OutlineInputBorder() : null,
                    prefixIcon: const Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 8),
                if (_selectedServices.isNotEmpty) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final item in _selectedServices.values)
                        InputChip(
                          label: Text(item.name),
                          onDeleted: () => setState(() {
                            _selectedServices.remove(item.id);
                            _clearResults();
                          }),
                        ),
                    ],
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.servicesMatchAny),
                    value: _matchAny,
                    onChanged: (value) => setState(() {
                      _matchAny = value == true;
                      _clearResults();
                    }),
                  ),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          _showCatalogue = !_showCatalogue;
                          _catalogueQuery = null;
                        });
                        if (_showCatalogue) _browse();
                      },
                      icon: const Icon(Icons.category_outlined),
                      label: Text(s.servicesDirectoryClasses),
                    ),
                    if (_query.text.trim().length >= 2)
                      OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _showCatalogue = true;
                            _catalogueQuery = _query.text.trim();
                          });
                          _browse();
                        },
                        child: Text(s.servicesSelect),
                      ),
                    if (scope != null)
                      InputChip(
                        label: Text(scope.label(locale)),
                        onDeleted: () {
                          setState(() {
                            _target = null;
                            _path.clear();
                            _catalogueQuery = null;
                            _clearResults();
                          });
                          _browse();
                        },
                      ),
                  ],
                ),
                if (_showCatalogue) ...[
                  if (_path.isNotEmpty || _catalogueQuery != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.arrow_back),
                        label: Text(s.back),
                        onPressed: () {
                          setState(() {
                            if (_catalogueQuery == null) _path.removeLast();
                            _catalogueQuery = null;
                            _target = _path.lastOrNull;
                            _clearResults();
                          });
                          _browse();
                        },
                      ),
                    ),
                  if (_loadingCatalogue) const LinearProgressIndicator(),
                  if (_catalogueFailed)
                    TextButton(onPressed: _browse, child: Text(s.retry)),
                  if (!_loadingCatalogue &&
                      !_catalogueFailed &&
                      _catalogueRows.isEmpty)
                    Text(s.servicesNoMatches),
                  for (final item in _catalogueRows)
                    if (_advanced)
                      _catalogueTile(item, item.name)
                    else
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(item.label(locale)),
                        subtitle: item.officialCode == null
                            ? null
                            : Text(item.officialCode!),
                        trailing: Icon(
                          _branch(item) ? Icons.chevron_right : Icons.add,
                        ),
                        onTap: () => _chooseScope(item),
                      ),
                  if (_catalogueCursor != null && !_loadingCatalogue)
                    TextButton(
                      onPressed: () => _browse(next: true),
                      child: Text(s.servicesMore),
                    ),
                  const Divider(),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    ChoiceChip(
                      backgroundColor: AppColors.surface,
                      selectedColor: AppColors.action,
                      checkmarkColor: Colors.white,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _online ? Colors.white : AppColors.ink,
                      ),
                      label: Text(s.servicesDirectoryOnline),
                      selected: _online,
                      onSelected: _advanced
                          ? (_) => _changeMode(true)
                          : (_) => setState(() {
                              _online = true;
                              _clearResults();
                            }),
                    ),
                    ChoiceChip(
                      backgroundColor: AppColors.surface,
                      selectedColor: AppColors.action,
                      checkmarkColor: Colors.white,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: !_online ? Colors.white : AppColors.ink,
                      ),
                      label: Text(s.servicesDirectoryLocal),
                      selected: !_online,
                      onSelected: _advanced
                          ? (_) => _changeMode(false)
                          : (_) => setState(() {
                              _online = false;
                              _clearResults();
                            }),
                    ),
                  ],
                ),
                if (!_online) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _location,
                    maxLength: 80,
                    onChanged: (_) {
                      setState(() {
                        _locatingAt++;
                        _locating = false;
                        _origin = null;
                        _places = [];
                        _locationError = null;
                        _clearResults();
                      });
                    },
                    onSubmitted: (_) => _locate(),
                    decoration: InputDecoration(
                      counterText: '',
                      labelText: s.servicesDirectoryLocation,
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: _locating ? null : _locate,
                        child: Text(s.servicesDirectoryFindPlace),
                      ),
                      OutlinedButton.icon(
                        onPressed: _locating
                            ? null
                            : () => _locate(current: true),
                        icon: const Icon(Icons.my_location),
                        label: Text(s.servicesDirectoryCurrent),
                      ),
                    ],
                  ),
                  if (_locating) const LinearProgressIndicator(),
                  if (localError != null) Text(localError),
                  if (_places.isNotEmpty) ...[
                    Text(s.servicesDirectoryChoosePlace),
                    for (final place in _places)
                      ListTile(
                        title: Text(place.label),
                        onTap: () => _chooseOrigin(place),
                      ),
                  ],
                  if (_origin != null) Text(_origin!.label),
                  DropdownButtonFormField<int>(
                    initialValue: _radius,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: s.servicesDirectoryRadius,
                    ),
                    items: [
                      for (final r in _radii)
                        DropdownMenuItem(
                          value: r,
                          child: Text('$r ${s.servicesDirectoryMiles}'),
                        ),
                    ],
                    onChanged: (value) => setState(() {
                      _radius = value ?? 25;
                      _clearResults();
                    }),
                  ),
                  const SizedBox(height: 8),
                ],
                ServiceSpokenLanguagePicker(
                  value: _language.text,
                  available: _availableLanguages,
                  onChanged: (value) => setState(() {
                    _language.text = value;
                    _clearResults();
                  }),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(
                      style: kIsWeb ? WebToolbar.primaryActionStyle : null,
                      onPressed: _busy || _locating ? null : _search,
                      icon: const Icon(Icons.search),
                      label: Text(s.servicesDirectoryFind),
                    ),
                    if (kIsWeb && _advanced && _searched && _error == null)
                      _sortControl(),
                  ],
                ),
                if (_searched && _applied['mode'] == 'local')
                  Text(s.servicesDirectoryDistance),
                if (!kIsWeb && _advanced && _searched && _error == null)
                  _sortControl(),
                const SizedBox(height: 8),
                if (_busy) const LinearProgressIndicator(),
                if (_error != null) Text(_error!),
                if (_searched && !_busy && _error == null && _rows.isEmpty) ...[
                  Text(
                    _advanced
                        ? s.servicesMobileNoProviders
                        : s.servicesDirectoryNoResults,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (!_online)
                    TextButton(
                      onPressed: () {
                        setState(() => _online = true);
                        _search(online: true);
                      },
                      child: Text(s.servicesDirectoryOnline),
                    ),
                ],
                for (final row in _rows)
                  _DirectoryCard(
                    key: ValueKey(row['providerId']),
                    row: row,
                    image: () => _image(row['providerId'], row['logo']),
                    onOpen: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) {
                          final profile = ServiceDirectoryProfilePage(
                            repository: widget.repository,
                            providerId: row['providerId'] as String,
                            serviceId: _target != null && !_branch(_target!)
                                ? _target!.id
                                : null,
                            reviews: ServiceReviewRepository(),
                          );
                          final uid = widget.uid;
                          final ids = widget.authIds;
                          return directoryHostPage(
                            context,
                            uid == null || ids == null
                                ? profile
                                : _DirectoryAccount(
                                    uid: uid,
                                    authIds: ids,
                                    child: profile,
                                  ),
                          );
                        },
                      ),
                    ),
                  ),
                if (_cursor != null && !_busy)
                  TextButton(
                    onPressed: () => _search(append: true),
                    child: Text(s.servicesMore),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _text(Map row, String key) => row[key] as String? ?? '';
String _service(Map row) =>
    [row['name'], row['code']].whereType<String>().join(' · ');

class _DirectoryCard extends StatelessWidget {
  const _DirectoryCard({
    super.key,
    required this.row,
    required this.image,
    required this.onOpen,
  });
  final Map<String, dynamic> row;
  final Future<Uint8List>? Function() image;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final locale = Localizations.localeOf(context).languageCode;
    final distance = row['distanceMiles'];
    return StroykaSurface(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FutureBuilder<Uint8List>(
                future: image(),
                builder: (_, snapshot) => CircleAvatar(
                  radius: 22,
                  backgroundImage: snapshot.hasData
                      ? MemoryImage(snapshot.data!)
                      : null,
                  child: snapshot.hasData
                      ? null
                      : const Icon(Icons.business_outlined),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      _text(row, 'displayName'),
                      style: AppTypography.cardTitle,
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (_text(row, 'townCity').isNotEmpty)
                          Text(_text(row, 'townCity')),
                        if (distance is num)
                          Text(
                            '${NumberFormat('0.#', locale).format(distance)} ${s.servicesDirectoryMiles}',
                          ),
                        if (row['online'] == true) Text(s.servicesOnline),
                      ],
                    ),
                    if (row['rating'] case final num rating)
                      Text(
                        '★ ${NumberFormat('0.#', locale).format(rating)} (${row['reviewCount']})',
                      ),
                    if (_text(row, 'spokenLanguages').isNotEmpty)
                      Text(_text(row, 'spokenLanguages')),
                    Text(
                      directoryList(row['services']).map(_service).join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class ServiceDirectoryProfilePage extends StatefulWidget {
  const ServiceDirectoryProfilePage({
    super.key,
    required this.repository,
    required this.providerId,
    this.reviews,
    this.contactOpened,
    this.openUrl,
    this.serviceId,
  });
  final ServiceDirectoryRepository repository;
  final String providerId;
  final String? serviceId;
  final ServiceReviewRepository? reviews;
  final void Function(String providerId, DirectoryContact contact)?
  contactOpened;
  final Future<bool> Function(Uri)? openUrl;

  @override
  State<ServiceDirectoryProfilePage> createState() => _ProfileState();
}

class _ProfileState extends State<ServiceDirectoryProfilePage> {
  int _galleryLimit = 6;
  late Future<Map<String, dynamic>> _profile = _readProfile();
  Future<Map<String, dynamic>> _readProfile() async {
    final owner = widget.providerId;
    final result = await widget.repository
        .profile(owner)
        .timeout(const Duration(seconds: 10));
    if (mounted && widget.providerId == owner) {
      final media = result['media'];
      if (media is Map) {
        for (final k in ['logo', 'cover']) {
          final photo = _image(media[k]);
          if (photo != null)
            unawaited(photo.then<void>((_) {}, onError: (Object _) {}));
        }
      }
    }
    return result;
  }

  @override
  void didUpdateWidget(covariant ServiceDirectoryProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.providerId != widget.providerId ||
        oldWidget.repository != widget.repository) {
      _images.clear();
      _profile = _readProfile();
    }
  }

  final _images = <String, Future<Uint8List>>{};

  @override
  void dispose() {
    _images.clear();
    super.dispose();
  }

  void _message(
    Map<String, dynamic> row, {
    String? serviceId,
    String? serviceName,
  }) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ServiceConversationPage(
          uid: uid,
          providerId: widget.providerId,
          providerName: _text(row, 'displayName'),
          serviceId: serviceId,
          serviceName: serviceName,
        ),
      ),
    );
  }

  Future<Uint8List>? _image(Object? id) => id is String
      ? _images.putIfAbsent(
          id,
          () => widget.repository
              .image(widget.providerId, id)
              .timeout(const Duration(seconds: 12)),
        )
      : null;

  Future<void> _open(DirectoryContact action, Uri target) async {
    final s = mobileStrings(context);
    final repo = widget.reviews;
    if (repo != null && action != DirectoryContact.address) {
      unawaited(repo.contact(widget.providerId, action).onError((_, __) {}));
    }
    try {
      final open =
          widget.openUrl ??
          (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
      if (await open(target)) {
        widget.contactOpened?.call(widget.providerId, action);
        return;
      }
    } catch (_) {
      // A missing phone/email handler should leave the profile usable.
    }
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(s.servicesDirectoryContactError)));
    }
  }

  Future<void> _report() async {
    final s = mobileStrings(context);
    final choice = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _ReportDialog(),
    );
    if (choice == null || !mounted) return;
    var result = s.servicesDirectoryReported;
    try {
      await widget.repository.report(widget.providerId, choice.$1, choice.$2);
    } catch (_) {
      result = s.servicesDirectoryReportFailed;
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    return Scaffold(
      appBar: kIsWeb ? null : AppBar(title: Text(s.profile)),
      body: SafeArea(
        child: FutureBuilder(
          future: _profile,
          initialData: widget.repository.recentProfile(widget.providerId),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _profile = _readProfile()),
                  icon: const Icon(Icons.refresh),
                  label: Text(s.retry),
                ),
              );
            }
            final row = snapshot.data;
            if (row == null) {
              return const Center(child: CircularProgressIndicator());
            }
            final media = row['media'] as Map? ?? const {};
            final gallery = (media['gallery'] as List? ?? const [])
                .whereType<String>();
            final contacts = directoryContacts(row['contacts'] as Map?);
            final services = directoryList(row['services']);
            final scope = services
                .where((item) => item['id'] == widget.serviceId)
                .firstOrNull;
            Widget frame({required Widget child}) => kIsWeb
                ? WebPageContainer(child: child)
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 960),
                      child: child,
                    ),
                  );
            return frame(
              child: ListView(
                padding: kIsWeb ? EdgeInsets.zero : const EdgeInsets.all(16),
                children: [
                  FutureBuilder<Uint8List>(
                    future: _image(media['logo']),
                    builder: (_, logo) => FutureBuilder<Uint8List>(
                      future: _image(media['cover']),
                      builder: (_, cover) => kIsWeb
                          ? _PublicWebCover(
                              name: _text(row, 'displayName'),
                              type: row['providerType'] == null
                                  ? _text(row, 'townCity')
                                  : providerTypeLabel(s, row['providerType']),
                              logo: logo.data,
                              cover: cover.data,
                              actions: [
                                SizedBox(
                                  height: WebToolbar.controlHeight,
                                  child: FilledButton.icon(
                                    style: WebToolbar.primaryActionStyle,
                                    onPressed: () => _message(
                                      row,
                                      serviceId: scope?['id'] as String?,
                                      serviceName: scope?['name'] as String?,
                                    ),
                                    icon: const Icon(Icons.chat_outlined),
                                    label: Text(s.message),
                                  ),
                                ),
                                if (MediaQuery.sizeOf(context).width <
                                    WebBreakpoints.narrow)
                                  IconButton.filledTonal(
                                    onPressed: _report,
                                    tooltip: s.servicesDirectoryReport,
                                    icon: const Icon(Icons.flag_outlined),
                                  )
                                else SizedBox(
                                  height: WebToolbar.controlHeight,
                                  child: OutlinedButton.icon(
                                    onPressed: _report,
                                    icon: const Icon(Icons.flag_outlined),
                                    label: Text(s.servicesDirectoryReport),
                                  ),
                                ),
                              ],
                            )
                          : StroykaProfileHeader(
                              avatarSize: kIsWeb ? 104 : 88,
                              title: _text(row, 'displayName'),
                              subtitle: row['providerType'] == null
                                  ? _text(row, 'townCity')
                                  : providerTypeLabel(s, row['providerType']),
                              fallbackIcon: Icons.business,
                              margin: EdgeInsets.zero,
                              leftBottomAction: kIsWeb
                                  ? null
                                  : IconButton.filledTonal(
                                      iconSize: 21,
                                      style: IconButton.styleFrom(
                                        backgroundColor: AppColors.surface,
                                        foregroundColor: AppColors.navy,
                                        minimumSize: const Size.square(44),
                                      ),
                                      tooltip: s.message,
                                      onPressed: () => _message(
                                        row,
                                        serviceId: scope?['id'] as String?,
                                        serviceName: scope?['name'] as String?,
                                      ),
                                      icon: const Icon(
                                        Icons.chat_bubble_outline,
                                        color: AppColors.navy,
                                      ),
                                    ),
                              rightBottomAction: kIsWeb
                                  ? null
                                  : IconButton.filledTonal(
                                      iconSize: 21,
                                      style: IconButton.styleFrom(
                                        backgroundColor: AppColors.surface,
                                        foregroundColor: AppColors.navy,
                                        minimumSize: const Size.square(44),
                                      ),
                                      tooltip: s.servicesDirectoryReport,
                                      onPressed: _report,
                                      icon: const Icon(
                                        Icons.flag_outlined,
                                        color: AppColors.navy,
                                      ),
                                    ),
                              privateAvatar: logo.hasData
                                  ? MemoryImage(logo.data!)
                                  : null,
                              privateCover: cover.hasData
                                  ? MemoryImage(cover.data!)
                                  : null,
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ServiceProviderProfileContent(
                    data: row,
                    services: directoryList(row['services'])
                        .map(_service)
                        .toList(),
                    contacts: ServiceProviderContacts(data: row, onOpen: _open),
                    onAddress: contacts[DirectoryContact.address] == null
                        ? null
                        : () => _open(
                            DirectoryContact.address,
                            contacts[DirectoryContact.address]!,
                          ),
                    photos: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (gallery.isEmpty) Text(s.noWorkPhotos),
                        LayoutBuilder(
                          builder: (context, bounds) {
                            final edge = ((bounds.maxWidth - 16) / 3).clamp(
                              0.0,
                              132.0,
                            );
                            return Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final id in gallery.take(_galleryLimit))
                                  SizedBox.square(
                                    dimension: edge,
                                    child: FutureBuilder<Uint8List>(
                                      future: _image(id),
                                      builder: (_, snapshot) {
                                        if (snapshot.hasError) {
                                          return IconButton(
                                            tooltip: s.retry,
                                            icon: const Icon(Icons.refresh),
                                            onPressed: () => setState(
                                              () => _images.remove(id),
                                            ),
                                          );
                                        }
                                        final bytes = snapshot.data;
                                        if (bytes == null) {
                                          return const Center(
                                            child: CircularProgressIndicator(),
                                          );
                                        }
                                        return InkWell(
                                          onTap: () {
                                            final photos = gallery.toList();
                                            Navigator.push<void>(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => ChatPhotoViewer(
                                                  photos: [
                                                    for (final photo in photos)
                                                      (retry) {
                                                        if (retry)
                                                          _images.remove(photo);
                                                        return _image(photo)!;
                                                      },
                                                  ],
                                                  start: photos.indexOf(id),
                                                  save: (i) async {
                                                    final data = await _image(
                                                      photos[i],
                                                    )!;
                                                    if (mounted) {
                                                      await saveChatFile(
                                                        data,
                                                        'photo-' +
                                                            (i + 1).toString() +
                                                            '.jpg',
                                                        'image/jpeg',
                                                      );
                                                    }
                                                  },
                                                ),
                                              ),
                                            );
                                          },
                                          child: Image.memory(
                                            bytes,
                                            fit: BoxFit.cover,
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                        if (gallery.length > _galleryLimit)
                          TextButton(
                            onPressed: () => setState(() => _galleryLimit += 6),
                            child: Text(s.servicesMore),
                          ),
                      ],
                    ),
                    reviews: ServicePublicReviews(
                      profile: row,
                      repository: widget.reviews,
                      onChanged: () {
                        setState(() => _profile = _readProfile());
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();
  @override
  State<_ReportDialog> createState() => _ReportState();
}

class _ReportState extends State<_ReportDialog> {
  final _note = TextEditingController();
  String? _reason;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final reasons = {
      'misleading': s.servicesDirectoryMisleading,
      'contacts': s.servicesDirectoryContacts,
      'content': s.servicesDirectoryContent,
      'claims': s.servicesDirectoryClaims,
      'fraud': s.servicesDirectoryFraud,
    };
    return AlertDialog(
      title: Text(s.servicesDirectoryReport),
      scrollable: true,
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _reason,
              items: [
                for (final item in reasons.entries)
                  DropdownMenuItem(
                    value: item.key,
                    child: Text(
                      item.value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) => setState(() => _reason = value),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              maxLines: 3,
              maxLength: 600,
              decoration: InputDecoration(labelText: s.servicesDirectoryNote),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        OutlinedButton(
          onPressed: _reason == null
              ? null
              : () => Navigator.pop(context, (_reason!, _note.text.trim())),
          child: Text(s.servicesDirectorySend),
        ),
      ],
    );
  }
}

class _PublicWebCover extends StatelessWidget {
  const _PublicWebCover({
    required this.name,
    required this.type,
    required this.logo,
    required this.cover,
    required this.actions,
  });
  final String name, type;
  final Uint8List? logo, cover;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) {
    final small = MediaQuery.sizeOf(context).width < WebBreakpoints.narrow;
    final size = small ? 72.0 : 150.0;
    return WebPanel(
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: small ? 224 : 320,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (cover != null)
              Image.memory(cover!, fit: BoxFit.cover)
            else
              const ColoredBox(color: WebTheme.deep),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    WebTheme.deep.withValues(alpha: 0.1),
                    WebTheme.deep.withValues(alpha: 0.72),
                  ],
                ),
              ),
            ),
            Positioned(
              top: small ? 12 : 22,
              left: small ? 12 : 22,
              right: small ? 12 : 22,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton.filledTonal(
                    tooltip: mobileStrings(context).back,
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 10,
                      runSpacing: 6,
                      children: actions,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: small ? 16 : 30,
              bottom: small ? 20 : 28,
              right: 16,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  CircleAvatar(
                    radius: size / 2,
                    backgroundColor: Colors.white,
                    child: CircleAvatar(
                      radius: size / 2 - 4,
                      backgroundImage: logo == null ? null : MemoryImage(logo!),
                      child: logo == null
                          ? const Icon(Icons.business, size: 42)
                          : null,
                    ),
                  ),
                  SizedBox(width: small ? 16 : 24),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: small ? 20 : 34,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          type,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
