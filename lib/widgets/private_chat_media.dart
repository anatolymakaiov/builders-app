import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';

import '../l10n/mobile_strings.dart';

// Native record streams PCM. Wrap the exact samples in a standard mono WAV container.
Uint8List voiceWave(Uint8List pcm) {
  final b = Uint8List(44 + pcm.length);
  final data = ByteData.sublistView(b);
  void tag(int offset, String text) => b.setAll(offset, text.codeUnits);
  void word(int offset, int n) => data.setUint32(offset, n, Endian.little);
  void half(int offset, int n) => data.setUint16(offset, n, Endian.little);
  tag(0, 'RIFF');
  word(4, 36 + pcm.length);
  tag(8, 'WAVEfmt ');
  word(16, 16);
  half(20, 1);
  half(22, 1);
  word(24, 24000);
  word(28, 48000);
  half(32, 2);
  half(34, 16);
  tag(36, 'data');
  word(40, pcm.length);
  b.setAll(44, pcm);
  return b;
}

typedef PrivatePhoto = Future<Uint8List> Function(bool retry);

class ChatPhotoViewer extends StatefulWidget {
  const ChatPhotoViewer({
    super.key,
    required this.photos,
    required this.start,
    required this.save,
    this.forward,
  });
  final List<PrivatePhoto> photos;
  final int start;
  final void Function(int) save;
  final void Function(int)? forward;
  @override
  State<ChatPhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<ChatPhotoViewer> {
  late final _page = PageController(initialPage: widget.start);
  late int current = widget.start;
  final _reads = <int, Future<Uint8List>>{};
  final _transform = <int, TransformationController>{};
  bool zoom = false;
  @override
  void dispose() {
    _page.dispose();
    for (final c in _transform.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: BackButton(onPressed: () => Navigator.pop(context)),
        title: Text(
          '${current + 1} / ${widget.photos.length}',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onSelected: (op) {
              if (op == 'save') {
                widget.save(current);
              } else {
                Navigator.pop(context);
                widget.forward?.call(current);
              }
            },
            itemBuilder: (_) => [
              if (widget.forward != null)
                PopupMenuItem(value: 'forward', child: Text(s.forward)),
              PopupMenuItem(value: 'save', child: Text(s.save)),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: PageView.builder(
          controller: _page,
          itemCount: widget.photos.length,
          physics: zoom ? const NeverScrollableScrollPhysics() : null,
          onPageChanged: (i) => setState(() {
            current = i;
            zoom = false;
            _reads.removeWhere((k, _) => (k - i).abs() > 1);
          }),
          itemBuilder: (ctx, i) {
            final control = _transform.putIfAbsent(
              i,
              TransformationController.new,
            );
            Widget retry() => TextButton(
              onPressed: () => setState(() {
                _reads[i] = widget.photos[i](true);
              }),
              child: Text(s.retry, style: const TextStyle(color: Colors.white)),
            );
            return FutureBuilder<Uint8List>(
              future: _reads.putIfAbsent(i, () => widget.photos[i](false)),
              builder: (_, state) => state.hasError
                  ? Center(child: retry())
                  : !state.hasData
                  ? const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    )
                  : InteractiveViewer(
                      transformationController: control,
                      maxScale: 6,
                      onInteractionEnd: (_) {
                        final scaled = control.value.getMaxScaleOnAxis() > 1.01;
                        if (mounted && current == i && scaled != zoom)
                          setState(() => zoom = scaled);
                      },
                      child: Center(
                        child: Image.memory(
                          state.data!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => retry(),
                        ),
                      ),
                    ),
            );
          },
        ),
      ),
    );
  }
}

class PrivateVoiceMessage extends StatefulWidget {
  const PrivateVoiceMessage({super.key, required this.read});
  final PrivatePhoto read;
  @override
  State<PrivateVoiceMessage> createState() => _VoiceState();
}

class _VoiceState extends State<PrivateVoiceMessage> {
  AudioPlayer? _player;
  bool _playing = false, _busy = false, _retry = false;
  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    final s = mobileStrings(context);
    setState(() => _busy = true);
    try {
      if (_playing) {
        await _player!.stop();
      } else {
        final bytes = await widget.read(_retry);
        if (!mounted) return;
        if (_player == null) {
          _player = AudioPlayer();
          _player!.onPlayerComplete.listen((_) {
            if (mounted) setState(() => _playing = false);
          });
        }
        await _player!.play(BytesSource(bytes, mimeType: 'audio/wav'));
      }
      if (mounted)
        setState(() {
          _playing = !_playing;
          _retry = false;
        });
    } catch (_) {
      if (mounted) {
        setState(() => _retry = true);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.recordingInvalid)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: _busy ? null : _toggle,
    icon: Icon(_playing ? Icons.stop_circle : Icons.play_circle_fill),
    label: Text(mobileStrings(context).voiceMessage),
  );
}
