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
import '../services/service_taxonomy_repository.dart';
import '../theme/app_profile_widgets.dart';

class ServiceDirectoryEntry extends StatefulWidget {
  const ServiceDirectoryEntry(
      {super.key,
      required this.uid,
      this.iconOnly = false,
      this.repository,
      this.catalogue,
      this.authIds});
  final String uid;
  final bool iconOnly;
  final ServiceDirectoryRepository? repository;
  final ServiceTaxonomyRepository? catalogue;
  final Stream<String?>? authIds;

  @override
  State<ServiceDirectoryEntry> createState() => _EntryState();
}

class _EntryState extends State<ServiceDirectoryEntry> {
  late final _repository = widget.repository ?? ServiceDirectoryRepository();
  late final _available = _repository.available().onError((_, __) => false);
  late final _authIds = widget.authIds ??
      FirebaseAuth.instance.authStateChanges().map((user) => user?.uid);

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
        future: _available,
        builder: (context, snapshot) {
          if (snapshot.data != true) return const SizedBox.shrink();
          final name = mobileStrings(context).servicesDirectory;
          void open() => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => _DirectoryAccount(
                  uid: widget.uid,
                  authIds: _authIds,
                  child: ServiceDirectoryPage(
                      repository: _repository,
                      catalogue: widget.catalogue,
                      uid: widget.uid,
                      authIds: _authIds),
                ),
              ));
          const icon = Icon(Icons.home_repair_service_outlined);
          return widget.iconOnly
              ? IconButton.filledTonal(
                  tooltip: name, onPressed: open, icon: icon)
              : Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                      onPressed: open, icon: icon, label: Text(name)));
        },
      );
}

class _DirectoryAccount extends StatelessWidget {
  const _DirectoryAccount(
      {required this.uid, required this.authIds, required this.child});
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
                    title: Text(mobileStrings(context).servicesDirectory)),
              ),
      );
}

class ServiceDirectoryPage extends StatefulWidget {
  const ServiceDirectoryPage(
      {super.key,
      required this.repository,
      this.catalogue,
      this.uid,
      this.authIds});
  final ServiceDirectoryRepository repository;
  final ServiceTaxonomyRepository? catalogue;
  final String? uid;
  final Stream<String?>? authIds;

  @override
  State<ServiceDirectoryPage> createState() => _DirectoryState();
}

class _DirectoryState extends State<ServiceDirectoryPage> {
  static const _radii = [5, 10, 25, 50, 100];
  late final _catalogue = widget.catalogue ?? ServiceTaxonomyRepository();
  final _query = TextEditingController();
  final _location = TextEditingController();
  final _language = TextEditingController();
  final _path = <ServiceTaxonomyEntry>[];
  final _catalogueRows = <ServiceTaxonomyEntry>[];
  final _rows = <Map<String, dynamic>>[];
  final _images = <(String, String), Future<Uint8List>>{};
  List<DirectoryPlace> _places = [];
  ServiceTaxonomyEntry? _target;
  DirectoryPlace? _origin;
  bool _online = true, _locating = false, _busy = false, _searched = false;
  bool _loadingCatalogue = true,
      _catalogueFailed = false,
      _showCatalogue = true;
  int _radius = 25, _browsing = 0, _searching = 0, _locatingAt = 0;
  String? _cursor, _catalogueCursor, _catalogueQuery, _error, _locationError;
  Map<String, dynamic> _applied = const {};

  @override
  void initState() {
    super.initState();
    _browse();
  }

  @override
  void dispose() {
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
    _searching++;
    _busy = false;
    _searched = false;
    _rows.clear();
    _cursor = null;
    _error = null;
  }

