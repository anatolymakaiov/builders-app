import '../services/chat_profile_navigation_service.dart';
import 'service_chat_document.dart';

import 'dart:async';
import 'dart:typed_data' show BytesBuilder;

import 'package:record/record.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import 'private_chat_media.dart';
import '../services/service_forward_targets.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:test_app/theme/app_cards.dart' show PaperCard;
import 'package:flutter/services.dart';

import 'mobile_chat_media_gallery.dart';

import 'package:intl/intl.dart';

import '../l10n/mobile_strings.dart';
import '../services/notification_service.dart';
import '../services/multi_account_service.dart';
import '../services/service_conversation_repository.dart';
import '../services/service_directory_repository.dart';
import '../theme/app_profile_widgets.dart';
import '../theme/app_colors.dart';
import '../theme/stroyka_background.dart';
import '../web_app/services/web_chat_media_service.dart';
import '../web_app/services/web_media_pipeline.dart';
import 'service_directory_page.dart';

typedef _Row = Map<String, dynamic>;

String _label(_Row row, String key) =>
    row[key] is String ? row[key] as String : '';
String _service(_Row row) => (row['service'] as Map?)?['name'] as String? ?? '';
int _unread(_Row row) => row['unread'] as int? ?? 0;

String _when(BuildContext context, Object? value, {bool date = true}) {
  if (value is! Timestamp) return '';
  final locale = Localizations.localeOf(context).languageCode;
  final local = value.toDate().toLocal();
  if (date) return DateFormat.MMMd(locale).add_jm().format(local);
  return DateUtils.isSameDay(local, DateTime.now())
      ? DateFormat.jm(locale).format(local)
      : DateFormat.MMMd(locale).format(local);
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
    this.repository,
  });

  final ServiceConversationRepository? repository;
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
                .where(
                  (doc) =>
                      doc.data()['archived'] != true &&
                      doc.data()['hidden'] != true,
                )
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
    this.frame,
  });
  final Widget Function(Widget, String, String, String, bool, VoidCallback)?
  frame;
  final String uid;
  final ServiceConversationDoc doc;
  @override
  Widget build(BuildContext context) {
    final row = doc.data();
    final s = mobileStrings(context);
    if (frame != null)
      return frame!(
        SizedBox.square(
          dimension: 50,
          child: FittedBox(
            child: _ChatAvatar(
              row: row,
              bytes: row['isProvider'] == true
                  ? null
                  : ServiceConversationRepository(uid)
                        .avatar(doc.id)
                        .onError((_, __) => null),
            ),
          ),
        ),
        _label(row, 'peerName'),
        _label(row, 'lastMessage').isEmpty
            ? _service(row)
            : _label(row, 'lastMessage'),
        _when(context, row['updatedAt']),
        _unread(row) > 0,
        () => openServiceConversation(context, uid, doc.id),
      );
    return StroykaSurface(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        horizontalTitleGap: 12,
        titleTextStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 16,
          color: AppColors.ink,
        ),
        subtitleTextStyle: const TextStyle(
          fontSize: 14,
          color: AppColors.muted,
        ),
        leading: _ChatAvatar(
          row: row,
          bytes: row['isProvider'] == true
              ? null
              : ServiceConversationRepository(uid)
                    .avatar(doc.id)
                    .onError((_, __) => null),
        ),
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
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Tooltip(
              message: _when(context, row['updatedAt']),
              child: Text(
                _when(context, row['updatedAt'], date: false),
                style: const TextStyle(color: AppColors.action, fontSize: 12),
              ),
            ),
            if (_unread(row) > 0)
              Badge(
                backgroundColor: AppColors.action,
                label: Text('${_unread(row)}'),
              ),
          ],
        ),
        onTap: () => openServiceConversation(context, uid, doc.id),
      ),
    );
  }
}

typedef ConversationAction = (String, IconData, String);
_Row projectConversation(_Row row, String? op) => switch (op) {
  'client' || 'request' => {...row, 'classification': op},
  'archive' || 'restore' => {...row, 'archived': op == 'archive'},
  'hide' => {...row, 'hidden': true, 'unread': 0},
  _ => row,
};

List<ConversationAction> conversationActions(
  BuildContext context,
  _Row row,
  bool provider,
) {
  final s = mobileStrings(context);
  final archived = row['archived'] == true;
  final client = row['classification'] == 'client';
  return [
    if (provider && !archived)
      client
          ? ('request', Icons.person_remove_outlined, s.serviceChatMoveRequest)
          : ('client', Icons.person_add_alt, s.serviceChatMoveClient),
    if (archived)
      ('restore', Icons.unarchive_outlined, s.serviceChatRestore)
    else
      ('archive', Icons.archive_outlined, s.serviceChatArchive),
    ('hide', Icons.delete_outline, s.deleteForMe),
  ];
}

