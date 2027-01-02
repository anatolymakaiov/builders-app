import 'dart:typed_data';
import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb, listEquals;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/generated/app_localizations.dart';
import '../l10n/mobile_strings.dart';
import '../services/service_provider_workspace.dart';
import '../services/notification_service.dart';
import '../services/multi_account_service.dart';
import '../services/service_billing_repository.dart';
import '../services/service_review_repository.dart';
import '../services/service_taxonomy_repository.dart';
import '../theme/app_profile_widgets.dart';
import '../theme/app_cards.dart';
import '../theme/app_theme.dart' show AppColors;
import '../theme/stroyka_background.dart';
import '../web_app/portrait/portrait_web_layout.dart';
import '../web_app/shell/web_top_navigation.dart';
import '../web_app/theme/web_breakpoints.dart';
import '../web_app/theme/web_theme.dart';
import 'mobile_language_menu.dart';
import 'legal_documents.dart';
import 'service_provider_picker.dart';
import 'service_review_views.dart';
import 'service_billing_panel.dart';
import 'account_switcher.dart';
import 'service_provider_profile_content.dart';
import 'service_conversation_views.dart';
import 'service_spoken_languages.dart';
import 'service_provider_documents.dart';

class _PendingPhoto {
  _PendingPhoto(this.bytes, this.kind);
  final Uint8List bytes;
  final String kind;
  bool uploading = false;
  bool failed = false;
}

class ServiceProviderWorkspaceView extends StatefulWidget {
  const ServiceProviderWorkspaceView({
    super.key,
    required this.uid,
    required this.onSignOut,
    this.resumeCreation = false,
    this.initialWorkspace,
    this.repository,
    this.catalogue,
    this.billingRepository,
    this.webPresentation = kIsWeb,
  });

  final String uid;
  final Future<void> Function() onSignOut;
  final bool resumeCreation;
  final ProviderWorkspace? initialWorkspace;
  final ServiceProviderWorkspaceRepository? repository;
  final ServiceTaxonomyRepository? catalogue;
  final ServiceBillingRepository? billingRepository;
  final bool webPresentation;

  @override
  State<ServiceProviderWorkspaceView> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<ServiceProviderWorkspaceView>
    with WidgetsBindingObserver {
  static const _limits = {
    'displayName': 100,
    'bio': 1200,
    'townCity': 80,
    'address': 220,
    'postcode': 12,
    'telephone': 35,
    'businessEmail': 160,
    'website': 250,
    'spokenLanguages': 160,
    'professionalInfo': 600,
    'companyNumber': 12,
    'vatNumber': 32,
    'professionalMembership': 160,
    'registrationAuthority': 160,
    'licenceNumber': 80,
    'qualifications': 400,
    'certificates': 400,
    'professionalInsurance': 400,
  };
  static const _optionKeys = [
    'online',
    'inPerson',
    'publishTelephone',
    'publishEmail',
    'publishWebsite',
    'publishProfessionalInfo',
    'publishAddress',
  ];
  static const _sectionFields = <int, List<String>>{
    0: ['providerType'],
    2: [
      'displayName',
      'bio',
      'spokenLanguages',
      'professionalInfo',
      'companyNumber',
      'online',
      'inPerson',
    ],
    3: ['townCity', 'address', 'postcode', 'publishAddress'],
    4: [
      'telephone',
      'businessEmail',
      'website',
      'publishTelephone',
      'publishEmail',
      'publishWebsite',
    ],
  };
  late final _repo =
      widget.repository ??
      ServiceProviderWorkspaceRepository(ownerUid: widget.uid);
  late final _catalogue = widget.catalogue ?? ServiceTaxonomyRepository.shared;
  Future<void> _signOut() async {
    if (widget.repository == null) {
      await NotificationService.releaseServiceConversationDevice(widget.uid);
    }
    await widget.onSignOut();
  }

  final _scroll = ScrollController();
  final _text = {for (final key in _limits.keys) key: TextEditingController()};
  final _options = <String, bool>{};
  final _photos = <String, Future<Uint8List?>>{};
  final _pendingPhotos = <String, _PendingPhoto>{};
  final _removePhotos = <String>{};
  Future<Map<String, dynamic>>? _ratingSummary, _billingStatus;
  late final _billingRepo =
      widget.billingRepository ?? ServiceBillingRepository();
  List<ProviderMediaItem> _media = [];
  int _visiblePhotos = 8;
  ProviderWorkspace? _workspace;
  ProviderServiceBasket _basket = ProviderServiceBasket([]);
  String _type = 'individual_specialist';
  int _profileTab = 0;
  bool _editingProfile = false;
  int _tab = 0;
  final _visited = <int>{};
  int _mediaRevision = 0;
  int _preparing = 0;
  bool _savingPhotos = false;
  int _performanceRevision = 0;
  bool _busy = false,
      _mediaBusy = false,
      _mediaError = false,
      _loadError = false;
  bool _conflict = false;
  bool _termsAccepted = false;
  late bool _needsCreation = widget.resumeCreation;
  List<String> _missing = [];

  @override
  void initState() {
    super.initState();
    if (kIsWeb && Uri.base.queryParameters['servicesBilling'] == '1') _tab = 2;
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final controller in _text.values) {
      controller.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _tab == 3 &&
        !_editingProfile &&
        !_busy &&
        widget.repository == null) {
      _billingRepo
          .status()
          .then((billing) {
            if (mounted) _refreshPublication(billing: billing);
          })
          .onError((_, __) {});
    }
  }