  void _chooseScope(ServiceTaxonomyEntry item) {
    setState(() {
      _clearResults();
      _target = item;
      _catalogueQuery = null;
      _query.clear();
      if (_branch(item)) {
        _path.removeWhere((part) => part.id != item.parentId);
        _path.add(item);
      } else {
        _showCatalogue = false;
      }
    });
    if (_branch(item)) _browse();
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
        if (term.length >= 2) 'query': term,
        if (_language.text.trim().isNotEmpty) 'language': _language.text.trim(),
        if (target != null)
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
      final response = await widget.repository
          .search(_applied, cursor: append ? _cursor : null);
      if (!mounted || version != _searching) return;
      setState(() {
        final seen = _rows.map((row) => row['providerId']).toSet();
        _rows.addAll(directoryList(response['items'])
            .where((row) => seen.add(row['providerId'])));
        _cursor = response['nextCursor'] as String?;
      });
    } on FirebaseFunctionsException catch (error) {
      if (mounted && version == _searching) {
        setState(() => _error = error.code == 'resource-exhausted'
            ? s.servicesDirectoryRefine
            : s.servicesDirectoryError);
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
          ? _images.putIfAbsent(
              (provider, id), () => widget.repository.image(provider, id))
          : null;

  @override
  Widget build(BuildContext context) {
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
      appBar: AppBar(title: Text(s.servicesDirectory)),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(
              controller: _query,
              maxLength: 40,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(_clearResults),
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                  counterText: '',
                  hintText: s.servicesDirectorySearch,
                  prefixIcon: const Icon(Icons.search))),
          const SizedBox(height: 8),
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
                    label: Text(s.servicesDirectoryClasses)),
                if (_query.text.trim().length >= 2)
                  OutlinedButton(
                      onPressed: () {
                        setState(() {
                          _showCatalogue = true;
                          _catalogueQuery = _query.text.trim();
                        });
                        _browse();
                      },
                      child: Text(s.servicesSelect)),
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
                      }),
              ]),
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
                      })),
            if (_loadingCatalogue) const LinearProgressIndicator(),
            if (_catalogueFailed)
              TextButton(onPressed: _browse, child: Text(s.retry)),
            if (!_loadingCatalogue &&
                !_catalogueFailed &&
                _catalogueRows.isEmpty)
              Text(s.servicesNoMatches),
            for (final item in _catalogueRows)
              ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.label(locale)),
                  subtitle: item.officialCode == null
                      ? null
                      : Text(item.officialCode!),
                  trailing:
                      Icon(_branch(item) ? Icons.chevron_right : Icons.add),
                  onTap: () => _chooseScope(item)),
            if (_catalogueCursor != null && !_loadingCatalogue)
              TextButton(
                  onPressed: () => _browse(next: true),
                  child: Text(s.servicesMore)),
            const Divider(),
          ],
          Wrap(spacing: 8, runSpacing: 4, children: [
            ChoiceChip(
                label: Text(s.servicesDirectoryOnline),
                selected: _online,
                onSelected: (_) => setState(() {
                      _online = true;
                      _clearResults();
                    })),
            ChoiceChip(
                label: Text(s.servicesDirectoryLocal),
                selected: !_online,
                onSelected: (_) => setState(() {
                      _online = false;
                      _clearResults();
                    })),
          ]),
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
                    counterText: '', labelText: s.servicesDirectoryLocation)),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton(
                  onPressed: _locating ? null : _locate,
                  child: Text(s.servicesDirectoryFindPlace)),
              OutlinedButton.icon(
                  onPressed: _locating ? null : () => _locate(current: true),
                  icon: const Icon(Icons.my_location),
                  label: Text(s.servicesDirectoryCurrent)),
            ]),
            if (_locating) const LinearProgressIndicator(),
            if (localError != null) Text(localError),
            if (_places.isNotEmpty) ...[
              Text(s.servicesDirectoryChoosePlace),
              for (final place in _places)
                ListTile(
                    title: Text(place.label),
                    onTap: () => _chooseOrigin(place)),
            ],
            if (_origin != null) Text(_origin!.label),
            DropdownButtonFormField<int>(
                initialValue: _radius,
                isExpanded: true,
                decoration:
                    InputDecoration(labelText: s.servicesDirectoryRadius),
                items: [
                  for (final r in _radii)
                    DropdownMenuItem(
                        value: r, child: Text('$r ${s.servicesDirectoryMiles}'))
                ],
                onChanged: (value) => setState(() {
                      _radius = value ?? 25;
                      _clearResults();
                    })),
            const SizedBox(height: 8),
          ],
          TextField(
              controller: _language,
              maxLength: 40,
              onChanged: (_) => setState(_clearResults),
              decoration: InputDecoration(
                  counterText: '', labelText: s.servicesDirectoryLanguage)),
          const SizedBox(height: 8),
          Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                  onPressed: _busy || _locating ? null : _search,
                  icon: const Icon(Icons.search),
                  label: Text(s.servicesDirectoryFind))),
          if (_searched && _applied['mode'] == 'local')
            Text(s.servicesDirectoryDistance),
          const SizedBox(height: 8),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null) Text(_error!),
          if (_searched && !_busy && _error == null && _rows.isEmpty) ...[
            Text(s.servicesDirectoryNoResults,
                style: Theme.of(context).textTheme.titleMedium),
            if (!_online)
              TextButton(
                  onPressed: () {
                    setState(() => _online = true);
                    _search(online: true);
                  },
                  child: Text(s.servicesDirectoryOnline)),
          ],
          for (final row in _rows)
            _DirectoryCard(
                key: ValueKey(row['providerId']),
                row: row,
                image: () => _image(row['providerId'], row['logo']),
                onOpen: () =>
                    Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) {
                        final profile = ServiceDirectoryProfilePage(
                            repository: widget.repository,
                            providerId: row['providerId'] as String);
                        final uid = widget.uid;
                        final ids = widget.authIds;
                        return uid == null || ids == null
                            ? profile
                            : _DirectoryAccount(
                                uid: uid, authIds: ids, child: profile);
                      },
                    ))),
          if (_cursor != null && !_busy)
            TextButton(
                onPressed: () => _search(append: true),
                child: Text(s.servicesMore)),
        ]),
      ))),
    );
  }
}

