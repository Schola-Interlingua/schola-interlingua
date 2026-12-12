import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schola_interlingua_flutter/src/models/game_word.dart';
import 'package:schola_interlingua_flutter/src/screens/true_false_screen.dart';
import 'package:schola_interlingua_flutter/src/theme/app_theme.dart';
import 'package:schola_interlingua_flutter/src/widgets/game_result.dart';

void main() {
  final words = List.generate(
    16,
    (i) => GameWord(term: 'parola$i', meaning: 'sentido$i'),
  );

  Finder key(String name) => find.byKey(ValueKey(name));
  String read(WidgetTester tester, String name) =>
      tester.widget<Text>(key(name)).data!;

  Future<void> showGame(WidgetTester tester, {bool compact = false}) async {
    final size = compact ? const Size(320, 568) : const Size(800, 680);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: compact ? AppTheme.dark() : AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: TrueFalseScreen(words: words),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String name) async {
    await tester.ensureVisible(key(name));
    await tester.tap(key(name));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'eight distinct prompts, balanced answers, streak, corrections and replay',
    (tester) async {
      await showGame(tester, compact: true);
      final seen = <String>{};
      final proposed = <String>{};
      final missed = <String>[];
      var trueCount = 0;
      for (var i = 0; i < 8; i++) {
        final term = read(tester, 'tf-term');
        final proposal = read(tester, 'tf-proposal');
        final translation = words.singleWhere((w) => w.term == term).meaning;
        expect(seen.add(term), isTrue);
        expect(proposed.add(proposal), isTrue);
        final valid = translation == proposal;
        if (valid) trueCount++;
        final mistake = i == 3 || i == 6;
        if (mistake) missed.add('$term → $translation');
        expect(key('tf-next'), findsNothing);
        await tap(tester, 'tf-${mistake ? !valid : valid}');
        expect(key('tf-true'), findsNothing);
        expect(key('tf-false'), findsNothing);
        expect(read(tester, 'tf-feedback'), contains('$term → $translation'));
        if (mistake) expect(find.text('Serie · 0'), findsOneWidget);
        await tap(tester, 'tf-next');
        expect(tester.takeException(), isNull);
      }
      expect(trueCount, 4);
      final result = tester.widget<GameResult>(find.byType(GameResult));
      expect(result.score, 6);
      expect(result.total, 8);
      expect(result.caption, 'Melior serie · 3');
      for (final correction in missed) {
        expect(find.text(correction), findsOneWidget);
      }
      await tap(tester, 'game-replay');
      expect(find.text('Parola 1 / 8'), findsOneWidget);
      expect(find.text('Serie · 0'), findsOneWidget);
      expect(key('tf-feedback'), findsNothing);
    },
  );

  testWidgets('swipe right for true and left for false, only once per word', (
    tester,
  ) async {
    await showGame(tester);
    for (var i = 0; i < 8; i++) {
      final term = read(tester, 'tf-term');
      final valid =
          words.singleWhere((w) => w.term == term).meaning ==
          read(tester, 'tf-proposal');
      await tester.drag(key('tf-term'), Offset(valid ? 550 : -550, 0));
      await tester.pumpAndSettle();
      expect(find.text('Serie · ${i + 1}'), findsOneWidget);
      await tester.drag(key('tf-term'), Offset(valid ? -550 : 550, 0));
      await tester.pumpAndSettle();
      expect(find.text('Serie · ${i + 1}'), findsOneWidget);
      await tap(tester, 'tf-next');
    }
    final result = tester.widget<GameResult>(find.byType(GameResult));
    expect(result.score, 8);
    expect(result.details, isNull);
  });
}
