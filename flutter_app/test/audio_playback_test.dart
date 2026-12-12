import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:schola_interlingua_flutter/src/services/option_audio_service.dart';
import 'package:schola_interlingua_flutter/src/widgets/lesson_audio_player.dart';

class _Player extends Fake implements AudioPlayer {
  final loads = <String>[];
  final seeks = <Duration?>[];
  final pending = <String, Completer<Duration?>>{};
  final state = StreamController<ProcessingState>.broadcast();
  int plays = 0;
  bool disposed = false;
  Duration? minPeriod;
  int subscriptions = 0;

  @override
  bool playing = false;

  @override
  ProcessingState processingState = ProcessingState.ready;

  @override
  Stream<ProcessingState> get processingStateStream => state.stream;

  @override
  final Stream<bool> playingStream = const Stream.empty();

  @override
  final Stream<Duration?> durationStream = Stream.value(
    const Duration(seconds: 30),
  ).asBroadcastStream();

  @override
  Stream<Duration> createPositionStream({
    int steps = 800,
    Duration minPeriod = const Duration(milliseconds: 200),
    Duration maxPeriod = const Duration(milliseconds: 200),
  }) {
    subscriptions++;
    this.minPeriod = minPeriod;
    return const Stream.empty();
  }

  @override
  Future<Duration?> setAsset(
    String assetPath, {
    String? package,
    bool preload = true,
    Duration? initialPosition,
    dynamic tag,
  }) {
    loads.add(assetPath);
    return pending[assetPath]?.future ??
        Future.value(const Duration(seconds: 30));
  }

  @override
  Future<void> pause() async {
    playing = false;
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    seeks.add(position);
  }

  @override
  Future<void> play() async {
    plays++;
    playing = true;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await state.close();
  }
}

void main() {
  testWidgets(
    'rapid repetitions reuse one WAV and release it after the last playback',
    (tester) async {
      final players = <_Player>[];
      final service = OptionAudioService.forTesting(() {
        final player = _Player();
        players.add(player);
        return player;
      });
      await service.playOptionAudio('?!');
      expect(players, isEmpty);
      await service.playOptionAudio('Bon die!');
      await tester.pump(const Duration(seconds: 10));
      await service.playOptionAudio('bon die');
      await tester.pump(const Duration(seconds: 10));
      expect(players.single.disposed, isFalse);
      expect(players.single.loads, ['assets/audios/interlingua/bon_die.wav']);
      expect(players.single.seeks, [Duration.zero]);
      expect(players.single.plays, 2);
      await tester.pump(const Duration(seconds: 6));
      expect(players.single.disposed, isTrue);
      await service.playOptionAudio('bon die');
      expect(players, hasLength(2));
      expect(players.last.loads, players.first.loads);
      await tester.pump(const Duration(seconds: 16));
    },
  );

  testWidgets(
    'a single pending load is shared and stale results never start playback',
    (tester) async {
      final player = _Player();
      final first = Completer<Duration?>();
      player.pending['assets/audios/interlingua/uno.wav'] = first;
      final service = OptionAudioService.forTesting(() => player);
      final slow = service.playOptionAudio('uno');
      final duplicate = service.playOptionAudio('UNO');
      expect(player.loads, hasLength(1));
      await service.playOptionAudio('duo');
      first.complete(const Duration(seconds: 1));
      await Future.wait([slow, duplicate]);
      expect(player.plays, 1);
      expect(player.loads.last, endsWith('/duo.wav'));
      expect(player.seeks, isEmpty);
      await tester.pump(const Duration(seconds: 16));
      expect(player.disposed, isTrue);
    },
  );

  testWidgets('lesson slider previews locally and commits one seek per drag', (
    tester,
  ) async {
    final player = _Player();
    Widget buildLesson(String asset) => MaterialApp(
      home: Scaffold(
        body: LessonAudioPlayer(assetPath: asset, createPlayer: () => player),
      ),
    );
    await tester.pumpWidget(buildLesson('first.mp3'));
    await tester.pumpAndSettle();
    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(player.minPeriod, const Duration(milliseconds: 100));
    for (var value = 1; value <= 10; value++) {
      slider.onChanged!(value * 1000.0);
      await tester.pump();
    }
    expect(find.text('0:10 / 0:30'), findsOneWidget);
    expect(player.seeks, isEmpty);
    slider.onChangeEnd!(10000);
    await tester.pump();
    expect(player.seeks, [const Duration(seconds: 10)]);
    expect(player.loads, ['first.mp3']);
    await tester.pumpWidget(buildLesson('next.mp3'));
    await tester.pumpAndSettle();
    expect(player.loads, ['first.mp3', 'next.mp3']);
    expect(player.subscriptions, 1);
    player.playing = true;
    player.processingState = ProcessingState.completed;
    player.state.add(ProcessingState.completed);
    await tester.pump();
    expect(player.playing, isFalse);
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump();
    expect(player.seeks.last, Duration.zero);
    expect(player.plays, 1);
    await tester.pumpWidget(const SizedBox());
    expect(player.disposed, isTrue);
  });
}