String _text(Map row, String key) => row[key] as String? ?? '';
String _service(Map row) =>
    [row['name'], row['code']].whereType<String>().join(' · ');

class _DirectoryCard extends StatelessWidget {
  const _DirectoryCard(
      {super.key,
      required this.row,
      required this.image,
      required this.onOpen});
  final Map<String, dynamic> row;
  final Future<Uint8List>? Function() image;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final locale = Localizations.localeOf(context).languageCode;
    final distance = row['distanceMiles'];
    return Card(
        child: InkWell(
            onTap: onOpen,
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
                          )),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                        Text(_text(row, 'displayName'),
                            style: Theme.of(context).textTheme.titleMedium),
                        if (row['sponsored'] == true)
                          Text(s.servicesDirectorySponsored,
                              style: Theme.of(context).textTheme.labelLarge),
                        Wrap(spacing: 8, runSpacing: 4, children: [
                          if (_text(row, 'townCity').isNotEmpty)
                            Text(_text(row, 'townCity')),
                          if (distance is num)
                            Text(
                                '${NumberFormat('0.#', locale).format(distance)} ${s.servicesDirectoryMiles}'),
                          if (row['online'] == true) Text(s.servicesOnline),
                        ]),
                        if (row['rating'] case final num rating)
                          Text(
                              '★ ${NumberFormat('0.#', locale).format(rating)} (${row['reviewCount']})'),
                        if (_text(row, 'spokenLanguages').isNotEmpty)
                          Text(_text(row, 'spokenLanguages')),
                        Text(
                            directoryList(row['services'])
                                .map(_service)
                                .join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                      ])),
                  const Icon(Icons.chevron_right),
                ],
              ),
            )));
  }
}

class ServiceDirectoryProfilePage extends StatefulWidget {
  const ServiceDirectoryProfilePage(
      {super.key,
      required this.repository,
      required this.providerId,
      this.contactOpened,
      this.openUrl});
  final ServiceDirectoryRepository repository;
  final String providerId;
  final void Function(String providerId, DirectoryContact contact)?
      contactOpened;
  final Future<bool> Function(Uri)? openUrl;

  @override
  State<ServiceDirectoryProfilePage> createState() => _ProfileState();
}

class _ProfileState extends State<ServiceDirectoryProfilePage> {
  int _galleryLimit = 6;
  late Future<Map<String, dynamic>> _profile =
      widget.repository.profile(widget.providerId);
  final _images = <String, Future<Uint8List>>{};

  Future<Uint8List>? _image(Object? id) => id is String
      ? _images.putIfAbsent(
          id, () => widget.repository.image(widget.providerId, id))
      : null;

