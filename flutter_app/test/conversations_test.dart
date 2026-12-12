import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schola_interlingua_flutter/src/app.dart';
import 'package:schola_interlingua_flutter/src/app_state.dart';
import 'package:schola_interlingua_flutter/src/models/conversation.dart';
import 'package:schola_interlingua_flutter/src/models/learning_practice.dart';
import 'package:schola_interlingua_flutter/src/routing/app_router.dart';
import 'package:schola_interlingua_flutter/src/services/guided_session_store.dart';
import 'package:schola_interlingua_flutter/src/services/learning_activity_catalog.dart';
import 'package:schola_interlingua_flutter/src/services/learning_practice_store.dart';
import 'package:schola_interlingua_flutter/src/widgets/practice_inputs.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<Conversation> scenes;
  final history = LearningPracticeStore.instance;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    scenes = await Conversation.load();
    await history.load();
    await GuidedSessionStore.instance.load();
  });

  test(
    'all 18 scenes have four linked, answerable turns and local artwork',
    () async {
      final assets = (await AssetManifest.loadFromAssetBundle(
        rootBundle,
      )).listAssets().toSet();
      expect(scenes.map((s) => s.id).toSet(), hasLength(18));
      final ids = <String>{};
      final positions = <(int, int)>{};
      for (var level = 1; level <= 6; level++) {
        expect(scenes.where((s) => s.level == level), hasLength(3));
      }
      for (final scene in scenes) {
        expect(scene.id, matches(RegExp(r'^[a-z0-9-]+$')));
        expect(assets, contains(scene.image));
        for (final value in [
          scene.goal,
          scene.title,
          scene.speaker,
          scene.closing,
        ]) {
          expect(value.trim(), isNotEmpty);
        }
        expect(scene.turns.map((t) => t.activity.mode), [
          PracticeMode.dialogue,
          PracticeMode.order,
          PracticeMode.cloze,
          PracticeMode.dialogue,
        ]);
        final first = scene.turns.first.activity;
        final last = scene.turns.last.activity;
        positions.add((
          first.choices.indexWhere(first.accepts),
          last.choices.indexWhere(last.accepts),
        ));
        for (final turn in scene.turns) {
          final a = turn.activity;
          expect(ids.add(a.id), isTrue);
          expect(a.sourceSlug, scene.slug);
          for (final value in [turn.line, turn.reply, a.hint!, a.explanation]) {
            expect(value.trim(), isNotEmpty, reason: a.id);
          }
          if (a.choices.isNotEmpty) {
            expect(
              a.choices.map(normalizePracticeAnswer).toSet(),
              hasLength(3),
            );
            expect(a.choices.where(a.accepts).single, turn.reply);
          } else if (a.tiles.isNotEmpty) {
            expect(a.tiles.join(' '), turn.reply);
            expect(
              selectedTiles(a.tiles, turn.reply).toSet(),
              hasLength(a.tiles.length),
            );
            for (final tile in a.tiles) {
              expect(
                a.tiles.any((other) => other.startsWith('$tile ')),
                isFalse,
              );
            }
          } else {
            expect(a.prompt.split('___'), hasLength(2));
            expect(a.prompt.replaceFirst('___', a.answers.first), turn.reply);
            expect(a.accepts(' ${a.answers.first.toUpperCase()}! '), isTrue);
            expect(a.accepts(''), isFalse);
          }
        }
      }
      expect(ids, hasLength(72));
      // The first choice must not give away the last answer by position.
      expect(positions, hasLength(9));
    },
  );

  Finder key(String id) => find.byKey(Key(id));
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await settle(tester);
  }

  Future<void> setup(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = AppController();
    await tester.runAsync(controller.loadVocab);
    AppRouter.router.go('/');
    await tester.pumpWidget(ScholaInterlinguaApp(controller: controller));
    await settle(tester);
  }

  testWidgets(
    'phone conversation resumes, accepts all three inputs and scores help separately',
    (tester) async {
      await setup(tester, const Size(320, 640));
      final scene = scenes.first;
      final guided = GuidedSessionStore.instance.current;
      await tap(tester, find.text('Dialogos'));
      await tap(tester, key('scene-${scene.id}'));
      final first = scene.turns.first.activity;
      expect(
        find.text(scene.turns.first.line, findRichText: true),
        findsOneWidget,
      );
      expect(key('practice-next'), findsNothing);
      await tap(
        tester,
        key(
          'practice-choice-${first.choices.indexWhere((c) => !first.accepts(c))}',
        ),
      );
      await tap(tester, key('practice-check'));
      expect(history.latestForSource(scene.slug)?.correct, isFalse);
      await tap(tester, key('practice-hint'));
      await tap(
        tester,
        key('practice-choice-${first.choices.indexWhere(first.accepts)}'),
      );
      await tap(tester, key('practice-check'));
      expect(history.latestForSource(scene.slug)?.independent, isFalse);
      await tap(tester, find.byTooltip('Retornar'));
      expect(find.text('Continuar · 1/4'), findsOneWidget);
      await tap(tester, key('scene-${scene.id}'));
      final second = scene.turns[1].activity;
      expect(find.text(second.prompt), findsOneWidget);
      await tap(tester, find.text('Messages precedente (2)'));
      expect(
        find.text(scene.turns.first.reply, findRichText: true),
        findsOneWidget,
      );
      await tap(tester, find.text('Messages precedente (2)'));
      for (final i in selectedTiles(second.tiles, second.answers.first)) {
        await tap(tester, key('tile-$i'));
      }
      await tap(tester, key('practice-check'));
      await tap(tester, key('practice-next'));
      final third = scene.turns[2].activity;
      expect(find.text(third.prompt), findsOneWidget);
      await tester.enterText(
        key('practice-answer'),
        third.answers.first.toUpperCase(),
      );
      await settle(tester);
      await tap(tester, key('practice-check'));
      await tap(tester, key('practice-next'));
      await tap(tester, key('practice-reveal'));
      await tap(tester, key('practice-next'));
      expect(find.text('2 / 4'), findsOneWidget);
      expect(find.text(scene.closing, findRichText: true), findsOneWidget);
      for (final turn in scene.turns) {
        expect(find.text(turn.reply, findRichText: true), findsOneWidget);
      }
      expect(GuidedSessionStore.instance.current, same(guided));
      final previousRun = history.latestForSource(scene.slug)?.runId;
      await tap(tester, key('conversation-restart'));
      expect(key('practice-feedback'), findsNothing);
      await tap(tester, key('practice-reveal'));
      expect(history.latestForSource(scene.slug)?.runId, isNot(previousRun));
      AppRouter.router.go('/');
      await settle(tester);
    },
  );

  testWidgets(
    'desktop supports level selection and continuing to the next scene',
    (tester) async {
      await setup(tester, const Size(1280, 800));
      await tester.runAsync(LearningActivityCatalog.load);
      await tap(tester, find.text('Practica'));
      await tap(tester, find.text('Nivello 1'));
      await tap(tester, find.text('Nivello 3').last);
      await tap(tester, key('practice-conversations'));
      expect(find.text(scenes[6].title), findsOneWidget);
      await tap(tester, key('dialogue-level-6'));
      final scene = scenes[15];
      await tap(tester, key('scene-${scene.id}'));
      for (final turn in scene.turns) {
        expect(find.text(turn.line, findRichText: true), findsOneWidget);
        await tap(tester, key('practice-reveal'));
        await tap(tester, key('practice-next'));
      }
      expect(find.text('0 / 4'), findsOneWidget);
      await tap(tester, key('conversation-next'));
      expect(find.text(scenes[16].title), findsOneWidget);
      expect(find.text(scene.closing, findRichText: true), findsNothing);
      AppRouter.router.go('/');
      await settle(tester);
    },
  );
}
