import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../theme/app_theme.dart';

class LessonAudioPlayer extends StatefulWidget {
  const LessonAudioPlayer({
    super.key,
    required this.assetPath,
    this.createPlayer,
  });

  @visibleForTesting
  final AudioPlayer Function()? createPlayer;

  final String assetPath;

  @override
  State<LessonAudioPlayer> createState() => _LessonAudioPlayerState();
}

class _LessonAudioPlayerState extends State<LessonAudioPlayer> {
  late final AudioPlayer _player;
  late final Stream<Duration> _positions;
  late final StreamSubscription<ProcessingState> _playback;
  Duration? _preview;
  int _generation = 0;
  bool _ready = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _player = widget.createPlayer?.call() ?? AudioPlayer();
    // One stable subscription for the lifetime of the control. The short
    // recordings otherwise produce about 800 slider rebuilds each.
    _positions = _player.createPositionStream(
      minPeriod: const Duration(milliseconds: 100),
    );
    _playback = _player.processingStateStream.listen((state) {
      // just_audio leaves playing true after completion, including its timer.
      if (state == ProcessingState.completed && _player.playing) {
        unawaited(_player.pause());
      }
    });
    _load();
  }

  @override
  void didUpdateWidget(covariant LessonAudioPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assetPath != widget.assetPath) _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    _ready = false;
    _failed = false;
    _preview = null;
    try {
      if (_player.playing) await _player.pause();
      if (!mounted || generation != _generation) return;
      await _player.setAsset(widget.assetPath);
      if (mounted && generation == _generation) setState(() => _ready = true);
    } catch (_) {
      if (mounted && generation == _generation) setState(() => _failed = true);
    }
  }

  Future<void> _toggle() async {
    if (_failed) {
      final loading = _load();
      setState(() {});
      await loading;
    } else if (_player.playing) {
      await _player.pause();
    } else {
      final generation = _generation;
      if (_player.processingState == ProcessingState.completed) {
        await _player.seek(Duration.zero);
      }
      if (mounted && generation == _generation) await _player.play();
    }
  }

  @override
  void dispose() {
    unawaited(_playback.cancel());
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceVariant(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context)),
      ),
      child: Row(
        children: <Widget>[
          StreamBuilder<bool>(
            stream: _player.playingStream,
            initialData: false,
            builder: (BuildContext context, AsyncSnapshot<bool> snapshot) {
              final bool playing = snapshot.data ?? false;
              return IconButton(
                onPressed: _ready || _failed ? _toggle : null,
                tooltip: _failed
                    ? 'Reprobar'
                    : playing
                    ? 'Pausa'
                    : 'Ascoltar',
                icon: Icon(
                  _failed
                      ? Icons.refresh_rounded
                      : playing
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                ),
              );
            },
          ),
          Expanded(
            child: StreamBuilder<Duration?>(
              stream: _player.durationStream,
              builder:
                  (
                    BuildContext context,
                    AsyncSnapshot<Duration?> durationSnapshot,
                  ) {
                    final Duration total =
                        durationSnapshot.data ?? Duration.zero;
                    return StreamBuilder<Duration>(
                      stream: _positions,
                      initialData: Duration.zero,
                      builder:
                          (
                            BuildContext context,
                            AsyncSnapshot<Duration> positionSnapshot,
                          ) {
                            final Duration position =
                                _preview ??
                                positionSnapshot.data ??
                                Duration.zero;
                            final double max = total.inMilliseconds > 0
                                ? total.inMilliseconds.toDouble()
                                : 1;
                            final double value = position.inMilliseconds
                                .clamp(0, max.toInt())
                                .toDouble();
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 6,
                                    activeTrackColor: dark
                                        ? const Color(0xFF68B5FF)
                                        : AppTheme.primaryLight,
                                    inactiveTrackColor: dark
                                        ? Colors.white.withValues(alpha: 0.10)
                                        : AppTheme.primary.withValues(
                                            alpha: 0.12,
                                          ),
                                    thumbColor: dark
                                        ? const Color(0xFF8FD0FF)
                                        : AppTheme.primary,
                                    overlayColor: dark
                                        ? const Color(
                                            0xFF8FD0FF,
                                          ).withValues(alpha: 0.18)
                                        : AppTheme.primary.withValues(
                                            alpha: 0.16,
                                          ),
                                    thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 12,
                                    ),
                                    overlayShape: const RoundSliderOverlayShape(
                                      overlayRadius: 22,
                                    ),
                                  ),
                                  child: Slider(
                                    value: value,
                                    max: max,
                                    onChanged: !_ready || total == Duration.zero
                                        ? null
                                        : (value) => setState(() {
                                            _preview = Duration(
                                              milliseconds: value.round(),
                                            );
                                          }),
                                    // Preview the thumb locally; seek once on release.
                                    onChangeEnd: (value) {
                                      if (!_ready) return;
                                      setState(() => _preview = null);
                                      unawaited(
                                        _player.seek(
                                          Duration(milliseconds: value.round()),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: Text(
                                    '${_format(position)} / ${_format(total)}',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            );
                          },
                    );
                  },
            ),
          ),
        ],
      ),
    );
  }

  String _format(Duration duration) {
    final int minutes = duration.inMinutes;
    final int seconds = duration.inSeconds.remainder(60);
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}