class ConversationSwipeCard extends StatefulWidget {
  const ConversationSwipeCard({
    super.key,
    required this.actions,
    required this.onAction,
    required this.child,
  });
  final List<ConversationAction> actions;
  final ValueChanged<String> onAction;
  final Widget child;
  @override
  State<ConversationSwipeCard> createState() => _ConversationSwipeCardState();
}

class _ConversationSwipeCardState extends State<ConversationSwipeCard> {
  double offset = 0;
  bool dragging = false;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (ctx, box) {
      final width = (box.maxWidth - 36).clamp(
        0.0,
        widget.actions.length * 96.0,
      );
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => setState(() => dragging = true),
        onHorizontalDragUpdate: (d) => setState(
          () => offset = (offset - (d.primaryDelta ?? 0)).clamp(0.0, width),
        ),
        onHorizontalDragCancel: () => setState(() {
          dragging = false;
          offset = 0;
        }),
        onHorizontalDragEnd: (e) => setState(() {
          final velocity = e.primaryVelocity ?? 0;
          dragging = false;
          offset = velocity < -240 || (velocity < 240 && offset > width * .2)
              ? width
              : 0;
        }),
        child: ClipRect(
          child: Stack(
            children: [
              if (offset > 0)
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: width,
                      height: double.infinity,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final a in widget.actions)
                            Expanded(
                              child: Material(
                                color: switch (a.$1) {
                                  'hide' => const Color(0xffa22e37),
                                  'archive' => const Color(0xff244965),
                                  _ => const Color(0xff00695c),
                                },
                                child: InkWell(
                                  onTap: () {
                                    setState(() => offset = 0);
                                    widget.onAction(a.$1);
                                  },
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(a.$2, color: Colors.white),
                                      Flexible(
                                        child: Text(
                                          a.$3,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              AnimatedContainer(
                duration: dragging
                    ? Duration.zero
                    : const Duration(milliseconds: 145),
                transform: Matrix4.translationValues(-offset, 0, 0),
                child: offset == 0
                    ? widget.child
                    : GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => offset = 0),
                        child: IgnorePointer(child: widget.child),
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _InboxState extends State<ServiceConversationInbox> {
  late final _repo =
      widget.repository ?? ServiceConversationRepository(widget.uid);
  int _limit = 50;
  late var _stream = widget.provider ? _repo.allThreads() : _repo.inbox(_limit);
  String _tab = 'request';
  String _query = '';
  Timer? _searchDelay;

  bool _archive = false;
  bool _searchOpen = false;
  String? _selected;
  final _pending = <String, String>{};
  _Row _effective(ServiceConversationDoc doc) =>
      projectConversation(doc.data(), _pending[doc.id]);
  Future<void> _swipe(String id, _Row data, [String? action]) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final s = mobileStrings(context);
    if (_pending.containsKey(id)) return;
    final op =
        action ??
        await showModalBottomSheet<String>(
          context: context,
          builder: (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final a in conversationActions(
                  context,
                  data,
                  widget.provider,
                ))
                  ListTile(
                    leading: Icon(a.$2),
                    title: Text(a.$3),
                    onTap: () => Navigator.pop(ctx, a.$1),
                  ),
              ],
            ),
          ),
        );
    if (!mounted || op == null || _pending.containsKey(id)) return;
    if (op == 'hide' &&
        await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(s.deleteForMe),
                content: Text(_label(data, 'peerName')),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: Text(s.cancel),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(s.delete),
                  ),
                ],
              ),
            ) !=
            true) {
      return;
    }
    if (!mounted || _pending.containsKey(id)) return;
    setState(() {
      _pending[id] = op;
      if (_selected == id) _selected = null;
    });
    try {
      await _repo.manage(id, op);
      if (!mounted) return;
      await _repo
          .preview(id)
          .firstWhere((doc) {
            final current = doc.data();
            return !doc.metadata.isFromCache &&
                current != null &&
                switch (op) {
                  'hide' => current['hidden'] == true,
                  'restore' || 'archive' =>
                    (current['archived'] == true) == (op == 'archive'),
                  _ => current['classification'] == op,
                };
          })
          .timeout(const Duration(seconds: 6));
    } on TimeoutException {
      if (mounted)
        setState(
          () => _stream = widget.provider
              ? _repo.allThreads()
              : _repo.inbox(_limit, query: _query),
        );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.serviceChatError)));
    } finally {
      if (mounted) setState(() => _pending.remove(id));
    }
  }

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
        if (!widget.provider) _stream = _repo.inbox(_limit, query: _query);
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
              onPressed: () => setState(
                () => _stream = widget.provider
                    ? _repo.allThreads()
                    : _repo.inbox(_limit, query: _query),
              ),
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
          final row = _effective(doc);
          return row['hidden'] != true &&
              (!widget.provider ||
                  _query.isEmpty ||
                  (row['searchTerms'] as List? ?? []).contains(_query)) &&
              (row['archived'] == true) == _archive &&
              (_archive ||
                  !widget.provider ||
                  (row['classification'] ?? 'request') == _tab);
        }).toList();
        return LayoutBuilder(
          builder: (context, box) {
            final split = box.maxWidth >= 840;
            final list = GestureDetector(
              onHorizontalDragEnd: widget.provider
                  ? (event) {
                      final v = event.primaryVelocity ?? 0;
                      const tabs = ['request', 'client', 'archive'];
                      final i =
                          tabs.indexOf(_archive ? 'archive' : _tab) +
                          (v < 0 ? 1 : -1);
                      if (v.abs() < 250 || i < 0 || i > 2) return;
                      FocusManager.instance.primaryFocus?.unfocus();
                      setState(() {
                        _selected = null;
                        _archive = i == 2;
                        if (!_archive) _tab = tabs[i];
                      });
                    }
                  : null,
              child: Column(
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
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(
                                          color: const Color(0xFF153343),
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          if (widget.provider)
                            Builder(
                              builder: (context) {
                                int count(String category) => docs.where((doc) {
                                  final item = _effective(doc);
                                  return item['hidden'] != true &&
                                      (item['archived'] == true
                                              ? 'archive'
                                              : item['classification'] ??
                                                    'request') ==
                                          category;
                                }).length;
                                return SegmentedButton<String>(
                                  style: SegmentedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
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
                                      label: Text(
                                        "${s.serviceChatArchive} (${count('archive')})",
                                      ),
                                    ),
                                  ],
                                  showSelectedIcon: false,
                                  selected: {_archive ? 'archive' : _tab},
                                  onSelectionChanged: (value) => setState(() {
                                    _selected = null;
                                    FocusManager.instance.primaryFocus
                                        ?.unfocus();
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
                              if (!widget.provider && docs.length == _limit)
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
                        final row = _effective(doc);
                        final unread = _unread(row);
                        return ConversationSwipeCard(
                          key: ValueKey('service-' + widget.uid + ':' + doc.id),
                          actions: conversationActions(
                            context,
                            row,
                            widget.provider,
                          ),
                          onAction: (value) => _swipe(doc.id, row, value),
                          child: PaperCard(
                            margin: const EdgeInsets.only(bottom: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              contentPadding: const EdgeInsets.only(
                                left: 12,
                                right: 4,
                                top: 4,
                                bottom: 4,
                              ),
                              horizontalTitleGap: 12,
                              selected: split && _selected == doc.id,
                              onLongPress: () => _swipe(doc.id, row),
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
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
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
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    _label(row, 'lastMessage').isEmpty &&
                                            row['hasAttachment'] == true
                                        ? s.attachFiles
                                        : _label(row, 'lastMessage'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: unread > 0
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          _when(context, row['updatedAt']),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                      ),
                                      if (unread > 0) ...[
                                        const SizedBox(width: 8),
                                        Badge(
                                          backgroundColor: AppColors.action,
                                          label: Text(
                                            unread > 99 ? '99+' : '$unread',
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                              trailing: IconButton(
                                tooltip: s.actions,
                                icon: const Icon(Icons.more_vert),
                                onPressed: () => _swipe(doc.id, row),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
            if (!split) return list;
            return Row(
              children: [
                SizedBox(width: box.maxWidth >= 1100 ? 420 : 365, child: list),
                const VerticalDivider(width: 1),
                Expanded(
                  child: _selected == null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.forum_outlined,
                                size: 36,
                                color: AppColors.action,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                loading
                                    ? s.serviceChatClients
                                    : visible.isEmpty
                                    ? s.noChats
                                    : s.openChat,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ],
                          ),
                        )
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
      builder: (_) => directoryHostPage(
        context,
        ServiceDirectoryProfilePage(
          repository: ServiceDirectoryRepository(),
          providerId: providerId,
        ),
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
              radius: 24,
              backgroundImage: MemoryImage(snapshot.data!),
            )
          : StroykaAvatar(
              size: 48,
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
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 52, height: 52),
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
    if (MultiAccountState.switchTargetUid.value != null) _clearSend();
    if (MultiAccountState.switchTargetUid.value != null && _recording) {
      _micStream?.cancel();
      _micBytes = null;
      _recorder.cancel();
      _recording = false;
    }

    if (MultiAccountState.pendingSwitchTargetUid != null) {
      _releaseInput();
      ServiceConversationRepository.clearAttachments();
      _images.clear();
      _history.clear();
    }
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
  String? _id, _readAttempt, _nonce, _replyTo;
  String? _pendingNonce, _pendingCaption;
  int _pendingFiles = 0;
  bool _failedSend = false;
  Timer? _sendTimeout;
  void _clearSend() {
    _sendTimeout?.cancel();
    _pendingNonce = null;
    _pendingCaption = null;
    _pendingFiles = 0;
    _failedSend = false;
  }

  Widget _sending(int count) {
    final s = mobileStrings(context);
    return Align(
      alignment: Alignment.centerRight,
      child: PaperCard(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if ((_pendingCaption ?? '').isNotEmpty)
                Text(
                  _pendingCaption!,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              if (count > 0) Text(s.files + ' (' + count.toString() + ')'),
              if (_failedSend)
                TextButton.icon(
                  onPressed: _busy ? null : _send,
                  icon: const Icon(Icons.refresh),
                  label: Text(s.retry),
                )
              else
                Text(s.sending),
            ],
          ),
        ),
      ),
    );
  }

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
    _sendTimeout?.cancel();
    _inputFocus.dispose();
    _images.clear();
    _history.clear();
    _files.clear();
    _micStream?.cancel();
    _micBytes = null;
    _device?.dispose();
    _sendTimeout?.cancel();
    _composer.dispose();
    super.dispose();
  }

  AudioRecorder? _device;
  AudioRecorder get _recorder => _device ??= AudioRecorder();
  bool _recording = false, _recordBusy = false;
  StreamSubscription<Uint8List>? _micStream;
  BytesBuilder? _micBytes;
  bool _tooLarge = false;
  Future<void> _record({bool cancel = false}) async {
    if (_recordBusy || _busy) return;
    final s = mobileStrings(context);
    final id = _id;
    setState(() => _recordBusy = true);
    try {
      if (_recording) {
        await _recorder.stop().timeout(const Duration(seconds: 6));
        await _micStream?.cancel();
        _micStream = null;
        final bytes = _micBytes?.takeBytes();
        if (!mounted) return;
        setState(() => _recording = false);
        if (cancel ||
            id != _id ||
            MultiAccountState.switchTargetUid.value != null)
          return;
        if (bytes == null || bytes.length < 512 || _tooLarge) {
          setState(
            () => _error = _tooLarge
                ? s.serviceChatFileLimit
                : s.recordingInvalid,
          );
          return;
        }
        _files.add(
          WebPendingChatAttachment(
            type: 'audio',
            fileName: 'voice_${ServiceConversationRepository.nonce()}.wav',
            bytes: voiceWave(bytes),
            mimeType: 'audio/wav',
          ),
        );
        _nonce = null;
        await _send();
      } else {
        _releaseInput();
        if (!await _recorder.hasPermission()) {
          if (mounted) setState(() => _error = s.microphoneRequired);
          return;
        }
        if (!mounted ||
            id != _id ||
            MultiAccountState.switchTargetUid.value != null)
          return;
        final stream = await _recorder.startStream(
          const RecordConfig(
            encoder: AudioEncoder.pcm16bits,
            sampleRate: 24000,
            numChannels: 1,
          ),
        );
        if (!mounted ||
            MultiAccountState.switchTargetUid.value != null ||
            id != _id) {
          await _recorder.cancel();
          return;
        }
        if (!mounted ||
            id != _id ||
            MultiAccountState.switchTargetUid.value != null) {
          await _recorder.cancel();
          return;
        }
        _micBytes = BytesBuilder(copy: false);
        _tooLarge = false;
        _micStream = stream.listen(
          (chunk) {
            if ((_micBytes?.length ?? 0) + chunk.length >
                ServiceConversationRepository.maxBytes) {
              _tooLarge = true;
              unawaited(_record());
            } else {
              _micBytes?.add(chunk);
            }
          },
          onError: (Object e) {
            _tooLarge = true;
            unawaited(_record(cancel: true));
          },
        );
        setState(() {
          _recording = true;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted)
        setState(() {
          _recording = false;
          _error = s.couldNotSendVoice;
        });
    } finally {
      if (mounted) setState(() => _recordBusy = false);
    }
  }

  Future<void> _callPeer() async {
    final s = mobileStrings(context);
    try {
      final phone = await _repo
          .callNumber(_id!)
          .timeout(const Duration(seconds: 10));
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != widget.uid)
        return;
      if (phone == null ||
          !await launchUrl(
            Uri(scheme: 'tel', path: phone.replaceAll(RegExp('[^+0-9]'), '')),
          )) {
        if (mounted)
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(s.noPhone)));
      }
    } catch (_) {
      if (mounted) setState(() => _error = s.serviceChatError);
    }
  }

  Future<void> _pick() async {
    try {
      final s = mobileStrings(context);
      final kind = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in [
                ('camera', Icons.camera_alt_outlined, s.addPhoto),
                ('photos', Icons.photo_library_outlined, s.photos),
                ('files', Icons.insert_drive_file_outlined, s.files),
              ])
                ListTile(
                  leading: Icon(item.$2),
                  title: Text(item.$3),
                  onTap: () => Navigator.pop(ctx, item.$1),
                ),
            ],
          ),
        ),
      );
      if (kind == null || !mounted) return;
      final media = WebChatMediaService();
      final source = <WebPendingChatAttachment>[];
      if (kind == 'camera') {
        final picture = await ImagePicker().pickImage(
          source: ImageSource.camera,
          maxWidth: 1920,
          maxHeight: 1920,
          imageQuality: 86,
        );
        if (picture != null)
          source.add(
            WebPendingChatAttachment(
              type: 'image',
              fileName: picture.name,
              bytes: await picture.readAsBytes(),
            ),
          );
      } else {
        source.addAll(
          await (kind == 'photos' ? media.pickImages() : media.pickFiles()),
        );
      }
      if (!mounted || source.isEmpty) return;
      if (source.length + _files.length > 4) {
        setState(() => _error = mobileStrings(context).serviceChatFileLimit);
        return;
      }
      final files = await WebMediaPipeline.mapBounded(source, (
        file,
        index,
      ) async {
        if (file.type != 'image' ||
            file.bytes.length < 160 * 1024 ||
            !RegExp(
              r'\.(jpg|jpeg)$',
              caseSensitive: false,
            ).hasMatch(file.fileName)) {
          return file;
        }
        try {
          final photo = await WebMediaPipeline.optimizeImage(
            bytes: file.bytes,
            fileName: file.fileName,
            contentType: file.mimeType ?? 'image/jpeg',
          );
          if (photo.bytes.length >= file.bytes.length) return file;
          return WebPendingChatAttachment(
            type: 'image',
            fileName: photo.fileName,
            bytes: photo.bytes,
          );
        } catch (_) {
          return file;
        }
      });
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
    if (_busy || _recording) return;
    _releaseInput();
    final text = _composer.text.trim();
    if (text.isEmpty && _files.isEmpty) {
      return;
    }
    final s = mobileStrings(context);
    final key = _nonce ??= ServiceConversationRepository.nonce();
    setState(() {
      _pendingNonce = key;
      _pendingCaption = text;
      _pendingFiles = _files.length;
      _failedSend = false;
      _busy = true;
      _error = null;
    });
    try {
      final id = await _repo.send(
        id: _contextPending ? null : _id,
        providerId: _id == null || _contextPending ? widget.providerId : null,
        serviceId: _id == null || _contextPending ? widget.serviceId : null,
        text: text,
        nonce: key,
        replyTo: _replyTo,
        attachments: List.of(_files),
      );
      if (!mounted || (_pendingNonce != key && _nonce != key)) return;
      setState(() {
        if (_id == null) _listen(id);
        _sendTimeout?.cancel();
        _sendTimeout = Timer(const Duration(seconds: 10), () {
          if (mounted && _pendingNonce == key) setState(_clearSend);
        });
        _replyTo = null;
        _composer.clear();
        _files.clear();
        _nonce = null;
        _contextPending = false;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          if (_pendingNonce == key) {
            _error = s.serviceChatError;
            _failedSend = true;
          }
        });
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
    if (retry) {
      _images.remove(key);
      _repo.forget(_id!, msg);
    }
    if (_images.length >= 20 && !_images.containsKey(key)) {
      _images.remove(_images.keys.first);
    }
    return _images.putIfAbsent(
      key,
      () => _repo.attachment(_id!, msg, attachment),
    );
  }

  Future<void> _gallery(ServiceConversationDoc message, String file) async {
    final id = _id;
    if (id == null) return;
    final choices = <(ServiceConversationDoc, _Row)>[];
    for (final item in _history.values) {
      final data = item.data();
      if (data['deletedForEveryone'] == true ||
          (data['hiddenFor'] as List? ?? []).contains(widget.uid))
        continue;
      for (final a in (data['attachments'] as List? ?? []).whereType<Map>()) {
        if (a['type'] == 'image' && a['id'] is String)
          choices.add((item, _Row.from(a)));
      }
    }
    choices.sort(
      (a, b) =>
          ((a.$1.data()['sentAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0)
              .compareTo(
                (b.$1.data()['sentAt'] as Timestamp?)?.millisecondsSinceEpoch ??
                    0,
              ),
    );
    final start = choices.indexWhere(
      (pair) => pair.$1.id == message.id && pair.$2['id'] == file,
    );
    if (start < 0) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (ctx) => StreamBuilder<bool>(
          stream: _repo.ownsSession(),
          builder: (ctx, session) {
            if (session.data != true || !mounted || _id != id) {
              if (session.data == false)
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (ctx.mounted && ModalRoute.of(ctx)?.isCurrent == true)
                    Navigator.pop(ctx);
                });
              return const ColoredBox(color: Colors.black);
            }
            return ChatPhotoViewer(
              start: start,
              photos: [
                for (final pair in choices)
                  (retry) =>
                      _image(pair.$1.id, pair.$2['id'] as String, retry: retry),
              ],
              save: (index) =>
                  _download(choices[index].$1.id, choices[index].$2),
              forward: (index) => _forwardMessage(choices[index].$1),
            );
          },
        ),
      ),
    );
  }

  Future<void> _download(String msg, _Row file) async {
    final s = mobileStrings(context);
    try {
      final thread = _id!;
      final bytes = await _repo.attachment(thread, msg, _label(file, 'id'));
      if (!mounted ||
          thread != _id ||
          MultiAccountState.pendingSwitchTargetUid != null)
        return;
      await showChatDocument(context, bytes, _label(file, 'name'));
    } catch (_) {
      if (mounted) setState(() => _error = s.serviceChatError);
    }
  }

  Future<void> _forwardMessage(ServiceConversationDoc message) async {
    final s = mobileStrings(context);
    _releaseInput();
    final source = _id;
    if (source == null || _busy) return;
    setState(() => _busy = true);
    try {
      if (message.data()['deletedForEveryone'] == true ||
          (message.data()['hiddenFor'] as List? ?? []).contains(widget.uid))
        throw StateError('Source unavailable');
      final choices = await _repo.forwardThreads();
      if (!mounted || _id != source) return;
      choices.sort(
        (a, b) => a.id == b.id
            ? 0
            : a.id == source
            ? 1
            : b.id == source
            ? -1
            : 0,
      );
      final normal = ServiceForwardTargets(widget.uid);
      final target = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(title: Text(s.forward)),

              FutureBuilder<List<(String, String)>>(
                future: normal.targets,
                builder: (ctx, snap) {
                  if (snap.hasError)
                    return ListTile(
                      title: Text(s.serviceChatError),
                      trailing: IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    );
                  if (!snap.hasData) return const LinearProgressIndicator();
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (choices.isEmpty && snap.requireData.isEmpty)
                        ListTile(title: Text(s.noChats)),
                      if (snap.requireData.isNotEmpty)
                        ListTile(title: Text(s.messagesChats)),
                      for (final to in snap.requireData)
                        ListTile(
                          leading: const Icon(Icons.chat_outlined),
                          title: Text(to.$2),
                          onTap: () => Navigator.pop(ctx, 'chat:' + to.$1),
                        ),
                    ],
                  );
                },
              ),
              for (final thread in choices)
                ListTile(
                  title: Text(
                    _label(thread.data(), 'peerName').isEmpty
                        ? s.serviceChatLabel
                        : _label(thread.data(), 'peerName'),
                  ),
                  leading: Icon(
                    thread.id == source ? Icons.chat_outlined : Icons.forward,
                  ),
                  subtitle: Text(
                    thread.id == source ? s.chat : _service(thread.data()),
                  ),
                  onTap: () => Navigator.pop(ctx, thread.id),
                ),
            ],
          ),
        ),
      );
      if (target == null ||
          !mounted ||
          source != _id ||
          MultiAccountState.switchTargetUid.value != null)
        return;
      final data = await _repo.messageForForward(source, message.id);
      if (!mounted || source != _id) return;
      final files = <WebPendingChatAttachment>[];
      for (final file
          in (data['attachments'] as List? ?? []).whereType<Map>()) {
        final bytes = await _repo.attachment(
          source,
          message.id,
          file['id'] as String,
        );
        files.add(
          WebPendingChatAttachment(
            type: file['type'] as String,
            fileName: file['name'] as String,
            mimeType: file['mime'] as String?,
            bytes: bytes,
          ),
        );
      }
      if (!mounted ||
          _id != source ||
          FirebaseAuth.instance.currentUser?.uid != widget.uid) {
        return;
      }
      if (target.startsWith('chat:')) {
        await normal.deliver(target.substring(5), _label(data, 'text'), files);
      } else {
        await _repo.send(
          id: target,
          forwarded: true,
          text: _label(data, 'text'),
          attachments: files,
          nonce: ServiceConversationRepository.nonce(),
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.messageForwarded)));
      }
    } catch (_) {
      if (mounted) setState(() => _error = s.couldNotForward);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _messageActions(ServiceConversationDoc message) async {
    if (_id == null || _busy) return;
    _releaseInput();
    final s = mobileStrings(context);
    final data = message.data();
    final own = data['senderId'] == widget.uid;
    final text = _label(data, 'text');
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) {
        Widget option(String op, IconData icon, String title) => ListTile(
          leading: Icon(icon),
          title: Text(title),
          onTap: () => Navigator.pop(ctx, op),
        );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (own) option('edit', Icons.edit_outlined, s.editMessage),
                option('reply', Icons.reply, s.reply),
                option('copy', Icons.copy, s.copy),
                option('forward', Icons.forward, s.forward),
                option(
                  'deleteForMe',
                  Icons.visibility_off_outlined,
                  s.deleteForMe,
                ),
                if (own)
                  option(
                    'deleteForEveryone',
                    Icons.delete_outline,
                    s.deleteForEveryone,
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || choice == null) return;
    if (choice == 'forward') {
      await _forwardMessage(message);
      return;
    }
    if (choice == 'copy') {
      await Clipboard.setData(
        ClipboardData(
          text: text.isNotEmpty
              ? text
              : (data['attachments'] as List? ?? [])
                    .whereType<Map>()
                    .map((m) => m['name'])
                    .join(', '),
        ),
      );
      return;
    }
    if (choice == 'reply') {
      setState(() {
        _replyTo = message.id;
        _nonce = null;
      });
      _inputFocus.requestFocus();
      return;
    }
    String? replacement;
    if (choice == 'edit') {
      var draft = text;
      replacement = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(s.editMessage),
          content: TextFormField(
            initialValue: text,
            maxLength: 5000,
            maxLines: 4,
            onChanged: (v) => draft = v,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, draft.trim()),
              child: Text(s.save),
            ),
          ],
        ),
      );
      if (replacement == null || replacement.isEmpty) return;
    }
    if (!mounted) return;
    try {
      await _repo.manage(
        _id!,
        choice,
        messageId: message.id,
        text: replacement,
      );
      if (!mounted) return;
      if (choice != 'edit') {
        _repo.forget(_id!, message.id);
        _images.removeWhere((key, _) => key.startsWith('${message.id}:'));
      }
      setState(() => _history.remove(message.id));
    } catch (_) {
      if (mounted) setState(() => _error = s.serviceChatError);
    }
  }

  Widget _bubble(ServiceConversationDoc message, _Row peer) {
    final s = mobileStrings(context);
    final row = message.data();
    if (row['deletedForEveryone'] == true) {
      return Center(child: Text(s.messageDeleted));
    }
    if ((row['hiddenFor'] as List? ?? []).contains(widget.uid)) {
      return const SizedBox.shrink();
    }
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
        child: GestureDetector(
          onLongPress: () => _messageActions(message),
          onSecondaryTap: () => _messageActions(message),
          child: PaperCard(
            color: mine ? colors.primaryContainer : colors.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: mine
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (row['replyTo'] is String)
                    Text(
                      _label(
                            _history[row['replyTo']]?.data()['hiddenFor']
                                        is List &&
                                    (_history[row['replyTo']]
                                                ?.data()['hiddenFor']
                                            as List)
                                        .contains(widget.uid)
                                ? {}
                                : _history[row['replyTo']]?.data() ?? {},
                            'text',
                          ).isEmpty
                          ? s.reply
                          : _label(_history[row['replyTo']]!.data(), 'text'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontStyle: FontStyle.italic),
                    ),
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
                                maxHeight: 240,
                                maxWidth: 260,
                              ),
                              child: InkWell(
                                onTap: () =>
                                    _gallery(message, raw['id'] as String),
                                child: Image.memory(
                                  snapshot.data!,
                                  cacheWidth: 520,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => TextButton(
                                    onPressed: () => setState(
                                      () => _image(
                                        message.id,
                                        raw['id'] as String,
                                        retry: true,
                                      ),
                                    ),
                                    child: Text(s.retry),
                                  ),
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
                      )
                    else if (_label(
                      _Row.from(raw),
                      'name',
                    ).toLowerCase().endsWith('.wav'))
                      PrivateVoiceMessage(
                        key: ValueKey(raw['id']),
                        read: (retry) => _image(
                          message.id,
                          raw['id'] as String,
                          retry: retry,
                        ),
                      )
                    else
                      TextButton.icon(
                        onPressed: () => _download(message.id, _Row.from(raw)),
                        icon: const Icon(Icons.description_outlined),
                        label: Text(
                          raw['name'] as String,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  MobileChatMediaThenText(
                    text: _label(row, 'text').isEmpty
                        ? null
                        : Text(_label(row, 'text')),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (row['forwarded'] == true)
                        Tooltip(
                          message: s.forwarded,
                          child: const Icon(Icons.forward, size: 16),
                        ),
                      if (row['editedAt'] != null) Text('${s.edited} '),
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
        if (widget.embedded &&
            (_service(row).isNotEmpty ||
                (_contextPending && widget.serviceName != null)))
          Container(
            width: double.infinity,
            color: const Color(0xFF11334D),
            padding: const EdgeInsets.fromLTRB(16, 2, 14, 10),
            child: Text(
              (_contextPending || _service(row).isEmpty)
                  ? widget.serviceName ?? _service(row)
                  : _service(row),
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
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
                    final pending = _pendingNonce;
                    final delivered =
                        pending != null &&
                        live.any(
                          (doc) =>
                              doc.data()['senderId'] == widget.uid &&
                              doc.data()['nonce'] == pending,
                        );
                    if (delivered)
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!mounted || pending != _pendingNonce) return;
                        setState(() {
                          if (_nonce == pending) {
                            _composer.clear();
                            _files.clear();
                            _nonce = null;
                            _replyTo = null;
                            _contextPending = false;
                          }
                          _clearSend();
                          _error = null;
                        });
                      });
                    _markRead(thread, row, live);
                    for (final doc in live) {
                      if (doc.data()['deletedForEveryone'] == true ||
                          (doc.data()['hiddenFor'] as List? ?? []).contains(
                            widget.uid,
                          )) {
                        _repo.forget(_id!, doc.id);
                        _images.removeWhere(
                          (key, _) => key.startsWith('${doc.id}:'),
                        );
                      }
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
                    final pendingRow =
                        pending != null && !delivered && !_failedSend;
                    return ListView.builder(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      reverse: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      itemCount:
                          ordered.length +
                          (showOlder ? 1 : 0) +
                          (pendingRow ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == 0 && pendingRow)
                          return _sending(_pendingFiles);
                        final i = index - (pendingRow ? 1 : 0);
                        return i < ordered.length
                            ? _bubble(ordered[i], row)
                            : TextButton(
                                onPressed: _loading
                                    ? null
                                    : () => _older(ordered.last),
                                child: Text(s.serviceChatOlder),
                              );
                      },
                    );
                  },
                ),
        ),
        if (_pendingNonce != null && (_id == null || _failedSend))
          _sending(_pendingFiles),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(6),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (_replyTo != null)
          ListTile(
            dense: true,
            leading: const Icon(Icons.reply),
            title: Text(
              _label(_history[_replyTo]?.data() ?? {}, 'text'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              onPressed: () => setState(() {
                _replyTo = null;
                _nonce = null;
              }),
              icon: const Icon(Icons.close),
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
                  IconButton.filled(
                    tooltip: s.attachFiles,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _busy || _recording || _recordBusy
                        ? null
                        : _pick,
                    icon: const Icon(Icons.add),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _composer,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      focusNode: _inputFocus,
                      onTapOutside: (_) => _releaseInput(),
                      enabled: !_busy && !_recording,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 5000,
                      onChanged: (_) => setState(() {
                        if (_failedSend) _clearSend();
                        _nonce = null;
                      }),
                      decoration: InputDecoration(
                        hintText: _recording ? s.voiceMessage : s.typeMessage,
                        counterText: '',
                      ),
                    ),
                  ),
                  if (_files.isEmpty &&
                      (_recording || _composer.text.trim().isEmpty))
                    IconButton.filled(
                      tooltip: _recording ? s.cancelRecording : s.voiceMessage,
                      style: IconButton.styleFrom(
                        backgroundColor: _recording
                            ? Colors.red.shade700
                            : const Color(0xff11334d),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _busy || _recordBusy
                          ? null
                          : () => _record(cancel: _recording),
                      icon: Icon(_recording ? Icons.close : Icons.mic),
                    ),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.action,
                      foregroundColor: Colors.white,
                    ),
                    tooltip: s.send,
                    onPressed: _busy || _recordBusy
                        ? null
                        : () => _recording ? _record() : _send(),
                    icon: const Icon(Icons.send),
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
      if (_id != null &&
          row.isNotEmpty &&
          (thread['blockedBy'] as List?)?.isNotEmpty != true)
        IconButton(
          tooltip: s.call,
          icon: const Icon(Icons.call),
          onPressed: _callPeer,
        ),
      if (_id != null && row.isNotEmpty)
        IconButton(
          tooltip: s.serviceChatReport,
          icon: const Icon(Icons.flag_outlined),
          onPressed: () => _action('report'),
        ),
      if (_id != null && row.isNotEmpty)
        PopupMenuButton<String>(
          onSelected: _action,
          itemBuilder: (_) => [
            if (row['isProvider'] == true && row['archived'] != true)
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
          ],
        ),
    ];
    void openPeer() {
      final peer = _label(row, 'peerId');
      if (peer.isEmpty) return;
      if (row['isProvider'] == true) {
        ChatProfileNavigationService.openServicePeer(
          context,
          peer,
          _label(row, 'peerRole'),
        );
      } else {
        _openProvider(context, peer);
      }
    }

    final header = ListTile(
      onTap: row.isEmpty ? null : openPeer,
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
        style: TextStyle(
          color: widget.embedded
              ? Theme.of(context).colorScheme.onSurface
              : Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
      subtitle: Text(
        switch (row['peerRole']) {
          'worker' => s.worker,
          'employer' => s.employer,
          'service_provider' => s.serviceProviderRole,
          _ =>
            row['isProvider'] == true
                ? s.serviceChatLabel
                : s.serviceProviderRole,
        },
        style: TextStyle(
          color: widget.embedded
              ? Theme.of(context).colorScheme.onSurface
              : Colors.white70,
        ),
      ),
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
              onTap: openPeer,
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
        bottom: _service(row).isEmpty && (widget.serviceName ?? '').isEmpty
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(30),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Center(
                    child: Text(
                      _service(row).isNotEmpty
                          ? _service(row)
                          : widget.serviceName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ),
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
