import '../l10n/mobile_strings.dart';
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/ask_stroyka_service.dart';
import '../services/ask_stroyka_voice.dart';
import '../services/native_voice_capture.dart';

Future<AiFindJobIntent?> showAskStroykaVoice(BuildContext context) =>
    showModalBottomSheet<AiFindJobIntent>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AskStroykaVoiceSheet(
        controller: AskStroykaVoiceController(
          capture: NativeVoiceCaptureService(),
          transcription: FirebaseSpeechTranscriptionService(),
          session:
              AiAssistantSession(interpreter: FirebaseAiIntentInterpreter()),
        ),
        ownerUid: FirebaseAuth.instance.currentUser?.uid,
        accountUids:
            FirebaseAuth.instance.authStateChanges().map((user) => user?.uid),
      ),
    );

class AskStroykaVoiceSheet extends StatefulWidget {
  const AskStroykaVoiceSheet(
      {super.key, required this.controller, this.ownerUid, this.accountUids});
  final AskStroykaVoiceController controller;
  final String? ownerUid;
  final Stream<String?>? accountUids;

  @override
  State<AskStroykaVoiceSheet> createState() => _AskStroykaVoiceSheetState();
}

class _AskStroykaVoiceSheetState extends State<AskStroykaVoiceSheet>
    with WidgetsBindingObserver {
  StreamSubscription<String?>? _accountSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_refresh);
    widget.controller.checkPermission();
    if (widget.accountUids != null) {
      _accountSubscription = widget.accountUids!.listen((uid) {
        if (uid != widget.ownerUid && mounted) _close();
      });
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _accountSubscription?.cancel();
    widget.controller.removeListener(_refresh);
    widget.controller.dispose();
    super.dispose();
  }

  void _close() => Navigator.pop(context);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) widget.controller.cancelTurn();
  }

  @override
  Widget build(BuildContext context) {
    final voice = widget.controller;
    final intent = voice.turn?.intent;
    final busy = voice.phase == VoicePhase.cancelling ||
        voice.phase == VoicePhase.transcribing ||
        voice.phase == VoicePhase.interpreting;
    final recording = voice.phase == VoicePhase.recording;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 12, 20, MediaQuery.viewInsetsOf(context).bottom + 24),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(
                child: Text(mobileStrings(context).askStroyka,
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w700))),
            IconButton(
                tooltip: mobileStrings(context).closeVoiceSearch,
                onPressed: _close,
                icon: const Icon(Icons.close)),
          ]),
          const SizedBox(height: 8),
          if (voice.turn == null && voice.heard == null)
            Text(mobileStrings(context).voiceIntroLong,
                textAlign: TextAlign.center),
          if (voice.turn?.question != null || voice.prompt != null)
            Text(voice.turn?.question ?? voice.prompt!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          if (voice.heard != null) ...[
            const SizedBox(height: 8),
            Text(mobileStrings(context).heard(voice.heard!),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center),
          ],
          if (intent != null) ...[
            const SizedBox(height: 16),
            Text(mobileStrings(context).labelValue(
                mobileStrings(context).trade, intent.trade.canonical)),
            Text(mobileStrings(context)
                .labelValue(mobileStrings(context).location, intent.location)),
            if (intent.availableFrom != null)
              Text(mobileStrings(context).labelValue(
                  mobileStrings(context).availableFrom,
                  '${intent.availableFrom!.day}/${intent.availableFrom!.month}')),
            const SizedBox(height: 8),
            Text(mobileStrings(context).voiceCorrect),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () {
                final confirmed = voice.confirm();
                if (confirmed != null) Navigator.pop(context, confirmed);
              },
              icon: const Icon(Icons.search),
              label: Text(mobileStrings(context).voiceFindJobs),
            ),
            TextButton(
                onPressed: voice.change,
                child: Text(mobileStrings(context).change)),
          ],
          if (voice.error != null) ...[
            const SizedBox(height: 12),
            Text(
                switch (voice.error!) {
                  "Your session has expired. Sign in again to use voice search." =>
                    mobileStrings(context).voiceSignIn,
                  "Voice search is not available for this account." =>
                    mobileStrings(context).voiceNotAvailable,
                  "That recording could not be processed. Record it again." =>
                    mobileStrings(context).recordingInvalid,
                  "I could not understand that search. Try rephrasing it." =>
                    mobileStrings(context).voiceTryRephrase,
                  "I could not interpret that search. Try rephrasing it." =>
                    mobileStrings(context).voiceTryInterpret,
                  "Voice search limit reached. Try again later." =>
                    mobileStrings(context).voiceLimitLater,
                  "Voice transcription is temporarily unavailable. Try again later." =>
                    mobileStrings(context).transcriptionUnavailable,
                  "Job search interpretation is temporarily unavailable. Try again later." =>
                    mobileStrings(context).interpretationUnavailable,
                  "Voice search could not connect. Try again or use normal job search." =>
                    mobileStrings(context).voiceConnection,
                  "Microphone access is blocked. Enable it in Settings." =>
                    mobileStrings(context).microphoneBlocked,
                  "Allow microphone access to use voice search." =>
                    mobileStrings(context).allowVoiceMicrophone,
                  "Could not start recording. Try again or use normal job search." =>
                    mobileStrings(context).voiceRecordingStartError,
                  "Recording was too short. Hold the microphone and try again." =>
                    mobileStrings(context).recordingTooShort,
                  "I didn't catch that. Hold the button and try again." =>
                    mobileStrings(context).voiceNotUnderstood,
                  final unknown => unknown,
                },
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          if (voice.phase == VoicePhase.error) ...[
            TextButton(
                onPressed: voice.retry,
                child: Text(mobileStrings(context).tryAgain)),
          ],
          if (voice.isClosed && intent == null)
            Text(mobileStrings(context).voiceSessionEnded),
          const SizedBox(height: 18),
          if (busy) const CircularProgressIndicator(),
          if (!busy &&
              intent == null &&
              !voice.isClosed &&
              voice.turnsRemaining > 0) ...[
            Semantics(
              label: recording
                  ? mobileStrings(context).voiceRecording
                  : mobileStrings(context).holdMicrophone,
              button: true,
              child: Listener(
                onPointerDown: (_) => voice.press(),
                onPointerUp: (_) => voice.release(),
                onPointerCancel: (_) => voice.cancelTurn(),
                onPointerMove: (event) {
                  if (event.localPosition.dx < 0 ||
                      event.localPosition.dx > 88 ||
                      event.localPosition.dy < 0 ||
                      event.localPosition.dy > 88) {
                    voice.cancelTurn();
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: recording
                          ? Colors.red
                          : Theme.of(context).colorScheme.primary),
                  child: const Icon(Icons.mic, color: Colors.white, size: 38),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(recording
                ? mobileStrings(context).recordingRelease
                : mobileStrings(context).holdToTalk),
            if (recording)
              TextButton(
                  onPressed: voice.cancelTurn,
                  child: Text(mobileStrings(context).cancelRecording)),
          ],
          if (voice.turnsRemaining <= 0 && intent == null)
            Text(mobileStrings(context).voiceLimitReached),
          const SizedBox(height: 12),
          Text(mobileStrings(context).voicePrivacy,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12)),
          TextButton(
              onPressed: _close,
              child: Text(mobileStrings(context).normalSearch)),
        ]),
      ),
    );
  }
}