  Future<void> _load() async {
    if (_needsCreation && !_termsAccepted) return;
    setState(() {
      _busy = true;
      _loadError = false;
    });
    try {
      if (_needsCreation) {
        if (FirebaseAuth.instance.currentUser?.uid != widget.uid) {
          throw StateError('Provider registration session changed');
        }
        await _repo.begin(
          termsVersion: LegalDocuments.termsAndConditions.version,
          language: Localizations.localeOf(context).languageCode,
        );
        _needsCreation = false;
        await ServiceProviderRegistrationIntent.clear();
      }
      if (widget.repository == null) {
        unawaited(_loadMedia());
        if (widget.catalogue == null) {
          unawaited(_catalogue.preload().catchError((Object _) {}));
        }
      }
      final loaded = _workspace == null && widget.initialWorkspace != null
          ? widget.initialWorkspace!
          : await _repo.get().timeout(const Duration(seconds: 10));
      if (!mounted) return;
      if (loaded.completed && widget.repository == null) {
        if (!kIsWeb) unawaited(NotificationService().saveToken(widget.uid));
        MultiAccountService().completePendingNewAccountLink().onError(
          (_, __) {},
        );
      }
      setState(() {
        _workspace = loaded;
        _basket = ProviderServiceBasket(loaded.selections);
        _type = loaded.text('providerType');
        for (final entry in _text.entries) {
          entry.value.text = loaded.text(entry.key);
        }
        for (final key in _optionKeys) {
          _options[key] = loaded.enabled(key);
        }
        _missing = [];
        _conflict = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadError = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _note(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Map<String, dynamic> _fieldsFor(int section) => {
    for (final name in _sectionFields[section] ?? const <String>[])
      name: name == 'providerType'
          ? _type
          : _options[name] ?? _text[name]!.text,
  };

  Future<bool> _save({
    Map<String, dynamic> fields = const {},
    int? step,
    List<String>? ids,
    String? action,
    String? preferredPlanId,
  }) async {
    if (_busy || _conflict || _workspace == null) return false;
    final s = mobileStrings(context);
    setState(() {
      _busy = true;
      _missing = [];
    });
    try {
      final updated = await _repo.save(
        _workspace!.revision,
        fields: fields,
        step: step,
        serviceIds: ids,
        action: action,
        preferredPlanId: preferredPlanId,
      );
      if (!mounted) return false;
      setState(() => _workspace = updated);
      if (action == 'complete' &&
          updated.completed &&
          widget.repository == null) {
        if (!kIsWeb) unawaited(NotificationService().saveToken(widget.uid));
        MultiAccountService().completePendingNewAccountLink().onError(
          (_, __) {},
        );
      }
      return true;
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return false;
      final details = error.details;
      final missing = details is Map && details['missing'] is List
          ? (details['missing'] as List).whereType<String>().toList()
          : <String>[];
      setState(() {
        _missing = missing;
        _conflict = error.code == 'aborted';
      });
      _note(
        missing.contains('activeEntitlement')
            ? s.servicesPublicationNeedsPlan
            : _conflict
            ? s.servicesDraftConflict
            : missing.isNotEmpty
            ? s.servicesRequired
            : s.servicesCouldNotSave,
      );
      return false;
    } catch (_) {
      if (mounted) _note(s.servicesCouldNotSave);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _top() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _move(int from, int to) async {
    if (await _save(fields: _fieldsFor(from), step: to) && mounted) _top();
  }

  Future<void> _openCompanyRegister(AppLocalizations s) async {
    final url = Uri.https('find-and-update.company-information.service.gov.uk');
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // The register is optional; a browser failure must not block the draft.
    }
    if (mounted) _note('${s.servicesCompanyLookup}: $url');
  }

  Future<void>? _mediaRequest;
  Future<void> _loadMedia() =>
      _mediaRequest ??= _readMedia().whenComplete(() => _mediaRequest = null);

  Future<void> _readMedia() async {
    try {
      final revision = ++_mediaRevision;
      final media = await _repo.media().timeout(const Duration(seconds: 10));
      if (!mounted || revision != _mediaRevision) return;
      _photos.removeWhere((id, _) => !media.any((item) => item.id == id));
      for (final item in media.where(
        (m) => m.kind == 'logo' || m.kind == 'cover',
      )) {
        unawaited(_bytes(item.id).then<void>((_) {}, onError: (Object _) {}));
      }
      setState(() {
        _media = media;
        _mediaError = false;
      });
    } catch (_) {
      if (mounted) setState(() => _mediaError = true);
    }
  }

  Future<void> _pickPhotos(String kind) async {
    if (_mediaBusy || _savingPhotos) return;
    setState(() => _mediaBusy = true);
    try {
      final files = await _repo.selectPhotos();
      if (!mounted || !_editingProfile) return;
      setState(() {
        _mediaBusy = false;
        _preparing++;
      });
      try {
        for (final file in files) {
          if (!mounted || !_editingProfile) return;
          try {
            final bytes = await _repo.preparePhoto(file);
            if (!mounted || !_editingProfile) return;
            setState(() {
              final key = _repo.photoKey(bytes);
              _pendingPhotos.putIfAbsent(
                '$kind:$key',
                () => _PendingPhoto(bytes, kind),
              );
            });
          } catch (_) {
            if (mounted) _note(mobileStrings(context).servicesPhotoFailed);
          }
        }
      } finally {
        if (mounted) setState(() => _preparing--);
      }
    } catch (_) {
      if (mounted) _note(mobileStrings(context).servicesPhotoFailed);
    } finally {
      if (mounted) setState(() => _mediaBusy = false);
    }
  }

  Future<void> _pickHeaderPhoto(String kind) async {
    if (_mediaBusy ||
        _savingPhotos ||
        _pendingPhotos[kind]?.uploading == true) {
      return;
    }
    setState(() => _mediaBusy = true);
    try {
      final bytes = await _repo.selectHeaderPhoto();
      if (!mounted || !_editingProfile || bytes == null) return;
      setState(() {
        _pendingPhotos.removeWhere((_, photo) => photo.kind == kind);
        _pendingPhotos[kind] = _PendingPhoto(bytes, kind);
      });
    } catch (_) {
      if (mounted) _note(mobileStrings(context).servicesPhotoFailed);
    } finally {
      if (mounted) setState(() => _mediaBusy = false);
    }
  }

  Future<void> _savePhotos() async {
    if (_mediaBusy) return;
    setState(() => _mediaBusy = true);
    try {
      final queue = _pendingPhotos.keys.toList();
      Future<void> drain() async {
        while (queue.isNotEmpty) {
          final key = queue.removeAt(0);
          if (!mounted || !_editingProfile) return;
          await _retryPhoto(key);
        }
      }

      await Future.wait([drain(), drain()]);
      for (final id in _removePhotos.toList()) {
        if (!mounted) return;
        try {
          await _repo.removeImage(id);
          if (mounted) setState(() => _removePhotos.remove(id));
        } catch (_) {
          if (mounted) _note(mobileStrings(context).servicesPhotoFailed);
        }
      }
      await _loadMedia();
    } finally {
      if (mounted) setState(() => _mediaBusy = false);
    }
  }

  Future<Uint8List?>? _image(String kind) {
    final item = _media.where((item) => item.kind == kind).firstOrNull;
    return item == null ? null : _bytes(item.id);
  }

  Future<Uint8List?> _bytes(String id) => _photos.putIfAbsent(id, () async {
    try {
      return await _repo.imageBytes(id).timeout(const Duration(seconds: 12));
    } catch (_) {
      _photos.remove(id);
      rethrow;
    }
  });

  Map<String, String> _types(AppLocalizations s) => {
    'individual_specialist': s.servicesIndividual,
    'independent_adviser': s.servicesAdviser,
    'administrative_assistant': s.servicesAssistant,
    'self_employed': s.servicesSelfEmployed,
    'sole_trader': s.servicesSoleTrader,
    'limited_company': s.servicesCompany,
    'training_organisation': s.servicesTraining,
    'other': s.servicesOther,
  };

  Map<String, String> _labels(AppLocalizations s) => {
    'providerType': s.servicesProviderType,
    'serviceIds': s.servicesSelect,
    'displayName': s.servicesPublicName,
    'bio': s.description,
    'townCity': s.townCity,
    'address': s.servicesPrivateAddress,
    'postcode': s.servicesPrivatePostcode,
    'telephone': s.servicesTelephone,
    'businessEmail': s.servicesBusinessEmail,
    'website': s.servicesWebsite,
    'spokenLanguages': s.servicesLanguages,
    'professionalInfo': s.servicesProfessional,
    'companyNumber': s.servicesCompanyNumber,
    'vatNumber': s.servicesVatNumber,
    'professionalMembership': s.servicesMembership,
    'registrationAuthority': s.servicesRegistrationAuthority,
    'licenceNumber': s.servicesLicenceNumber,
    'qualifications': s.qualifications,
    'certificates': s.certificates,
    'professionalInsurance': s.servicesInsurance,
    'delivery': s.servicesDelivery,
    'contact': s.servicesEnablePublicContact,
  };

  Widget _field(String name, String label, {int lines = 1}) => TextField(
    controller: _text[name],
    enabled: !_busy,
    maxLength: _limits[name],
    maxLines: lines,
    keyboardType: switch (name) {
      'businessEmail' => TextInputType.emailAddress,
      'telephone' => TextInputType.phone,
      'website' => TextInputType.url,
      _ => lines > 1 ? TextInputType.multiline : TextInputType.text,
    },
    decoration: InputDecoration(label: Text(label), counterText: ''),
  );

  Widget _option(String name, String label) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    value: _options[name] ?? false,
    onChanged: _busy ? null : (value) => setState(() => _options[name] = value),
  );

  Widget _section(int step, AppLocalizations s) {
    final labels = _labels(s);
    return switch (step) {
      0 => DropdownButtonFormField<String>(
        initialValue: _types(s).containsKey(_type) ? _type : null,
        isExpanded: true,
        itemHeight: null,
        decoration: InputDecoration(label: Text(s.servicesProviderType)),
        items: [
          for (final type in _types(s).entries)
            DropdownMenuItem(value: type.key, child: Text(type.value)),
        ],
        onChanged: _busy
            ? null
            : (value) {
                if (value != null) setState(() => _type = value);
              },
      ),
      1 => ServiceProviderPicker(
        catalogue: _catalogue,
        basket: _basket,
        save: () async => _editingProfile || await _save(ids: _basket.ids),
      ),
      2 => _column([
        _field('displayName', labels['displayName']!),
        _field('bio', s.description, lines: 4),
        ServiceSpokenLanguagePicker(
          value: _text['spokenLanguages']!.text,
          onChanged: (value) =>
              setState(() => _text['spokenLanguages']!.text = value),
        ),
        _option('online', s.servicesOnline),
        _option('inPerson', s.servicesInPerson),
        if (!_editingProfile)
          _field('professionalInfo', s.servicesProfessional, lines: 3),
        if (!_editingProfile && widget.repository == null)
          ServiceProviderDocuments(providerId: widget.uid),
        if (!_editingProfile &&
            (['limited_company', 'training_organisation'].contains(_type) ||
                _text['companyNumber']!.text.isNotEmpty)) ...[
          _field('companyNumber', s.servicesCompanyNumber),
          _actions([
            _action(
              s.servicesCompanyLookup,
              _busy ? null : () => _openCompanyRegister(s),
              icon: Icons.open_in_new,
            ),
          ]),
        ],
      ]),
      3 => _column([
        _field('townCity', s.townCity),
        _field('address', s.servicesPrivateAddress),
        _field('postcode', s.servicesPrivatePostcode),
        _option('publishAddress', s.servicesPublishAddress),
      ]),
      4 => _column([
        _field('telephone', s.servicesTelephone),
        _option('publishTelephone', s.servicesShowTelephone),
        _field('businessEmail', s.servicesBusinessEmail),
        _option('publishEmail', s.servicesShowEmail),
        _field('website', s.servicesWebsite),
        _option('publishWebsite', s.servicesShowWebsite),
      ]),
      5 => _preview(s, _workspace!.preview, privateDraft: _workspace),
      _ => Text(s.serviceBillingIntro),
    };
  }

  Widget _preview(
    AppLocalizations s,
    Map<String, dynamic> data, {
    ProviderWorkspace? privateDraft,
  }) {
    final location = data['location'];
    final contacts = data['contacts'];
    final ids = (data['serviceIds'] as List? ?? const []).toSet();
    final labels = _labels(s);
    final professional = privateDraft?.text('professionalInfo') ?? '';
    Widget group(String title, List<Widget> fields) => DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.blueprintLine),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: _column([_heading(title), ...fields]),
      ),
    );
    return _column([
      group(s.profile, [
        if (data.isEmpty) Text(s.servicesHidden),
        if (data['displayName'] case final String value) _heading(value),
        if (_types(s)[data['providerType']] case final String type) Text(type),
        if (data['bio'] case final String bio when bio.isNotEmpty) Text(bio),
        if (location is Map && location['townCity'] is String)
          Text('${s.townCity}: ${location['townCity']}'),
        if (data['spokenLanguages'] case final String languages)
          Text('${s.servicesLanguages}: $languages'),
        if (data['online'] == true) Text(s.servicesOnline),
        if (data['inPerson'] == true) Text(s.servicesInPerson),
      ]),
      if (ids.isNotEmpty)
        group(s.servicesProvided, [
          for (final item in _basket.values.where(
            (item) => ids.contains(item.id),
          ))
            Text(item.code == null ? item.name : '${item.name} · ${item.code}'),
        ]),
      if (professional.isNotEmpty)
        group('${s.servicesProfessional} (${s.servicesHidden})', [
          Text(professional),
        ]),
      group(s.servicesPublicContacts, [
        if (contacts is Map && contacts.isNotEmpty)
          for (final name in [
            'telephone',
            'businessEmail',
            'website',
            'businessAddress',
          ])
            if (contacts[name] case final String value)
              SelectableText('${labels[name] ?? s.location}: $value'),
        if (contacts is! Map || contacts.isEmpty) Text(s.servicesHidden),
      ]),
    ]);
  }

  Widget _column(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: 12,
    children: children,
  );

  Widget _heading(String title) =>
      Text(title, style: Theme.of(context).textTheme.titleLarge);

  Widget _action(String label, VoidCallback? action, {IconData? icon}) =>
      icon == null
      ? OutlinedButton(
          onPressed: action,
          child: Text(label, textAlign: TextAlign.center),
        )
      : OutlinedButton.icon(
          onPressed: action,
          icon: Icon(icon),
          label: Text(label, textAlign: TextAlign.center),
        );

  Widget _actions(List<Widget> actions) =>
      Wrap(spacing: 8, runSpacing: 8, children: actions);

  String _sectionTitle(int step, AppLocalizations s) => [
    s.servicesProviderType,
    s.servicesSelect,
    s.profile,
    s.servicesEditLocation,
    s.servicesEditContacts,
    s.servicesReview,
    s.servicesSubscription,
  ][step];

  Widget _notices(AppLocalizations s) {
    final labels = _labels(s);
    return _column([
      if (_missing.isNotEmpty) ...[
        if (_missing.contains('activeEntitlement')) ...[
          Text(s.servicesPublicationNeedsPlan),
          _actions([_action(s.servicesGoBilling, _busy ? null : _openBilling)]),
        ],
        if (_missing.contains('contact')) Text(s.servicesEnablePublicContact),
        for (final key in _missing.where((name) => name != 'contact'))
          if (labels[key] case final String label)
            Text(
              key == 'telephone' || key == 'businessEmail' || key == 'website'
                  ? '${s.servicesInvalidPublicContact}: $label'
                  : label,
            ),
        if (_missing.contains('contact'))
          _actions([
            _action(
              s.servicesEditContacts,
              _busy
                  ? null
                  : () {
                      setState(() {
                        _editingProfile = true;
                        _profileTab = 1;
                      });
                      _top();
                    },
            ),
          ]),
      ],
      if (_conflict) ...[
        Text(s.servicesDraftConflict),
        _actions([_action(s.retry, _busy ? null : _load)]),
      ],
    ]);
  }

  Widget _onboarding(AppLocalizations s, int step) => _column([
    LinearProgressIndicator(value: (step + 1) / 7),
    _heading(_sectionTitle(step, s)),
    _section(step, s),
    _notices(s),
    _actions([
      if (step > 0)
        _action(
          s.back,
          _busy ? null : () => _move(step, step - 1),
          icon: Icons.arrow_back,
        ),
      if (_sectionFields.containsKey(step))
        _action(
          s.save,
          _busy
              ? null
              : () async {
                  if (await _save(fields: _fieldsFor(step)) && mounted) {
                    _note(s.servicesDraftSaved);
                  }
                },
        ),
      if (step == 5)
        for (final edit in [2, 3, 4])
          _action(
            _sectionTitle(edit, s),
            _busy ? null : () => _move(step, edit),
            icon: Icons.edit_outlined,
          ),
      if (step == 6 && _missing.isNotEmpty)
        for (final edit in {
          for (final key in _missing)
            switch (key) {
              'providerType' => 0,
              'serviceIds' => 1,
              'townCity' || 'postcode' => 3,
              _ => 2,
            },
        })
          _action(
            _sectionTitle(edit, s),
            _busy ? null : () => _move(step, edit),
            icon: Icons.edit_outlined,
          ),
      _action(
        step == 6 ? s.completeRegistration : s.continueAction,
        _busy || _conflict
            ? null
            : () async {
                if (step == 6) {
                  if (await _save(action: 'complete') && mounted) _top();
                } else {
                  await _move(step, step + 1);
                }
              },
        icon: Icons.arrow_forward,
      ),
    ]),
  ]);

  void _openBilling() {
    setState(() => _tab = 2);
    _top();
  }

  Future<ProviderWorkspace>? _readWorkspace;
  Future<void> _refreshPublication({Map<String, dynamic>? billing}) async {
    try {
      final updated = await (_readWorkspace ??= _repo.get().whenComplete(
        () => _readWorkspace = null,
      ));
      if (!mounted || _editingProfile || _busy || _savingPhotos) return;
      setState(() {
        _workspace = updated;
        if (billing != null) _billingStatus = Future.value(billing);
        _restoreFields(updated);
        _basket = ProviderServiceBasket(updated.selections);
        _missing = [];
      });
    } catch (_) {
      if (mounted) _note(mobileStrings(context).servicesCouldNotSave);
    }
  }

  DateTime? _lastProfileRead;
  void _openProfile() {
    setState(() {
      _tab = 3;
      if (widget.repository == null) {
        _ratingSummary ??= ServiceReviewRepository().owned().onError(
          (_, __) => {},
        );
        _billingStatus ??= _billingRepo.status().onError((_, __) => {});
      }
    });
    final last = _lastProfileRead;
    if (last == null ||
        DateTime.now().difference(last).inSeconds >= 30 ||
        _mediaError) {
      _lastProfileRead = DateTime.now();
      if (widget.repository == null) unawaited(_refreshPublication());
      unawaited(_loadMedia());
    }
    _top();
  }

  void _restoreFields(ProviderWorkspace workspace) {
    for (final entry in _text.entries) {
      entry.value.text = workspace.text(entry.key);
    }
    for (final key in _optionKeys) {
      _options[key] = workspace.enabled(key);
    }
    _type = workspace.text('providerType');
    _basket = ProviderServiceBasket(workspace.selections);
  }

  static const _professionalFields = [
    'companyNumber',
    'vatNumber',
    'professionalMembership',
    'registrationAuthority',
    'licenceNumber',
    'qualifications',
    'certificates',
    'professionalInsurance',
    'professionalInfo',
  ];

  Widget _imageHeader(
    AppLocalizations s,
    ProviderWorkspace workspace, {
    bool editing = false,
  }) => FutureBuilder<Uint8List?>(
    future: _image('logo'),
    builder: (_, logo) => FutureBuilder<Uint8List?>(
      future: _image('cover'),
      builder: (_, cover) {
        final avatar = _pendingPhotos['logo']?.bytes ?? logo.data;
        final banner = _pendingPhotos['cover']?.bytes ?? cover.data;
        return StroykaProfileHeader(
          margin: EdgeInsets.zero,
          title: workspace.text('displayName'),
          subtitle: providerTypeLabel(s, workspace.text('providerType')),
          privateAvatar: avatar == null ? null : MemoryImage(avatar),
          privateCover: banner == null ? null : MemoryImage(banner),
          fallbackIcon: Icons.business_outlined,
          leadingHeaderAction: const MobileLanguageMenu(),
          onAvatarPressed: editing && !_mediaBusy
              ? () => _pickHeaderPhoto('logo')
              : null,
          onCoverPressed: editing && !_mediaBusy
              ? () => _pickHeaderPhoto('cover')
              : null,
          avatarActionLabel: s.servicesLogo,
          coverActionLabel: s.servicesCover,
        );
      },
    ),
  );

  Future<void> _cancelProfileEdit(AppLocalizations s) async {
    if (_savingPhotos ||
        _preparing > 0 ||
        _pendingPhotos.values.any((photo) => photo.uploading)) {
      return;
    }
    if (_busy || _mediaBusy) return;
    final changed =
        _pendingPhotos.isNotEmpty ||
        _removePhotos.isNotEmpty ||
        _type != _workspace!.text('providerType') ||
        _text.entries.any(
          (entry) => entry.value.text != _workspace!.text(entry.key),
        ) ||
        _options.entries.any(
          (entry) => entry.value != _workspace!.enabled(entry.key),
        ) ||
        !listEquals(
          _basket.ids,
          _workspace!.selections.map((value) => value.id).toList(),
        );
    if (changed) {
      final decision = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(s.servicesDiscardEdits),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'stay'),
              child: Text(s.stay),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, 'discard'),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, 'save'),
              child: Text(s.servicesSaveChanges),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (decision == 'save') {
        await _commitProfileEdit(s);
        return;
      }
      if (decision != 'discard') return;
    }
    setState(() {
      _restoreFields(_workspace!);
      _pendingPhotos.clear();
      _removePhotos.clear();
      _editingProfile = false;
    });
    _top();
  }

  Widget _photoGrid(
    AppLocalizations s, {
    required bool editing,
    String kind = 'gallery',
  }) {
    final media = _media
        .where((item) => item.kind == kind && !_removePhotos.contains(item.id))
        .toList();
    final pending = _pendingPhotos.entries.where(
      (entry) => entry.value.kind == kind,
    );
    return _column([
      if (media.isEmpty && pending.isEmpty) Text(s.noWorkPhotos),
      if (editing && kind == 'gallery') Text(s.servicesPrivatePhotos),
      if (_preparing > 0 && editing && kind == 'gallery')
        const LinearProgressIndicator(),
      if (_mediaError)
        _actions([_action(s.retry, _mediaBusy ? null : _loadMedia)]),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final item in media.take(_visiblePhotos))
            SizedBox(
              width: 96,
              child: Column(
                children: [
                  SizedBox.square(
                    dimension: 96,
                    child: FutureBuilder<Uint8List?>(
                      future: _bytes(item.id),
                      builder: (_, snapshot) => snapshot.data == null
                          ? const Icon(Icons.image_outlined)
                          : Image.memory(
                              snapshot.data!,
                              cacheWidth: 288,
                              fit: BoxFit.cover,
                            ),
                    ),
                  ),
                  if (editing)
                    IconButton(
                      tooltip: s.removePhoto,
                      onPressed: _mediaBusy
                          ? null
                          : () => setState(() => _removePhotos.add(item.id)),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                ],
              ),
            ),
          for (final entry in pending)
            SizedBox(
              width: 96,
              child: Column(
                children: [
                  SizedBox.square(
                    dimension: 96,
                    child: Image.memory(
                      entry.value.bytes,
                      cacheWidth: 288,
                      fit: BoxFit.cover,
                    ),
                  ),
                  if (entry.value.uploading) const LinearProgressIndicator(),
                  if (entry.value.failed && editing)
                    TextButton(
                      onPressed: entry.value.uploading
                          ? null
                          : () => _retryPhoto(entry.key),
                      child: Text(s.retry),
                    ),
                  if (editing)
                    IconButton(
                      tooltip: s.removePhoto,
                      onPressed: entry.value.uploading || _mediaBusy
                          ? null
                          : () => setState(
                              () => _pendingPhotos.remove(entry.key),
                            ),
                      icon: const Icon(Icons.close),
                    ),
                ],
              ),
            ),
        ],
      ),
      if (media.length > _visiblePhotos)
        _actions([
          _action(s.servicesMore, () => setState(() => _visiblePhotos += 8)),
        ]),
    ]);
  }

  Future<void> _retryPhoto(String key) async {
    final photo = _pendingPhotos[key];
    if (photo == null || photo.uploading) return;
    setState(() {
      photo.uploading = true;
      photo.failed = false;
    });
    try {
      final id = await _repo.savePhoto(photo.bytes, photo.kind);
      if (!mounted || _pendingPhotos[key] != photo) return;
      if (photo.kind == 'logo') MultiAccountState.invalidate();
      setState(() {
        _mediaRevision++;
        _photos[id] = Future.value(photo.bytes);
        _media = [
          for (final old in _media)
            if (old.id != id &&
                (photo.kind == 'gallery' ||
                    photo.kind == 'document' ||
                    old.kind != photo.kind))
              old,
          ProviderMediaItem(id, photo.kind),
        ];
        _pendingPhotos.remove(key);
      });
    } catch (_) {
      if (mounted) setState(() => photo.failed = true);
    } finally {
      if (mounted) setState(() => photo.uploading = false);
    }
  }

  Future<void> _commitProfileEdit(AppLocalizations s) async {
    if (_busy ||
        _conflict ||
        _mediaBusy ||
        _savingPhotos ||
        _preparing > 0 ||
        _pendingPhotos.values.any((p) => p.uploading)) {
      return;
    }
    setState(() => _savingPhotos = true);
    try {
      await _commitChanges(s);
    } finally {
      if (mounted) setState(() => _savingPhotos = false);
    }
  }

  Future<void> _commitChanges(AppLocalizations s) async {
    final workspace = _workspace!;
    final fields = {
      for (final entry in _text.entries)
        if (entry.value.text != workspace.text(entry.key))
          entry.key: entry.value.text,
      for (final entry in _options.entries)
        if (entry.value != workspace.enabled(entry.key)) entry.key: entry.value,
      if (_type != workspace.text('providerType')) 'providerType': _type,
    };
    final ids = _basket.ids;
    final idsChanged = !listEquals(
      ids,
      workspace.selections.map((value) => value.id).toList(),
    );
    if ((fields.isNotEmpty || idsChanged) &&
        !await _save(fields: fields, ids: idsChanged ? ids : null)) {
      return;
    }
    if (!mounted) return;
    await _savePhotos();
    if (!mounted) return;
    if (_pendingPhotos.isNotEmpty || _removePhotos.isNotEmpty) {
      final documentFailed = _pendingPhotos.values.any(
        (photo) => photo.kind == 'document' && photo.failed,
      );
      setState(() => _profileTab = documentFailed ? 0 : 2);
      return;
    }
    setState(() {
      _editingProfile = false;
    });
    _note(s.profileSaved);
    _top();
  }

  Widget _editProfile(AppLocalizations s, ProviderWorkspace workspace) {
    final labels = _labels(s);
    return _column([
      _imageHeader(s, workspace, editing: true),
      if (_mediaBusy) const LinearProgressIndicator(),
      ServiceProviderProfileContent(
        key: const ValueKey('profile-editor'),
        initialTab: _profileTab,
        onTabChanged: (index) => _profileTab = index,
        data: const {},
        services: const [],
        infoEditor: _column([
          _field('displayName', s.servicesPublicName),
          _section(0, s),
          _heading(s.about),
          _field('bio', s.about, lines: 4),
          _heading(s.location),
          _field('townCity', s.townCity),
          ServiceSpokenLanguagePicker(
            value: _text['spokenLanguages']!.text,
            onChanged: (value) =>
                setState(() => _text['spokenLanguages']!.text = value),
          ),
          _heading(s.servicesDelivery),
          _option('online', s.servicesOnline),
          _option('inPerson', s.servicesInPerson),
          _heading(s.servicesProvided),
          for (final service in _basket.values) Text(service.name),
          _actions([
            _action(
              s.servicesSelect,
              _busy
                  ? null
                  : () async {
                      await showDialog<void>(
                        context: context,
                        builder: (context) => Dialog(
                          child: SizedBox(
                            width: 620,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: SingleChildScrollView(
                                child: _column([
                                  _section(1, s),
                                  _action(
                                    s.close,
                                    () => Navigator.pop(context),
                                  ),
                                ]),
                              ),
                            ),
                          ),
                        ),
                      );
                      if (mounted) setState(() {});
                    },
              icon: Icons.edit_outlined,
            ),
          ]),
          _heading(s.servicesProfessionalHeading),
          for (final key in _professionalFields)
            _field(
              key,
              key == 'professionalInfo'
                  ? s.servicesProfessionalHeading
                  : labels[key]!,
              lines: key == 'professionalInfo' ? 3 : 1,
            ),
          _option('publishProfessionalInfo', s.servicesPublishProfessional),
          if (widget.repository == null)
            ServiceProviderDocuments(providerId: widget.uid),
          if (_media.any((item) => item.kind == 'document'))
            _photoGrid(s, editing: true, kind: 'document'),
        ]),
        contacts: _column([
          _section(4, s),
          _field('address', s.servicesContactAddress),
          _field('townCity', s.townCity),
          _field('postcode', s.servicesPrivatePostcode),
          _option('publishAddress', s.servicesPublishAddress),
        ]),
        photos: _column([
          _actions([
            _action(
              s.servicesAddPhoto,
              _mediaBusy ? null : () => _pickPhotos('gallery'),
              icon: Icons.add_photo_alternate_outlined,
            ),
          ]),
          _photoGrid(s, editing: true),
        ]),
        reviews: widget.repository == null
            ? ServiceProviderReviewsPanel(uid: widget.uid)
            : const SizedBox.shrink(),
      ),
      if (_pendingPhotos.values.any((photo) => photo.failed)) ...[
        Text(s.servicesPhotoFailed),
        _actions([
          for (final kind in ['logo', 'cover'])
            if (_pendingPhotos[kind]?.failed == true)
              _action(
                '${s.retry}: ${kind == 'logo' ? s.servicesLogo : s.servicesCover}',
                _mediaBusy ? null : () => _retryPhoto(kind),
              ),
        ]),
      ],
      _notices(s),
      _actions([
        _action(
          s.cancel,
          _busy || _mediaBusy ? null : () => _cancelProfileEdit(s),
        ),
        _action(
          s.servicesSaveChanges,
          _busy || _conflict || _mediaBusy || _savingPhotos || _preparing > 0
              ? null
              : () => _commitProfileEdit(s),
          icon: Icons.save_outlined,
        ),
      ]),
    ]);
  }

  Widget _profile(AppLocalizations s, ProviderWorkspace workspace) {
    if (_editingProfile) return _editProfile(s, workspace);
    final preview = workspace.preview;
    final publication = workspace.publication;
    final state = publication['status'];
    return _column([
      _imageHeader(s, workspace),
      FutureBuilder<Map<String, dynamic>>(
        future: _ratingSummary,
        builder: (_, summary) => ServiceProviderProfileContent(
          initialTab: _profileTab,
          onTabChanged: (index) => _profileTab = index,
          data: {
            ...preview,
            'bio': workspace.text('bio'),
            'townCity': workspace.text('townCity'),
            'spokenLanguages': workspace.text('spokenLanguages'),
            'professionalInfo': workspace.text('professionalInfo'),
            'professionalDetails': {
              for (final key in _professionalFields)
                if (key != 'professionalInfo' && workspace.text(key).isNotEmpty)
                  key: workspace.text(key),
            },
            'online': workspace.enabled('online'),
            'inPerson': workspace.enabled('inPerson'),
            'rating': summary.data?['rating'],
            'reviewCount': summary.data?['count'],
          },
          services: [for (final value in _basket.values) value.name],
          ownerStatus: StroykaSurface(
            child: _column([
              Text(
                '${s.servicesProfileStatus}: ${switch (state) {
                  'published' => s.servicesPublicationActive,
                  'hidden' => s.servicesPublicationHidden,
                  'suspended' => s.servicesPublicationSuspended,
                  'incomplete' => s.servicesPublicationIncomplete,
                  'payment_pending' => s.servicesPublicationPaymentPending,
                  'expired' => s.servicesPublicationExpired,
                  'changes_requested' => s.servicesPublicationChanges,
                  _ => s.servicesPublicationInactive,
                }}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (state == 'changes_requested' && publication['note'] is String)
                Text(publication['note'] as String),
              FutureBuilder<Map<String, dynamic>>(
                future: _billingStatus,
                builder: (_, snap) {
                  final plan = snap.data?['currentPlan'] as Map?;
                  final grant = snap.data?['accessGrant'] as Map?;
                  final effective = (grant?['plan'] as Map?) ?? plan;
                  final status = serviceBillingStatusLabel(
                    s,
                    snap.data?['status'],
                  );
                  final value = snap.hasData
                      ? effective == null
                            ? status
                            : '${billingPlanName(s, effective['id'])} · $status'
                      : snap.connectionState == ConnectionState.waiting
                      ? '…'
                      : '—';
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${s.servicesSubscription}: $value',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (grant?['kind'] == 'trial' && grant?['endsAt'] is num)
                        Text(
                          '${s.servicesTrialEnds}: ${MaterialLocalizations.of(context).formatMediumDate(DateTime.fromMillisecondsSinceEpoch((grant!['endsAt'] as num).toInt(), isUtc: true))}',
                        ),
                      if (snap.data?['renewalDate'] case String date)
                        if (DateTime.tryParse(date) case final next?)
                          Text(
                            '${s.serviceBillingRenewal}: ${MaterialLocalizations.of(context).formatMediumDate(next)}',
                          ),
                    ],
                  );
                },
              ),
              if (publication['canShow'] == true ||
                  workspace.visibility == 'published')
                _actions([
                  if (publication['canShow'] == true)
                    _action(
                      s.servicesShowListing,
                      _busy ? null : () => _save(action: 'show'),
                    ),
                  if (workspace.visibility == 'published')
                    _action(
                      s.servicesHide,
                      _busy ? null : () => _save(action: 'hide'),
                    ),
                ]),
            ]),
          ),
          contacts: ServiceProviderContacts(
            data: preview,
            owner: workspace.data,
          ),
          photos: _photoGrid(s, editing: false),
          reviews: ServiceProviderReviewsPanel(uid: widget.uid),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final workspace = _workspace;
    final complete = workspace?.completed == true;
    final labels = [
      s.serviceChatClients,
      s.servicesReviews,
      s.billing,
      s.profile,
    ];
    final destinations = [
      Icons.forum_outlined,
      Icons.star_outline,
      Icons.receipt_long_outlined,
      Icons.person_outline,
    ];
    void select(int index) {
      if (_busy || _tab == index || _savingPhotos) return;
      if (_editingProfile) {
        _cancelProfileEdit(s).then((_) {
          if (mounted && !_editingProfile) select(index);
        });
        return;
      }
      FocusManager.instance.primaryFocus?.unfocus();
      _visited.add(index);
      if (index == 3) {
        _openProfile();
        return;
      }
      setState(() => _tab = index);
      _top();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop =
            widget.webPresentation &&
            constraints.maxWidth >= WebBreakpoints.narrow &&
            resolveWebPresentationMode(
                  viewport: Size(constraints.maxWidth, constraints.maxHeight),
                  isWeb: true,
                  uri: Uri.base,
                ) ==
                WebPresentationMode.desktop;
        final wide = !widget.webPresentation && constraints.maxWidth >= 760;
        void switchAccount() {
          if (_editingProfile || _busy || _mediaBusy) return;
          showAccountSwitcher(
            context,
            web: widget.webPresentation,
            onCreateNewAccount: () async {
              await MultiAccountService().prepareCreateNewAccount();
              await _signOut();
            },
          );
        }

        void editProfile() {
          if (_busy || _mediaBusy) return;
          setState(() {
            _editingProfile = true;
          });
          _top();
        }

        final actions = <Widget>[
          if (!complete) const MobileLanguageMenu(),
          if (complete)
            ServiceReviewInboxButton(uid: widget.uid, catalogue: _catalogue),
          if (complete && _tab == 3 && !_editingProfile)
            IconButton(
              tooltip: s.editProfile,
              onPressed: _busy || _mediaBusy ? null : editProfile,
              icon: const Icon(Icons.edit_outlined),
            ),
          IconButton(
            onPressed: _busy || _mediaBusy || _editingProfile ? null : _signOut,
            tooltip: s.servicesSignOut,
            icon: const Icon(Icons.logout),
          ),
        ];
        Widget pageContent(int page) => _loadError
            ? _column([
                Text(s.servicesCouldNotSave),
                _actions([_action(s.retry, _busy ? null : _load)]),
              ])
            : _needsCreation
            ? _column([
                ServiceProviderTermsConsent(
                  accepted: _termsAccepted,
                  onChanged: _busy
                      ? null
                      : (value) =>
                            setState(() => _termsAccepted = value == true),
                ),
                _actions([
                  _action(
                    s.createAccount,
                    _busy || !_termsAccepted ? null : _load,
                  ),
                ]),
              ])
            : workspace == null
            ? const Center(child: CircularProgressIndicator())
            : !complete
            ? _onboarding(s, workspace.step)
            : switch (page) {
                1 => ServiceProviderReviewsPanel(uid: widget.uid),
                2 => _column([
                  ServiceBillingPanel(
                    active: _tab == 2,
                    desktopLayout: desktop,
                    repository: _billingRepo,
                    onStatusChanged: (billing) {
                      _billingStatus = Future.value(billing);
                      _refreshPublication(billing: billing);
                      if (mounted) setState(() => _performanceRevision++);
                    },
                  ),
                  if (widget.repository == null)
                    ServiceProviderStatsPanel(
                      key: ValueKey(_performanceRevision),
                    ),
                ]),
                3 => _profile(s, workspace),
                _ => const SizedBox.shrink(),
              };
        if (complete) _visited.add(_tab);
        final theme = Theme.of(context);
        final actionStyle = OutlinedButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.action,
          side: const BorderSide(color: AppColors.greenDark),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          minimumSize: const Size(0, 44),
        );
        final view = PopScope(
          canPop: !_editingProfile,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _editingProfile) _cancelProfileEdit(s);
          },
          child: Theme(
            data: desktop
                ? WebTheme.light
                : theme.copyWith(
                    appBarTheme: widget.webPresentation
                        ? theme.appBarTheme.copyWith(
                            backgroundColor: WebTheme.deep,
                            foregroundColor: Colors.white,
                          )
                        : theme.appBarTheme,
                    outlinedButtonTheme: OutlinedButtonThemeData(
                      style: actionStyle,
                    ),
                    dialogTheme: theme.dialogTheme.copyWith(
                      backgroundColor: AppColors.surface,
                      surfaceTintColor: Colors.transparent,
                    ),
                    inputDecorationTheme: theme.inputDecorationTheme.copyWith(
                      filled: true,
                      fillColor: AppColors.surface,
                    ),
                  ),
            child: Scaffold(
              appBar: desktop
                  ? PreferredSize(
                      preferredSize: const Size.fromHeight(87),
                      child: WebTopNavigation(
                        selected: WebSection.chats,
                        onSelected: (_) {},
                        role: 'service_provider',
                        avatar: complete
                            ? FutureBuilder<Uint8List?>(
                                future: _image('logo'),
                                builder: (_, snap) => snap.data == null
                                    ? const SizedBox.shrink()
                                    : ClipOval(
                                        child: Image.memory(
                                          snap.data!,
                                          width: 34,
                                          height: 34,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const SizedBox.shrink(),
                                        ),
                                      ),
                              )
                            : const SizedBox.shrink(),
                        onPostJob: () {},
                        onNotifications: () {},
                        onAccountDestination: (_) => switchAccount(),
                        onProfile: () => select(3),
                        onSignOut: _signOut,
                        customDestinations: [
                          if (complete)
                            for (var i = 0; i < labels.length; i++)
                              (
                                label: labels[i],
                                icon: destinations[i],
                                selected: i == _tab,
                                onTap: () => select(i),
                              ),
                        ],
                        customActions: Theme(
                          data: WebTheme.light.copyWith(
                            appBarTheme: const AppBarTheme(
                              foregroundColor: Colors.white,
                            ),
                            iconButtonTheme: IconButtonThemeData(
                              style: IconButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (complete)
                                SizedBox(
                                  width: constraints.maxWidth >= 1180
                                      ? 190
                                      : 110,
                                  child: AccountIdentityButton(
                                    avatar: _image('logo'),
                                    name: workspace!.text('displayName'),
                                    onPressed: switchAccount,
                                  ),
                                ),
                              ...actions,
                            ],
                          ),
                        ),
                      ),
                    )
                  : AppBar(
                      automaticallyImplyLeading: false,
                      titleSpacing: 8,
                      title: complete
                          ? AccountIdentityButton(
                              avatar: _image('logo'),
                              name: workspace!.text('displayName'),
                              onPressed: switchAccount,
                            )
                          : Text(s.serviceProviderRole),
                      actions: actions,
                    ),
              bottomNavigationBar: !complete || wide || desktop
                  ? null
                  : NavigationBar(
                      selectedIndex: _tab,
                      onDestinationSelected: select,
                      destinations: [
                        for (var i = 0; i < labels.length; i++)
                          NavigationDestination(
                            icon: Icon(destinations[i]),
                            label: labels[i],
                          ),
                      ],
                    ),
              body: SafeArea(
                child: Row(
                  children: [
                    if (complete && wide)
                      NavigationRail(
                        selectedIndex: _tab,
                        onDestinationSelected: select,
                        labelType: NavigationRailLabelType.all,
                        destinations: [
                          for (var i = 0; i < labels.length; i++)
                            NavigationRailDestination(
                              icon: Icon(destinations[i]),
                              label: Text(labels[i]),
                            ),
                        ],
                      ),
                    Expanded(
                      child: GestureDetector(
                        onHorizontalDragEnd: !complete || _editingProfile || _tab == 0
                            ? null
                            : (event) {
                                final v = event.primaryVelocity ?? 0;
                                if (v.abs() < 250) return;
                                final target = _tab + (v < 0 ? 1 : -1);
                                if (target >= 0 && target < 4) select(target);
                              },
                        child: IndexedStack(
                          key: ValueKey(widget.uid),
                          index: complete ? _tab : 3,
                          children: [
                            if (complete &&
                                _visited.contains(0) &&
                                widget.repository == null)
                              Center(
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: desktop
                                        ? WebBreakpoints.desktopMaxWidth
                                        : double.infinity,
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: desktop
                                          ? WebBreakpoints.gutter(
                                              constraints.maxWidth,
                                            )
                                          : 0,
                                    ),
                                    child: ServiceConversationInbox(
                                      key: ValueKey(widget.uid),
                                      uid: widget.uid,
                                      provider: true,
                                    ),
                                  ),
                                ),
                              )
                            else
                              const SizedBox.shrink(),
                            for (final page in [1, 2, 3])
                              if (!complete
                                  ? page != 3
                                  : page != _tab && !_visited.contains(page))
                                const SizedBox.shrink()
                              else
                                Align(
                                  alignment: Alignment.topCenter,
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth: desktop
                                          ? WebBreakpoints.desktopMaxWidth
                                          : 780,
                                    ),
                                    child: ListView(
                                      key: PageStorageKey((widget.uid, page)),
                                      controller: page == _tab || !complete
                                          ? _scroll
                                          : null,
                                      padding: EdgeInsets.all(
                                        desktop
                                            ? WebBreakpoints.gutter(
                                                constraints.maxWidth,
                                              )
                                            : 16,
                                      ),
                                      keyboardDismissBehavior:
                                          ScrollViewKeyboardDismissBehavior
                                              .onDrag,
                                      children: [
                                        if (desktop || (complete && page == 3))
                                          Material(
                                            type: MaterialType.transparency,
                                            child: pageContent(page),
                                          )
                                        else
                                          StroykaSurface(
                                            padding: const EdgeInsets.all(14),
                                            child: Material(
                                              type: MaterialType.transparency,
                                              child: pageContent(page),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        return desktop ? FlatStroykaCards(child: view) : view;
      },
    );
  }
}
