import '../l10n/mobile_strings.dart';
import 'package:flutter/material.dart';

import '../services/ask_stroyka_service.dart';

Future<AiFindJobIntent?> showAskStroyka(BuildContext context,
        {AiIntentInterpreter? interpreter}) =>
    showModalBottomSheet<AiFindJobIntent>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AskStroykaSheet(
        session: AiAssistantSession(
            interpreter: interpreter ?? FirebaseAiIntentInterpreter()),
      ),
    );

class AskStroykaSheet extends StatefulWidget {
  const AskStroykaSheet({super.key, required this.session});
  final AiAssistantSession session;

  @override
  State<AskStroykaSheet> createState() => _AskStroykaSheetState();
}

class _AskStroykaSheetState extends State<AskStroykaSheet> {
  final controller = TextEditingController();
  AiAssistantTurn? turn;
  String? error;
  bool loading = false;

  @override
  void dispose() {
    widget.session.clear();
    controller.dispose();
    super.dispose();
  }

  Future<void> _send([String? selected]) async {
    final message = (selected ?? controller.text).trim();
    if (message.isEmpty || loading) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final next = await widget.session.send(message);
      if (!mounted) return;
      setState(() {
        turn = next;
        controller.clear();
      });
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Ask STROYKA is temporarily unavailable. '
            'You can still use job filters.');
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final intent = turn?.intent;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 12, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  Expanded(
                      child: Text(mobileStrings(context).askStroyka,
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w700))),
                  IconButton(
                      tooltip: mobileStrings(context).close,
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close)),
                ]),
                Text(mobileStrings(context).askPrivacy),
                const SizedBox(height: 12),
                if (turn == null) Text(mobileStrings(context).askIntro),
                if (turn?.question != null)
                  Text(turn!.question!,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                if (turn?.tradeChoices.isNotEmpty == true) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final role in turn!.tradeChoices)
                      ActionChip(
                          label: Text(role.canonical),
                          onPressed: () => _send(role.canonical)),
                  ]),
                ],
                if (intent != null) ...[
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    Chip(label: Text(intent.trade.canonical)),
                    Chip(label: Text(intent.location)),
                    if (intent.availableFrom != null)
                      Chip(
                          label: Text('From ${intent.availableFrom!.day}/'
                              '${intent.availableFrom!.month}')),
                  ]),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(context, intent),
                    icon: const Icon(Icons.search),
                    label: Text(mobileStrings(context).findJobs),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ],
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                      child: TextField(
                    controller: controller,
                    maxLength: 500,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: mobileStrings(context).searchExample,
                      border: const OutlineInputBorder(),
                      counterText: '',
                    ),
                  )),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: mobileStrings(context).sendRequest,
                    onPressed: loading ? null : _send,
                    icon: loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.arrow_upward),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
