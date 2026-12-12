import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schola_interlingua_flutter/src/models/game_word.dart';
import 'package:schola_interlingua_flutter/src/screens/anagrams_screen.dart';
import 'package:schola_interlingua_flutter/src/theme/app_theme.dart';
import 'package:schola_interlingua_flutter/src/widgets/game_result.dart';

void main() {
  const words = [
    GameWord(term: 'ovo', meaning: 'egg'),
    GameWord(term: 'anno', meaning: 'year'),
    GameWord(term: 'nocte', meaning: 'night'),
    GameWord(term: 'fenestra', meaning: 'window'),
    GameWord(term: 'primavera', meaning: 'spring'),
  ];
  Finder tile(int i) => find.byKey(Key('anagram-letter-$i'));
  Finder slot(int i) => find.byKey(Key('anagram-slot-$i'));
  Finder textIn(Finder item) =>
      find.descendant(of: item, matching: find.byType(Text));
  String letter(WidgetTester tester, int i) =>
      tester.widget<Text>(textIn(tile(i))).data!;
  bool available(WidgetTester tester, int i) => tester
      .widget<FilledButton>(
        find.descendant(of: tile(i), matching: find.byType(FilledButton)),
      )
      .enabled;
  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Future<void> show(WidgetTester tester, {required bool compact}) async {
    tester.view.physicalSize = compact
        ? const Size(320, 568)
        : const Size(800, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: compact ? AppTheme.dark() : AppTheme.light(),
        home: const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(12),
            child: AnagramsScreen(words: words),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'repeated letters, removal, undo, reset and a hint after a mistake',
    (tester) async {
      await show(tester, compact: true);
      final os = [
        for (var i = 0; i < 3; i++)
          if (letter(tester, i) == 'O') i,
      ];
      expect(os, hasLength(2));
      final v = [0, 1, 2].firstWhere((i) => !os.contains(i));
      await tap(tester, tile(os.first));
      expect(available(tester, os.first), isFalse);
      expect(available(tester, os.last), isTrue);
      await tap(tester, tile(os.last));
      await tap(tester, slot(0));
      expect(available(tester, os.first), isTrue);
      expect(available(tester, os.last), isFalse);
      await tap(tester, find.byKey(const Key('anagram-undo')));
      expect(available(tester, os.last), isTrue);
      await tap(tester, tile(v));
      await tap(tester, find.byKey(const Key('anagram-reset')));
      expect(textIn(slot(0)), findsNothing);

      for (final i in [...os, v]) {
        await tap(tester, tile(i));
      }
      expect(find.text('Revisa le littera numero 2.'), findsOneWidget);
      await tap(tester, find.byKey(const Key('anagram-hint')));
      expect(tester.widget<Text>(textIn(slot(0))).data, 'O');
      expect(tester.widget<Text>(textIn(slot(1))).data, 'V');
      expect(available(tester, os.last), isTrue);
      await tap(tester, tile(os.last));
      expect(find.text('Ben facite!'), findsOneWidget);
      await tap(tester, find.byKey(const Key('anagram-next')));

      for (final word in words.skip(1)) {
        expect(find.text(word.meaning), findsOneWidget);
        final ids = List.generate(word.term.length, (i) => i);
        final answer = word.term.toUpperCase();
        expect(ids.map((i) => letter(tester, i)).join(), isNot(answer));
        for (final char in answer.split('')) {
          final id = ids.firstWhere(
            (i) => available(tester, i) && letter(tester, i) == char,
          );
          await tap(tester, tile(id));
        }
        expect(find.text('Correcte sin adjuta!'), findsOneWidget);
        await tap(tester, find.byKey(const Key('anagram-next')));
      }
      expect(tester.widget<GameResult>(find.byType(GameResult)).score, 4);
      for (final word in words) {
        expect(find.text(word.term), findsOneWidget);
        expect(find.text(word.meaning), findsOneWidget);
      }
      await tap(tester, find.byKey(const Key('game-replay')));
      expect(find.text('Parola 1 / 5'), findsOneWidget);
      expect(find.byKey(const Key('anagram-feedback')), findsNothing);
      expect(textIn(slot(0)), findsNothing);
    },
  );

  testWidgets(
    'a hint can complete the last letter without awarding an independent answer',
    (tester) async {
      await show(tester, compact: false);
      for (var i = 0; i < 3; i++) {
        await tap(tester, find.byKey(const Key('anagram-hint')));
      }
      expect(find.text('Ben facite!'), findsOneWidget);
      expect(find.byKey(const Key('anagram-hint')), findsNothing);
      await tap(tester, find.byKey(const Key('anagram-next')));
      expect(find.text('Parola 2 / 5'), findsOneWidget);
      expect(find.byKey(const Key('anagram-feedback')), findsNothing);
    },
  );
}
