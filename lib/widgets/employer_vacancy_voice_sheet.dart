import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import '../l10n/mobile_strings.dart';
import '../services/ask_stroyka_voice.dart';
import '../services/employer_vacancy_voice.dart';
import '../services/native_voice_capture.dart';

enum _Step {
  idle,
  preparing,
  recording,
  stopping,
  transcribing,
  extracting,
  failed
}

class EmployerVacancyVoiceSheet extends StatefulWidget {
  const EmployerVacancyVoiceSheet({
    super.key,
    required this.draftId,
    required this.isCorrection,
    required this.payContext,
    this.employerUid,
    this.capture,
    this.service,
  });

  final String draftId;
  final bool isCorrection;
  final String? payContext;
  final String? employerUid;
  final VoiceCaptureService? capture;
  final VacancyVoiceService? service;

  @override
  State<EmployerVacancyVoiceSheet> createState() =>
      _EmployerVacancyVoiceSheetState();
}

class _EmployerVacancyVoiceSheetState extends State<EmployerVacancyVoiceSheet>
    with WidgetsBindingObserver {
  late final _capture = widget.capture ?? NativeVoiceCaptureService();
  late final _service = widget.service ??
      FirebaseVacancyVoiceService(employerUid: widget.employerUid!);
  final _clock = Stopwatch();
  _Step _step = _Step.idle;
  String? _problem;
  VacancyTranscript? _transcript;
  String? _audioId;
  Timer? _ticker;
  Timer? _cutoff;
  Future<void>? _captureWork;
  bool _initialized = false;
  bool _closing = false;
  bool get _usable => mounted && !_closing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _step == _Step.recording) {
      _close();
    }
  }

  void _set(_Step step, [String? problem]) {
    if (_usable) {
      setState(() {
        _step = step;
        _problem = problem;
      });
    }
  }

  void _start() {
    if (!_usable || (_step != _Step.idle && _step != _Step.failed)) return;
    _transcript = null;
    _audioId = null;
    _set(_Step.preparing);
    _initialized = true;
    _captureWork = _startCapture();
  }

  Future<void> _startCapture() async {
    try {
      final permission = await _capture.permission(request: true);
      if (!_usable) return;
      if (permission != VoicePermission.granted) {
        _set(_Step.failed, 'permission');
        return;
      }
      await _capture.start();
      if (!_usable) return;
      _clock
        ..reset()
        ..start();
      _set(_Step.recording);
      _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (_usable) setState(() {});
      });
      // Leave a small margin for native recorder scheduling and MP4 timestamps.
      _cutoff =
          Timer(vacancyVoiceLimit - const Duration(milliseconds: 250), _stop);
    } catch (_) {
      _set(_Step.failed, 'recording');
    }
  }

  void _stopTimers() {
    _ticker?.cancel();
    _cutoff?.cancel();
    _clock.stop();
  }

  void _stop() {
    if (!_usable || _step != _Step.recording) return;
    _stopTimers();
    _set(_Step.stopping);
    _captureWork = _finishCapture();
  }

  Future<void> _finishCapture() async {
    VoiceClip? clip;
    try {
      clip = await _capture.stop();
    } catch (_) {
      _set(_Step.failed, 'recording');
      return;
    }
    if (!_usable) return;
    if ((clip?.duration ?? _clock.elapsed) < vacancyVoiceMinimum) {
      _set(_Step.failed, 'short');
    } else if (clip == null ||
        clip.bytes.length < 128 ||
        clip.bytes.length > vacancyVoiceMaxBytes ||
        clip.duration > vacancyVoiceLimit ||
        clip.duration < vacancyVoiceMinimum) {
      _set(_Step.failed, 'recording');
    } else {
      unawaited(_transcribe(clip));
    }
  }

  String _failure(Object error, String fallback) {
    if (error is VacancyVoiceAccountChanged) return 'account';
    if (error is FirebaseFunctionsException) {
      final details = error.details;
      if (details is Map && details['reason'] is String) {
        return details['reason'] as String;
      }
      if (error.code == 'unavailable' || error.code == 'deadline-exceeded') {
        return 'connection';
      }
      if (error.code == 'resource-exhausted') return 'limit';
      if (error.code == 'permission-denied' ||
          error.code == 'unauthenticated') {
        return 'account';
      }
    }
    return fallback;
  }

  Future<void> _transcribe(VoiceClip clip) async {
    _set(_Step.transcribing);
    try {
      final audioId = vacancyVoiceId();
      final text = await _service.transcribe(widget.draftId, audioId, clip);
      if (!_usable) return;
      if (text.text.trim().isEmpty) {
        _set(_Step.failed, 'empty');
        return;
      }
      _audioId = audioId;
      _transcript = text;
      await _extract();
    } catch (error) {
      _set(_Step.failed, _failure(error, 'transcribe'));
    }
  }

  Future<void> _extract() async {
    final audioId = _audioId;
    final text = _transcript;
    if (!_usable ||
        audioId == null ||
        text == null ||
        _step == _Step.extracting) {
      return;
    }
    _set(_Step.extracting);
    try {
      final patch = await _service.extract(
          widget.draftId, audioId, text, widget.payContext);
      if (!mounted || _closing) return;
      _transcript = null;
      _audioId = null;
      _closing = true;
      Navigator.of(context).pop(patch);
    } catch (error) {
      final reason = _failure(error, 'extract');
      if (reason != 'extract' && reason != 'connection') _transcript = null;
      _set(_Step.failed, reason);
    }
  }

  void _close() {
    if (!_usable) return;
    _closing = true;
    _transcript = null;
    _stopTimers();
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _closing = true;
    _transcript = null;
    _stopTimers();
    if (_initialized) {
      final work = _captureWork;
      final capture = _capture;
      unawaited(() async {
        try {
          await work;
          await capture.dispose();
        } catch (_) {
          // Do not log recording paths or content.
        }
      }());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = mobileStrings(context);
    String time(Duration duration) =>
        '${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}';
    final busy = switch (_step) {
      _Step.preparing ||
      _Step.stopping ||
      _Step.transcribing ||
      _Step.extracting =>
        true,
      _ => false,
    };
    final message = switch (_problem) {
      'permission' => strings.vacancyAiMicDenied,
      'short' => strings.vacancyAiTooShort,
      'recording' => strings.vacancyAiInvalidRecording,
      'empty' => strings.vacancyAiNoSpeech,
      'connection' => strings.vacancyAiConnection,
      'limit' => strings.vacancyAiLimit,
      'account' || 'disabled' => strings.vacancyAiUnavailable,
      'transcribe' => strings.vacancyAiTranscriptionFailed,
      'extract' => strings.vacancyAiExtractionFailed,
      _ => switch (_step) {
          _Step.recording => strings.vacancyAiRecording,
          _Step.transcribing => strings.vacancyAiTranscribing,
          _Step.preparing ||
          _Step.stopping ||
          _Step.extracting =>
            strings.vacancyAiProcessing,
          _ => strings.vacancyAiPrompt,
        },
    };
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
                widget.isCorrection
                    ? strings.vacancyAiAdd
                    : strings.vacancyAiFill,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Semantics(liveRegion: true, child: Text(message)),
            const SizedBox(height: 8),
            Text(strings.vacancyAiRecordingLimit(time(vacancyVoiceLimit))),
            if (_step == _Step.recording)
              Text('${time(_clock.elapsed)} / ${time(vacancyVoiceLimit)}'),
            if (busy)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: LinearProgressIndicator(),
              ),
            if (!busy) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _step == _Step.recording
                    ? _stop
                    : _transcript != null
                        ? _extract
                        : _start,
                icon: Icon(
                    _step == _Step.recording ? Icons.stop : Icons.mic_none),
                label: Text(_step == _Step.recording
                    ? strings.vacancyAiStop
                    : _transcript != null
                        ? strings.vacancyAiRetry
                        : strings.vacancyAiStart),
              ),
            ],
            TextButton(onPressed: _close, child: Text(strings.vacancyAiCancel)),
          ],
        ),
      ),
    );
  }
}
