import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/mobile_strings.dart';
import '../services/notification_service.dart';
import '../services/multi_account_service.dart';
import '../services/service_conversation_repository.dart';
import '../services/service_directory_repository.dart';
import '../theme/app_profile_widgets.dart';
import '../theme/stroyka_background.dart';
import '../web_app/services/web_chat_media_service.dart';
import 'service_directory_page.dart';

typedef _Row = Map<String, dynamic>;

String _label(_Row row, String key) =>
    row[key] is String ? row[key] as String : '';
String _service(_Row row) => (row['service'] as Map?)?['name'] as String? ?? '';
int _unread(_Row row) => row['unread'] as int? ?? 0;

String _when(BuildContext context, Object? value, {bool date = true}) {
  if (value is! Timestamp) return '';
  final locale = Localizations.localeOf(context).languageCode;
  final format = date
      ? DateFormat.MMMd(locale).add_jm()
      : DateFormat.jm(locale);
  return format.format(value.toDate().toLocal());
}

Future<void> openServiceConversation(
  BuildContext context,
  String uid,
  String id,
) async {
  if (FirebaseAuth.instance.currentUser?.uid != uid ||
      !ServiceConversationRepository.validId.hasMatch(id)) {
    return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ServiceConversationPage(
        key: ValueKey('$uid:$id'),
        uid: uid,
        initialId: id,
      ),
    ),
  );
}

class ServiceConversationInbox extends StatefulWidget {
  const ServiceConversationInbox({
    super.key,
    required this.uid,
    this.provider = false,
  });

  final String uid;
  final bool provider;

  @override
  State<ServiceConversationInbox> createState() => _InboxState();
}

/// Employment and Services remain separate data sources, even in one inbox.
class UnifiedServiceChatRows extends StatefulWidget {
  const UnifiedServiceChatRows({
    super.key,
    required this.uid,
    required this.builder,
  });
  final String uid;
  final Widget Function(List<ServiceConversationDoc>) builder;
  @override
  State<UnifiedServiceChatRows> createState() => _UnifiedServiceChatRowsState();
}

class _UnifiedServiceChatRowsState extends State<UnifiedServiceChatRows> {
  late Stream<QuerySnapshot<_Row>> _rows = ServiceConversationRepository(
    widget.uid,
  ).inbox(100);
  @override
  void didUpdateWidget(covariant UnifiedServiceChatRows oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _rows = ServiceConversationRepository(widget.uid).inbox(100);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<_Row>>(
    key: ValueKey(widget.uid),
    stream: _rows,
    builder: (_, snapshot) => widget.builder(
      snapshot.data?.metadata.isFromCache == false &&
              FirebaseAuth.instance.currentUser?.uid == widget.uid
          ? snapshot.data!.docs
                .where((doc) => doc.data()['archived'] != true)
                .toList()
          : const [],
    ),
  );
}

class UnifiedChatRow {
  const UnifiedChatRow(
    this.id,
    this.time, {
    required this.service,
    required this.index,
  });
  final String id;
  final Timestamp? time;
  final bool service;
  final int index;
  static int compare(UnifiedChatRow a, UnifiedChatRow b) {
    final order = (b.time?.millisecondsSinceEpoch ?? 0).compareTo(
      a.time?.millisecondsSinceEpoch ?? 0,
    );
    return order != 0
        ? order
        : '${a.service}:${a.id}'.compareTo('${b.service}:${b.id}');
  }
}

class UnifiedServiceChatTile extends StatelessWidget {
  const UnifiedServiceChatTile({
    super.key,
    required this.uid,
    required this.doc,
  });
  final String uid;
  final ServiceConversationDoc doc;
  @override
  Widget build(BuildContext context) {
    final row = doc.data();
    final s = mobileStrings(context);
    return StroykaSurface(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: EdgeInsets.zero,
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.handshake_outlined)),
        title: Text(
          _label(row, 'peerName'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${_service(row).isEmpty ? s.serviceChatLabel : _service(row)}\n${_label(row, 'lastMessage')}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _when(context, row['updatedAt']),
              style: Theme.of(context).textTheme.labelSmall,
            ),
            if (_unread(row) > 0) Badge(label: Text('${_unread(row)}')),
          ],
        ),
        onTap: () => openServiceConversation(context, uid, doc.id),
      ),
    );
  }
}

