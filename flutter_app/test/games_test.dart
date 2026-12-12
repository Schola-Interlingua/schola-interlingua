import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schola_interlingua_flutter/src/app.dart';
import 'package:schola_interlingua_flutter/src/app_state.dart';
import 'package:schola_interlingua_flutter/src/data/language_labels.dart';
import 'package:schola_interlingua_flutter/src/models/game_word.dart';
import 'package:schola_interlingua_flutter/src/routing/app_router.dart';
import 'package:schola_interlingua_flutter/src/screens/games_screen.dart';
import 'package:schola_interlingua_flutter/src/screens/memory_screen.dart';
import 'package:schola_interlingua_flutter/src/widgets/game_result.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final controller = AppController();
  setUpAll(controller.loadVocab);

  test('all translation languages have distinct, playable cards', () {
    expect(languageLabels, hasLength(13));
    for (final language in languageLabels.keys) {
      final words = GameWord.fromVocabulary(controller.allVocabItems, language);
      expect(words.length, greaterThanOrEqualTo(16), reason: language);
      final labels = <String>{};
      for (final word in words) {
        expect(labels.add(word.term), isTrue);
        expect(labels.add(word.meaning.toLowerCase()), isTrue);
        expect(word.term, matches(RegExp(r'^[a-z]{3,9}$')));
        expect(word.meaning.trim(), isNotEmpty);
      }
    }
    expect(GameWord.fromVocabulary(controller.allVocabItems, 'xx'), isEmpty);
  });

  Finder key(String id) => find.byKey(ValueKey(id));
  Finder card(int i) => key('memory-card-$i');
  Future<void> tap(WidgetTester t, Finder target) async {
    await t.ensureVisible(target);
    await t.pump();
    await t.tap(target);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  Future<void> open(WidgetTester t, String path) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    controller.setSelectedLanguage('es');
    AppRouter.router.go(path);
    await t.pumpWidget(ScholaInterlinguaApp(controller: controller));
    await t.pumpAndSettle();
  }

  testWidgets('Jocos opens the library and all games return to it', (t) async {
    await open(t, '/course');
    await tap(t, find.text('Jocos'));
    for (final game in CourseGame.values) {
      expect(find.byType(GamesScreen), findsOneWidget);
      await tap(t, key('game-${game.slug}'));
      expect(find.byType(GameScreen), findsOneWidget);
      expect(find.text(game.title), findsOneWidget);
      await tap(t, find.byTooltip('Retornar a Jocos'));
    }
    AppRouter.router.go('/jocos/wordsearch');
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Retornar a Jocos'));
    expect(find.byType(GamesScreen), findsOneWidget);
  });

  testWidgets('Memotest handles misses, locks, matches and a complete replay', (
    t,
  ) async {
    await open(t, '/jocos/memotest');
    expect(card(11), findsOneWidget);
    await tap(t, key('memory-size-4'));
    expect(card(7), findsOneWidget);
    expect(card(8), findsNothing);
    await tap(t, key('memory-hint'));
    final words = t.widget<MemoryScreen>(find.byType(MemoryScreen)).words;
    final pairs = <String, List<int>>{};
    for (var i = 0; i < 8; i++) {
      final texts = t.widgetList<Text>(
        find.descendant(of: card(i), matching: find.byType(Text)),
      );
      final value = texts.last.data!;
      final term = words
          .singleWhere((w) => w.term == value || w.meaning == value)
          .term;
      (pairs[term] ??= []).add(i);
    }
    expect(pairs, hasLength(4));
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    expect(find.text(pairs.keys.first), findsNothing);
    final a = pairs.values.first.first;
    await tap(t, card(a));
    await tap(t, card(a));
    expect(find.text('Tentativas: 0'), findsOneWidget);
    await tap(t, card(pairs.values.last.first));
    expect(find.text('Iste cartas non face un par.'), findsOneWidget);
    await tap(t, card(pairs.values.first.last));
    expect(find.text('Tentativas: 1'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1300));
    await t.pumpAndSettle();
    for (final pair in pairs.values) {
      await tap(t, card(pair.first));
      await tap(t, card(pair.last));
    }
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    final result = t.widget<GameResult>(find.byType(GameResult));
    expect(result.score, 4);
    expect(result.caption, contains('5 tentativas con adjuta'));
    await tap(t, key('game-replay'));
    expect(find.text('Tentativas: 0'), findsOneWidget);
    expect(card(7), findsOneWidget);
    expect(card(8), findsNothing);
  });

  testWidgets(
    'resets and route changes cancel pending reveals and preserve the selected language',
    (t) async {
      await open(t, '/jocos/memotest');
      await tap(t, key('memory-hint'));
      await tap(t, key('memory-size-8'));
      expect(card(15), findsOneWidget);
      await tap(t, card(0));
      await tap(t, key('memory-reset'));
      expect(find.text('Tentativas: 0'), findsOneWidget);
      await tap(t, key('memory-hint'));
      controller.setSelectedLanguage('de');
      await t.pumpAndSettle();
      expect(find.textContaining('Deutsch'), findsOneWidget);
      expect(find.text('Memorisa le cartas!'), findsNothing);
      await tap(t, key('memory-hint'));
      await tap(t, find.byTooltip('Retornar a Jocos'));
      await t.pump(const Duration(seconds: 4));
      expect(t.takeException(), isNull);
    },
  );
}