  Future<void> _open(DirectoryContact action, Uri target) async {
    final s = mobileStrings(context);
    try {
      final open = widget.openUrl ??
          (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
      if (await open(target)) {
        widget.contactOpened?.call(widget.providerId, action);
        return;
      }
    } catch (_) {
      // A missing phone/email handler should leave the profile usable.
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.servicesDirectoryContactError)));
    }
  }

  Future<void> _report() async {
    final s = mobileStrings(context);
    final choice = await showDialog<(String, String)>(
        context: context, builder: (_) => const _ReportDialog());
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
        appBar: AppBar(title: Text(s.profile)),
        body: SafeArea(
            child: FutureBuilder(
          future: _profile,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                  child: OutlinedButton.icon(
                      onPressed: () => setState(() => _profile =
                          widget.repository.profile(widget.providerId)),
                      icon: const Icon(Icons.refresh),
                      label: Text(s.retry)));
            }
            final row = snapshot.data;
            if (row == null) {
              return const Center(child: CircularProgressIndicator());
            }
            final media = row['media'] as Map? ?? const {};
            final gallery =
                (media['gallery'] as List? ?? const []).whereType<String>();
            final contacts = directoryContacts(row['contacts'] as Map?);
            final reviews = directoryList(row['reviews']);
            final locale = Localizations.localeOf(context).languageCode;
            return Center(
                child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: ListView(padding: const EdgeInsets.all(16), children: [
                FutureBuilder<Uint8List>(
                    future: _image(media['logo']),
                    builder: (_, logo) => FutureBuilder<Uint8List>(
                        future: _image(media['cover']),
                        builder: (_, cover) => StroykaProfileHeader(
                              title: _text(row, 'displayName'),
                              subtitle: _text(row, 'townCity'),
                              fallbackIcon: Icons.business,
                              margin: EdgeInsets.zero,
                              privateAvatar:
                                  logo.hasData ? MemoryImage(logo.data!) : null,
                              privateCover: cover.hasData
                                  ? MemoryImage(cover.data!)
                                  : null,
                            ))),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final action in contacts.entries)
                    OutlinedButton.icon(
                        onPressed: () => _open(action.key, action.value),
                        icon: Icon(switch (action.key) {
                          DirectoryContact.call => Icons.phone_outlined,
                          DirectoryContact.email => Icons.email_outlined,
                          DirectoryContact.website => Icons.open_in_new,
                        }),
                        label: Text(switch (action.key) {
                          DirectoryContact.call => s.servicesDirectoryCall,
                          DirectoryContact.email => s.servicesDirectoryEmail,
                          DirectoryContact.website =>
                            s.servicesDirectoryWebsite,
                        })),
                ]),
                const SizedBox(height: 12),
                if (_text(row, 'bio').isNotEmpty) Text(_text(row, 'bio')),
                if (_text(row, 'spokenLanguages').isNotEmpty)
                  Text(_text(row, 'spokenLanguages')),
                if (row['online'] == true) Text(s.servicesOnline),
                if (row['inPerson'] == true) Text(s.servicesInPerson),
                const Divider(),
                for (final item in directoryList(row['services']))
                  ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(_service(item))),
                if (gallery.isNotEmpty) ...[
                  const Divider(),
                  Text(s.servicesGallery),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final id in gallery.take(_galleryLimit))
                      SizedBox.square(
                          dimension: 96,
                          child: FutureBuilder<Uint8List>(
                            future: _image(id),
                            builder: (_, snapshot) => snapshot.hasData
                                ? Image.memory(snapshot.data!,
                                    fit: BoxFit.cover)
                                : const Icon(Icons.image_outlined),
                          )),
                  ]),
                  if (gallery.length > _galleryLimit)
                    TextButton(
                      onPressed: () => setState(() => _galleryLimit += 6),
                      child: Text(s.servicesMore),
                    ),
                ],
                const Divider(),
                Text(s.servicesReviews,
                    style: Theme.of(context).textTheme.titleMedium),
                if (row['rating'] case final num rating)
                  Text(
                      '★ ${NumberFormat('0.#', locale).format(rating)} (${row['reviewCount']})'),
                if (reviews.isEmpty) Text(s.servicesReviewsEmpty),
                for (final review in reviews)
                  ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(_text(review, 'author')),
                      subtitle: Text(_text(review, 'text')),
                      trailing: Text('★ ${review['rating']}')),
                Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                        onPressed: _report,
                        icon: const Icon(Icons.flag_outlined),
                        label: Text(s.servicesDirectoryReport))),
              ]),
            ));
          },
        )));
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
      'fraud': s.servicesDirectoryFraud
    };
    return AlertDialog(
      title: Text(s.servicesDirectoryReport),
      scrollable: true,
      content: SizedBox(
          width: 380,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _reason,
                items: [
                  for (final item in reasons.entries)
                    DropdownMenuItem(
                        value: item.key,
                        child: Text(item.value,
                            maxLines: 2, overflow: TextOverflow.ellipsis))
                ],
                onChanged: (value) => setState(() => _reason = value)),
            const SizedBox(height: 8),
            TextField(
                controller: _note,
                maxLines: 3,
                maxLength: 600,
                decoration:
                    InputDecoration(labelText: s.servicesDirectoryNote)),
          ])),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        OutlinedButton(
            onPressed: _reason == null
                ? null
                : () => Navigator.pop(context, (_reason!, _note.text.trim())),
            child: Text(s.servicesDirectorySend))
      ],
    );
  }
}
