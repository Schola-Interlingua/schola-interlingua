import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

class OptionAudioService {
  OptionAudioService._(this._createPlayer);

  @visibleForTesting
  OptionAudioService.forTesting(AudioPlayer Function() createPlayer)
    : this._(createPlayer);

  static final OptionAudioService instance = OptionAudioService._(
    AudioPlayer.new,
  );

  static const String _audioBasePath = 'assets/audios/interlingua';
  static const _idleDelay = Duration(seconds: 15);

  final AudioPlayer Function() _createPlayer;
  AudioPlayer? _player;
  String? _currentAsset;
  Future<Duration?>? _loading;
  Timer? _idleTimer;
  int _requestId = 0;

  static const _replacements = <String, String>{
    'á': 'a',
    'à': 'a',
    'ä': 'a',
    'â': 'a',
    'ã': 'a',
    'é': 'e',
    'è': 'e',
    'ë': 'e',
    'ê': 'e',
    'í': 'i',
    'ì': 'i',
    'ï': 'i',
    'î': 'i',
    'ó': 'o',
    'ò': 'o',
    'ö': 'o',
    'ô': 'o',
    'õ': 'o',
    'ú': 'u',
    'ù': 'u',
    'ü': 'u',
    'û': 'u',
    'ñ': 'n',
    'ç': 'c',
  };
  static final _accents = RegExp('[${_replacements.keys.join()}]');
  static final _separators = RegExp(r'[^a-z0-9]+');
  static final _edges = RegExp(r'^_|_$');

  static String normalizeOptionText(String text) {
    final lower = text.trim().toLowerCase();
    // Most dictionary keys are already plain ASCII words.
    if (!_separators.hasMatch(lower)) return lower;
    final folded = lower.replaceAllMapped(
      _accents,
      (match) => _replacements[match[0]]!,
    );
    return folded.replaceAll(_separators, '_').replaceAll(_edges, '');
  }

  static String? assetPathForOption(String optionText) {
    final String normalized = normalizeOptionText(optionText);
    if (normalized.isEmpty) return null;
    return '$_audioBasePath/$normalized.wav';
  }

  Future<void> playOptionAudio(String optionText) async {
    final String? assetPath = assetPathForOption(optionText);
    if (assetPath == null) return;

    final requestId = ++_requestId;
    _idleTimer?.cancel();
    try {
      final player = _player ??= _createPlayer();
      // stop() tears down the native decoder. Keep it for the next answer.
      if (player.playing) {
        await player.pause();
        if (requestId != _requestId) return;
      }
      if (assetPath != _currentAsset) {
        _currentAsset = assetPath;
        _loading = player.setAsset(assetPath, initialPosition: Duration.zero);
      }
      final loading = _loading;
      if (loading != null) {
        // Repeated taps during a load share the same work. Only the latest
        // request may start playback or schedule disposal.
        await loading;
        if (requestId != _requestId) return;
        _loading = null;
      } else {
        await player.seek(Duration.zero);
        if (requestId != _requestId) return;
      }
      await player.play();
      if (requestId != _requestId) return;
      _idleTimer = Timer(_idleDelay, _release);
    } catch (error) {
      if (requestId != _requestId) return;
      _release();
      debugPrint('OptionAudioService: failed to play $assetPath: $error');
    }
  }

  void _release() {
    final player = _player;
    _player = null;
    _currentAsset = null;
    _loading = null;
    _idleTimer = null;
    unawaited(
      player?.dispose().catchError((Object error) {
        debugPrint('OptionAudioService: failed to release player: $error');
      }),
    );
  }
}