class _InboxState extends State<ServiceConversationInbox> {
  late final _repo = ServiceConversationRepository(widget.uid);
  int _limit = 50;
  late var _stream = _repo.inbox(_limit);
  String _tab = 'request';
  String _query = '';
  Timer? _searchDelay;
  late final _unreadStream = _repo.unread().snapshots(
    includeMetadataChanges: true,
  );
  bool _archive = false;
  bool _searchOpen = false;
  String? _selected;
  final _avatars = <String, Future<Uint8List?>>{};

  @override
  void dispose() {
    _searchDelay?.cancel();
    super.dispose();
  }

  void _search(String input) {
    final query = input.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    _searchDelay?.cancel();
    _searchDelay = Timer(const Duration(milliseconds: 250), () {
      if (!mounted || query == _query) return;
      setState(() {
        _query = query;
        _limit = 50;
        _stream = _repo.inbox(_limit, query: _query);
      });
    });
  }

  Future<Uint8List?>? _avatar(String id, _Row row) {
    final logo = _label(row, 'providerLogo');
    if (logo.isEmpty) return null;
    return _avatars.putIfAbsent('$id:$logo', () async {
      try {
        return await _repo.avatar(id);
      } catch (_) {
        return null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    return StreamBuilder<QuerySnapshot<_Row>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: OutlinedButton.icon(
              onPressed: () =>
                  setState(() => _stream = _repo.inbox(_limit, query: _query)),
              icon: const Icon(Icons.refresh),
              label: Text(s.retry),
            ),
          );
        }
        final data = snapshot.data;
        final loading =
            data == null ||
            data.metadata.isFromCache ||
            snapshot.connectionState == ConnectionState.waiting;
        final docs = loading ? const <ServiceConversationDoc>[] : data.docs;
        final visible = docs.where((doc) {
          final row = doc.data();
          return (row['archived'] == true) == _archive &&
              (_archive || !widget.provider || row['classification'] == _tab);
        }).toList();
        return LayoutBuilder(
          builder: (context, box) {
            final split = box.maxWidth >= 840;
            final list = Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: StroykaSurface(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      children: [
                        if (widget.provider)
                          Row(
                            children: [
                              IconButton(
                                tooltip: s.serviceChatSearch,
                                onPressed: () {
                                  setState(() => _searchOpen = !_searchOpen);
                                  if (!_searchOpen) _search('');
                                },
                                icon: Icon(
                                  _searchOpen ? Icons.close : Icons.search,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  s.serviceChatClients,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(
                                        color: const Color(0xFF153343),
                                      ),
                                ),
                              ),
                            ],
                          ),
                        if (widget.provider)
                          StreamBuilder<QuerySnapshot<_Row>>(
                            stream: _unreadStream,
                            builder: (context, unread) {
                              final rows =
                                  unread.data?.metadata.isFromCache == false
                                  ? unread.data!.docs
                                  : const <ServiceConversationDoc>[];
                              int count(String category) => rows
                                  .where(
                                    (doc) =>
                                        doc.data()['archived'] != true &&
                                        doc.data()['classification'] ==
                                            category,
                                  )
                                  .length;
                              return SegmentedButton<String>(
                                segments: [
                                  ButtonSegment(
                                    value: 'request',
                                    label: Text(
                                      '${s.serviceChatRequests} (${count('request')})',
                                    ),
                                  ),
                                  ButtonSegment(
                                    value: 'client',
                                    label: Text(
                                      '${s.serviceChatClients} (${count('client')})',
                                    ),
                                  ),
                                  ButtonSegment(
                                    value: 'archive',
                                    label: Text(s.serviceChatArchive),
                                  ),
                                ],
                                showSelectedIcon: false,
                                selected: {_archive ? 'archive' : _tab},
                                onSelectionChanged: (value) => setState(() {
                                  _archive = value.single == 'archive';
                                  if (!_archive) _tab = value.single;
                                }),
                              );
                            },
                          ),
                        if (!widget.provider || _searchOpen)
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  onChanged: _search,
                                  maxLength: 60,
                                  decoration: InputDecoration(
                                    counterText: '',
                                    hintText: s.serviceChatSearch,
                                    prefixIcon: const Icon(Icons.search),
                                  ),
                                ),
                              ),
                              if (!widget.provider)
                                IconButton(
                                  tooltip: _archive
                                      ? s.serviceChatBackToInbox
                                      : s.serviceChatArchive,
                                  isSelected: _archive,
                                  icon: const Icon(Icons.archive_outlined),
                                  selectedIcon: const Icon(
                                    Icons.unarchive_outlined,
                                  ),
                                  onPressed: () =>
                                      setState(() => _archive = !_archive),
                                ),
                            ],
                          ),
                        if (_archive && !widget.provider)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(s.serviceChatArchive),
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    itemCount: visible.length + 1,
                    itemBuilder: (context, index) {
                      if (index == visible.length) {
                        return Column(
                          children: [
                            if (loading)
                              const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(12),
                                  child: CircularProgressIndicator(),
                                ),
                              ),
                            if (visible.isEmpty && !loading)
                              StroykaSurface(
                                padding: const EdgeInsets.all(16),
                                child: Text(s.noChats),
                              ),
                            if (docs.length == _limit)
                              TextButton(
                                onPressed: () => setState(
                                  () => _stream = _repo.inbox(
                                    _limit += 50,
                                    query: _query,
                                  ),
                                ),
                                child: Text(s.servicesMore),
                              ),
                          ],
                        );
                      }
                      final doc = visible[index];
                      final row = doc.data();
                      final unread = _unread(row);
                      return Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          selected: split && _selected == doc.id,
                          onTap: () => split
                              ? setState(() => _selected = doc.id)
                              : openServiceConversation(
                                  context,
                                  widget.uid,
                                  doc.id,
                                ),
                          leading: _ChatAvatar(
                            row: row,
                            bytes: _avatar(doc.id, row),
                            onTap: !widget.provider
                                ? () => _openProvider(
                                    context,
                                    _label(row, 'peerId'),
                                  )
                                : null,
                          ),
                          title: Text(
                            _label(row, 'peerName'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _service(row).isEmpty
                                    ? s.serviceChatLabel
                                    : _service(row),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                _label(row, 'lastMessage').isEmpty &&
                                        row['hasAttachment'] == true
                                    ? s.attachFiles
                                    : _label(row, 'lastMessage'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                _when(context, row['updatedAt']),
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                              if (unread > 0)
                                Badge(
                                  label: Text(unread > 99 ? '99+' : '$unread'),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
            if (!split) return list;
            return Row(
              children: [
                SizedBox(width: 365, child: list),
                const VerticalDivider(width: 1),
                Expanded(
                  child: _selected == null
                      ? const SizedBox.shrink()
                      : ServiceConversationPage(
                          key: ValueKey(_selected),
                          uid: widget.uid,
                          initialId: _selected,
                          embedded: true,
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

void _openProvider(BuildContext context, String providerId) {
  if (providerId.isEmpty) return;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ServiceDirectoryProfilePage(
        repository: ServiceDirectoryRepository(),
        providerId: providerId,
      ),
    ),
  );
}

class _ChatAvatar extends StatelessWidget {
  const _ChatAvatar({required this.row, this.bytes, this.onTap});

  final _Row row;
  final Future<Uint8List?>? bytes;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final avatar = FutureBuilder<Uint8List?>(
      future: bytes,
      builder: (context, snapshot) => snapshot.hasData
          ? CircleAvatar(
              radius: 19,
              backgroundImage: MemoryImage(snapshot.data!),
            )
          : StroykaAvatar(
              size: 38,
              imageUrl: _label(row, 'peerAvatar'),
              fallbackIcon: row['isProvider'] == true
                  ? Icons.person_outline
                  : Icons.business_outlined,
            ),
    );
    return onTap == null
        ? avatar
        : IconButton(
            tooltip: mobileStrings(context).profile,
            onPressed: onTap,
            icon: avatar,
          );
  }
}

class ServiceConversationPage extends StatefulWidget {
  const ServiceConversationPage({
    super.key,
    required this.uid,
    this.initialId,
    this.providerId,
    this.providerName,
    this.serviceId,
    this.serviceName,
    this.embedded = false,
    this.repository,
  });

  final String uid;
  final String? initialId, providerId, providerName, serviceId, serviceName;
  final bool embedded;
  final ServiceConversationRepository? repository;

  @override
  State<ServiceConversationPage> createState() => _ConversationState();
}

class _ConversationState extends State<ServiceConversationPage> {
  final _composer = TextEditingController();
  void _onSessionSwitch() {
    if (MultiAccountState.pendingSwitchTargetUid != null) _releaseInput();
  }

  final _inputFocus = FocusNode(debugLabel: 'Provider message');
  void _releaseInput() {
    if (_inputFocus.hasFocus) _inputFocus.unfocus();
  }

  late final _repo =
      widget.repository ?? ServiceConversationRepository(widget.uid);
  late final _account = _repo.ownsSession();
  Stream<DocumentSnapshot<_Row>>? _thread, _preview;
  Stream<QuerySnapshot<_Row>>? _messages;
  final _history = <String, ServiceConversationDoc>{};
  final _files = <WebPendingChatAttachment>[];
  final _images = <String, Future<Uint8List>>{};
  Future<Uint8List?>? _headerAvatar;
  String? _id, _readAttempt, _nonce;
  bool _busy = false, _loading = false, _hasMore = true, _skipRead = false;
  bool _checkingExisting = false, _contextPending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    MultiAccountState.switchTargetUid.addListener(_onSessionSwitch);
    final id = widget.initialId;
    if (id != null) {
      _listen(id);
    } else if (widget.providerId != null) {
      _checkingExisting = true;
      _contextPending = widget.serviceId != null;
      _findExisting();
    }
  }

  Future<void> _findExisting() async {
    try {
      final id = await _repo.existingForProvider(widget.providerId!);
      if (mounted &&
          id != null &&
          MultiAccountState.pendingSwitchTargetUid == null) {
        setState(() => _listen(id));
      }
    } catch (_) {
      // The first actual send still performs all server-side checks.
    } finally {
      if (mounted) setState(() => _checkingExisting = false);
    }
  }

  void _listen(String id) {
    _id = id;
    _thread = _repo.thread(id);
    _preview = _repo.preview(id);
    _messages = _repo.messages(id);
    NotificationService.setActiveChat(id);
  }

  @override
  void dispose() {
    if (_id != null) NotificationService.setActiveChat(null);
    MultiAccountState.switchTargetUid.removeListener(_onSessionSwitch);
    _releaseInput();
    _inputFocus.dispose();
    _images.clear();
    _files.clear();
    _composer.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final files = await WebChatMediaService().pickFiles();
      if (!mounted) return;
      final combined = [..._files, ...files];
      if (combined.length > 4 ||
          combined.fold<int>(0, (size, item) => size + item.bytes.length) >
              ServiceConversationRepository.maxBytes) {
        setState(() => _error = mobileStrings(context).serviceChatFileLimit);
        return;
      }
      setState(() {
        _files.addAll(files);
        _nonce = null;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = mobileStrings(context).serviceChatError);
      }
    }
  }

  Future<void> _send() async {
    if (_busy) return;
    _releaseInput();
    final text = _composer.text.trim();
    if (text.isEmpty && (_files.isEmpty || _id == null || _contextPending)) {
      return;
    }
    final s = mobileStrings(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = await _repo.send(
        id: _contextPending ? null : _id,
        providerId: _id == null || _contextPending ? widget.providerId : null,
        serviceId: _id == null || _contextPending ? widget.serviceId : null,
        text: text,
        nonce: _nonce ??= ServiceConversationRepository.nonce(),
        attachments: _files,
      );
      if (!mounted) return;
      setState(() {
        if (_id == null) _listen(id);
        _composer.clear();
        _files.clear();
        _nonce = null;
        _contextPending = false;
      });
    } catch (_) {
      if (mounted) setState(() => _error = s.serviceChatError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _action(String action) async {
    final s = mobileStrings(context);
    final id = _id!;
    String? reason;
    if (action == 'report' || action == 'block') {
      final value = await showDialog<String>(
        context: context,
        builder: (_) => _ChatConfirmation(report: action == 'report'),
      );
      if (value == null || !mounted) return;
      reason = value;
    }
    if (action == 'unread') _skipRead = true;
    try {
      await _repo.manage(id, action, reason: reason);
      if (!mounted) return;
      if (action == 'report') {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.servicesDirectoryReported)));
      }
    } catch (_) {
      if (mounted) setState(() => _error = s.serviceChatError);
    }
  }

  Future<void> _older(ServiceConversationDoc before) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final docs = await _repo.older(_id!, before);
      if (!mounted) return;
      setState(() {
        for (final doc in docs) {
          _history[doc.id] = doc;
        }
        _hasMore = docs.length == ServiceConversationRepository.messagePageSize;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = mobileStrings(context).serviceChatError);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _markRead(_Row thread, _Row row, List<ServiceConversationDoc> docs) {
    final seen = thread['lastMessageId'];
    if (seen is! String ||
        _readAttempt == seen ||
        _skipRead ||
        _unread(row) == 0 ||
        !docs.any((doc) => doc.id == seen)) {
      return;
    }
    _readAttempt = seen;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _skipRead || ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      try {
        await _repo.manage(_id!, 'read', seenMessageId: seen);
      } catch (_) {
        if (mounted) _readAttempt = null;
      }
    });
  }

  Future<Uint8List> _image(
    String msg,
    String attachment, {
    bool retry = false,
  }) {
    final key = '$msg:$attachment';
    if (retry) _images.remove(key);
    return _images.putIfAbsent(
      key,
      () => _repo.attachment(_id!, msg, attachment),
    );
  }

  Future<void> _download(String msg, _Row file) async {
    final s = mobileStrings(context);
    try {
      final bytes = await _repo.attachment(_id!, msg, _label(file, 'id'));
      if (!mounted) return;
      await FilePicker.platform.saveFile(
        fileName: _label(file, 'name'),
        bytes: bytes,
      );
    } catch (_) {
      if (mounted) setState(() => _error = s.serviceChatError);
    }
  }

  Widget _bubble(ServiceConversationDoc message, _Row peer) {
    final s = mobileStrings(context);
    final row = message.data();
    final mine = row['senderId'] == widget.uid;
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .75 < 480
              ? MediaQuery.sizeOf(context).width * .75
              : 480,
        ),
        child: Card(
          color: mine ? colors.primaryContainer : colors.surfaceContainerLow,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: mine
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_label(row, 'text').isNotEmpty)
                  SelectableText(_label(row, 'text')),
                for (final raw
                    in (row['attachments'] as List? ?? const [])
                        .whereType<Map>()) ...[
                  if (raw['type'] == 'image')
                    FutureBuilder<Uint8List>(
                      future: _image(message.id, raw['id'] as String),
                      builder: (context, snapshot) {
                        if (snapshot.hasData) {
                          return ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxHeight: 200,
                              maxWidth: 260,
                            ),
                            child: InkWell(
                              onTap: () =>
                                  _download(message.id, _Row.from(raw)),
                              child: Image.memory(
                                snapshot.data!,
                                cacheWidth: 520,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) =>
                                    const Icon(Icons.broken_image_outlined),
                              ),
                            ),
                          );
                        }
                        if (snapshot.hasError) {
                          return TextButton(
                            onPressed: () => setState(
                              () => _image(
                                message.id,
                                raw['id'] as String,
                                retry: true,
                              ),
                            ),
                            child: Text(s.retry),
                          );
                        }
                        return const LinearProgressIndicator();
                      },
                    ),
                  TextButton.icon(
                    onPressed: () => _download(message.id, _Row.from(raw)),
                    icon: const Icon(Icons.download_outlined),
                    label: Text(
                      raw['name'] as String,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _when(context, row['sentAt']),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    if (mine) ...[
                      const SizedBox(width: 6),
                      _receipt(row, peer, s.serviceChatRead),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _receipt(_Row row, _Row peer, String readLabel) {
    final sent = row['sentAt'];
    final read = peer['peerReadAt'];
    final seen =
        sent is Timestamp && read is Timestamp && read.compareTo(sent) >= 0;
    return Icon(
      seen ? Icons.done_all : Icons.done,
      size: 14,
      semanticLabel: seen ? readLabel : null,
    );
  }

  Widget _body(_Row row, _Row thread) {
    final s = mobileStrings(context);
    final blocked = (thread['blockedBy'] as List?)?.isNotEmpty == true;
    return Column(
      children: [
        if (_service(row).isNotEmpty ||
            (_contextPending && widget.serviceName != null))
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: ColoredBox(
              color: Theme.of(context).colorScheme.surface,
              child: Text(
                (_contextPending || _service(row).isEmpty)
                    ? widget.serviceName ?? _service(row)
                    : _service(row),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        Expanded(
          child: _messages == null
              ? const SizedBox.shrink()
              : StreamBuilder<QuerySnapshot<_Row>>(
                  stream: _messages,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(child: Text(s.chatUnavailable));
                    }
                    if (!snapshot.hasData ||
                        snapshot.data!.metadata.isFromCache) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final live = snapshot.data!.docs;
                    _markRead(thread, row, live);
                    for (final doc in live) {
                      _history[doc.id] = doc;
                    }
                    final ordered =
                        {
                          ..._history,
                          for (final doc in live) doc.id: doc,
                        }.values.toList()..sort(
                          (a, b) =>
                              (b.data()['sentAt'] as Timestamp).compareTo(
                                    a.data()['sentAt'] as Timestamp,
                                  ) ==
                                  0
                              ? b.id.compareTo(a.id)
                              : (b.data()['sentAt'] as Timestamp).compareTo(
                                  a.data()['sentAt'] as Timestamp,
                                ),
                        );
                    final showOlder =
                        ordered.isNotEmpty &&
                        _hasMore &&
                        live.length ==
                            ServiceConversationRepository.messagePageSize;
                    return ListView.builder(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      reverse: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      itemCount: ordered.length + (showOlder ? 1 : 0),
                      itemBuilder: (context, i) => i < ordered.length
                          ? _bubble(ordered[i], row)
                          : TextButton(
                              onPressed: _loading
                                  ? null
                                  : () => _older(ordered.last),
                              child: Text(s.serviceChatOlder),
                            ),
                    );
                  },
                ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(6),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (_busy) const LinearProgressIndicator(),
        if (blocked)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(s.serviceChatBlocked),
          )
        else ...[
          if (_files.isNotEmpty)
            Wrap(
              spacing: 6,
              children: [
                for (final file in _files)
                  InputChip(
                    label: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 210),
                      child: Text(
                        file.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    onDeleted: _busy
                        ? null
                        : () => setState(() {
                            _files.remove(file);
                            _nonce = null;
                          }),
                  ),
              ],
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (_id != null)
                    IconButton(
                      tooltip: s.attachFiles,
                      onPressed: _busy ? null : _pick,
                      icon: const Icon(
                        Icons.attach_file,
                        color: Color(0xFF174E72),
                        size: 26,
                      ),
                    ),
                  Expanded(
                    child: TextField(
                      controller: _composer,
                      focusNode: _inputFocus,
                      onTapOutside: (_) => _releaseInput(),
                      enabled: !_busy,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 5000,
                      onChanged: (_) => _nonce = null,
                      decoration: InputDecoration(
                        hintText: s.message,
                        counterText: '',
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: s.send,
                    onPressed: _busy ? null : _send,
                    icon: const Icon(
                      Icons.send_outlined,
                      color: Color(0xFF174E72),
                      size: 26,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _screen(_Row row, _Row thread) {
    final s = mobileStrings(context);
    final title = _label(row, 'peerName').isNotEmpty
        ? _label(row, 'peerName')
        : widget.providerName ?? s.serviceChatLabel;
    final actions = <Widget>[
      if (_id != null && row.isNotEmpty)
        PopupMenuButton<String>(
          onSelected: _action,
          itemBuilder: (_) => [
            if (row['isProvider'] == true)
              PopupMenuItem(
                value: row['classification'] == 'client' ? 'request' : 'client',
                child: Text(
                  row['classification'] == 'client'
                      ? s.serviceChatMoveRequest
                      : s.serviceChatMoveClient,
                ),
              ),
            if (row['archived'] == true)
              PopupMenuItem(value: 'restore', child: Text(s.serviceChatRestore))
            else
              PopupMenuItem(
                value: 'archive',
                child: Text(s.serviceChatArchive),
              ),
            PopupMenuItem(value: 'unread', child: Text(s.serviceChatUnread)),
            if ((thread['blockedBy'] as List?)?.isEmpty != false)
              PopupMenuItem(value: 'block', child: Text(s.serviceChatBlock)),
            PopupMenuItem(value: 'report', child: Text(s.serviceChatReport)),
          ],
        ),
    ];
    final header = ListTile(
      dense: true,
      textColor: widget.embedded
          ? Theme.of(context).colorScheme.onSurface
          : Colors.white,
      iconColor: widget.embedded
          ? Theme.of(context).colorScheme.onSurface
          : Colors.white,
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(switch (row['peerRole']) {
        'worker' => s.worker,
        'employer' => s.employer,
        'service_provider' => s.serviceProviderRole,
        _ =>
          row['isProvider'] == true
              ? s.serviceChatLabel
              : s.serviceProviderRole,
      }),
      leading: row.isEmpty
          ? null
          : _ChatAvatar(
              row: row,
              bytes:
                  row['isProvider'] == true ||
                      _label(row, 'providerLogo').isEmpty
                  ? null
                  : (_headerAvatar ??= _repo
                        .avatar(_id!)
                        .onError((_, __) => null)),
              onTap: row['isProvider'] == true
                  ? null
                  : () => _openProvider(context, _label(row, 'peerId')),
            ),
    );
    if (widget.embedded) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: header),
              ...actions,
            ],
          ),
          const Divider(height: 1),
          Expanded(child: _body(row, thread)),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xFF11334D),
        title: header,
        actions: actions,
      ),
      body: _body(row, thread),
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
    stream: _account,
    initialData: false,
    builder: (context, session) {
      if (session.data != true) return const SizedBox.shrink();
      if (_checkingExisting) {
        return Scaffold(
          appBar: AppBar(
            title: Text(
              widget.providerName ?? mobileStrings(context).serviceChatLabel,
            ),
          ),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      if (_id == null) return _screen({}, {});
      return StreamBuilder<DocumentSnapshot<_Row>>(
        stream: _thread,
        builder: (context, thread) => StreamBuilder<DocumentSnapshot<_Row>>(
          stream: _preview,
          builder: (context, preview) {
            if (thread.hasError ||
                preview.hasError ||
                (thread.data?.metadata.isFromCache == false &&
                    thread.data?.exists == false) ||
                (preview.data?.metadata.isFromCache == false &&
                    preview.data?.exists == false)) {
              return Scaffold(
                appBar: widget.embedded ? null : AppBar(),
                body: Center(
                  child: Text(mobileStrings(context).chatUnavailable),
                ),
              );
            }
            if (!thread.hasData ||
                !preview.hasData ||
                thread.data!.metadata.isFromCache ||
                preview.data!.metadata.isFromCache) {
              const progress = Center(child: CircularProgressIndicator());
              return widget.embedded
                  ? progress
                  : Scaffold(appBar: AppBar(), body: progress);
            }
            return _screen(preview.data!.data()!, thread.data!.data()!);
          },
        ),
      );
    },
  );
}

class _ChatConfirmation extends StatefulWidget {
  const _ChatConfirmation({required this.report});
  final bool report;
  @override
  State<_ChatConfirmation> createState() => _ChatConfirmationState();
}

class _ChatConfirmationState extends State<_ChatConfirmation> {
  String _reason = '';
  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final title = widget.report ? s.serviceChatReport : s.serviceChatBlock;
    return AlertDialog(
      title: Text(title),
      content: widget.report
          ? TextField(
              maxLength: 500,
              minLines: 2,
              maxLines: 3,
              onChanged: (value) => _reason = value,
              decoration: InputDecoration(hintText: s.serviceChatReportReason),
            )
          : Text(s.serviceChatBlockConfirm),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _reason),
          child: Text(title),
        ),
      ],
    );
  }
}
