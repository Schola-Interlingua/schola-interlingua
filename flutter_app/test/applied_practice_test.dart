import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:schola_interlingua_flutter/src/app_state.dart';
import 'package:schola_interlingua_flutter/src/data/course_seed.dart';
import 'package:schola_interlingua_flutter/src/screens/practice_screen.dart';
import 'package:schola_interlingua_flutter/src/widgets/meaning_rich_text.dart';
import 'package:schola_interlingua_flutter/src/data/web_content_loader.dart';
import 'package:schola_interlingua_flutter/src/models/course_models.dart';
import 'package:schola_interlingua_flutter/src/models/learning_practice.dart';
import 'package:schola_interlingua_flutter/src/services/guided_session_store.dart';
import 'package:schola_interlingua_flutter/src/services/learning_activity_catalog.dart';
import 'package:schola_interlingua_flutter/src/services/learning_practice_store.dart';
import 'package:schola_interlingua_flutter/src/theme/app_theme.dart';
import 'package:schola_interlingua_flutter/src/widgets/learning_practice_panel.dart';
import 'package:schola_interlingua_flutter/src/widgets/practice_inputs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late LearningActivityCatalog catalog;
  late LearningPracticeStore store;
  setUpAll(() async => catalog = await LearningActivityCatalog.load());
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = LearningPracticeStore();
    await store.load();
  });

  test(
    'every lesson and vocabulary topic has three applied modes, every reading its own questions',
    () async {
      final topics = <String>{};
      final readings = <String>{};
      for (final level in courseLevels) {
        final items = level.sections.expand((s) => s.items);
        final texts = items.where((i) => i.kind == CourseItemKind.reading);
        expect(texts, hasLength(2), reason: level.slug);
        for (final item in texts) {
          final reading = await WebContentLoader.loadReading(item.slug);
          expect(reading?.paragraphs, isNotEmpty, reason: item.slug);
          expect(File(reading!.imageAsset!).existsSync(), isTrue);
          expect(
            catalog.forSource(item.slug, PracticeMode.reading),
            hasLength(4),
          );
          readings.add(item.slug);
        }
        for (final item in items.where(
          (i) =>
              i.kind == CourseItemKind.lesson ||
              i.kind == CourseItemKind.vocabulary,
        )) {
          topics.add(item.slug);
          expect(
            catalog.forSource(item.slug, PracticeMode.dialogue),
            hasLength(item.kind == CourseItemKind.lesson ? 2 : 1),
            reason: item.slug,
          );
          expect(
            catalog.forSource(item.slug, PracticeMode.order),
            hasLength(2),
          );
          expect(
            catalog.forSource(item.slug, PracticeMode.rewrite),
            hasLength(1),
          );
        }
      }
      expect(topics, hasLength(43));
      expect(readings, hasLength(12));
      final applied = catalog.activities.where(
        (a) => a.mode.isApplication || a.mode == PracticeMode.reading,
      );
      expect(applied, hasLength(230));
      for (final a in applied) {
        expect(
          a.mode.isApplication ? topics : readings,
          contains(a.sourceSlug),
        );
        expect(a.prompt.trim(), isNotEmpty, reason: a.id);
        expect(a.hint?.trim(), isNotEmpty, reason: a.id);
        expect(a.explanation.trim(), isNotEmpty, reason: a.id);
        expect(a.answers, isNotEmpty);
        if (a.mode == PracticeMode.dialogue || a.mode == PracticeMode.rewrite) {
          expect(a.context?.trim(), isNotEmpty, reason: a.id);
        }
        if (a.mode == PracticeMode.dialogue || a.mode == PracticeMode.reading) {
          expect(a.choices, hasLength(3), reason: a.id);
          expect(a.choices.map(normalizePracticeAnswer).toSet(), hasLength(3));
          expect(a.choices.where(a.accepts), hasLength(1), reason: a.id);
        }
        if (a.mode == PracticeMode.order) {
          expect(a.tiles.length, greaterThanOrEqualTo(3));
          for (final answer in a.answers) {
            final ids = selectedTiles(a.tiles, answer);
            expect(ids.toSet(), hasLength(a.tiles.length), reason: a.id);
            expect(ids.map((i) => a.tiles[i]).join(' '), answer);
          }
        }
      }
    },
  );

  Finder key(String id) => find.byKey(Key(id));

  Future<void> tap(WidgetTester tester, String id) async {
    await tester.ensureVisible(key(id));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    await tester.tap(key(id));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  Future<void> show(
    WidgetTester tester, {
    String slug = 'lection1',
    LearningActivity? activity,
    String initial = '',
    ValueChanged<String>? onChange,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 660);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: LearningPracticePanel(
              slug: slug,
              store: store,
              catalog: Future.value(catalog),
              activity: activity,
              runId: activity == null ? null : 'session1',
              initialInput: initial,
              onInputChanged: onChange,
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'dialogue feedback, help and retries are kept separate from spontaneous answers',
    (tester) async {
      await show(tester);
      final dialogues = catalog.forSource('lection1', PracticeMode.dialogue);
      final first = dialogues.first;
      expect(find.text(first.prompt), findsOneWidget);
      expect(
        tester.widget<FilledButton>(key('practice-check')).onPressed,
        isNull,
      );
      expect(key('practice-next'), findsNothing);
      await tap(
        tester,
        'practice-choice-${first.choices.indexWhere((v) => !first.accepts(v))}',
      );
      await tap(tester, 'practice-check');
      expect(store.events.last.correct, isFalse);
      await tap(tester, 'practice-hint');
      expect(find.text(first.hint!), findsOneWidget);
      for (final a in dialogues) {
        await tap(tester, 'practice-choice-${a.choices.indexWhere(a.accepts)}');
        await tap(tester, 'practice-check');
        expect(find.textContaining(a.explanation), findsOneWidget);
        expect(store.events.last.independent, a != first);
        await tap(tester, 'practice-next');
      }
      expect(find.textContaining('1 / 2'), findsOneWidget);
      await tap(tester, 'practice-retry-missed');
      expect(find.text(first.prompt), findsOneWidget);
      expect(find.text('1 / 1'), findsOneWidget);
      expect(key('practice-feedback'), findsNothing);
      await tap(tester, 'practice-mode-order');
      await tap(tester, 'practice-mode-dialogue');
      expect(find.text(first.prompt), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'sentence fragments can be removed, reset, corrected and resumed',
    (tester) async {
      final a = catalog.forSource('lection1', PracticeMode.order).first;
      final order = selectedTiles(a.tiles, a.answers.first);
      var draft = '';
      await show(
        tester,
        activity: a,
        initial: a.tiles[order.first],
        onChange: (v) => draft = v,
      );
      await tap(tester, 'selected-tile-${order.first}');
      expect(draft, isEmpty);
      for (final i in order.reversed) {
        await tap(tester, 'tile-$i');
      }
      await tap(tester, 'practice-check');
      expect(find.textContaining('fragmento 1'), findsOneWidget);
      await tap(tester, 'tiles-clear');
      expect(draft, isEmpty);
      for (final i in order) {
        await tap(tester, 'tile-$i');
      }
      expect(draft, a.answers.first);
      await tap(tester, 'practice-check');
      expect(store.events.last.correct, isTrue);
      expect(store.events.last.independent, isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
      await show(tester, activity: a, initial: draft);
      expect(find.textContaining(a.explanation), findsOneWidget);
      expect(
        tester.widget<Text>(key('practice-complete-sentence')).data,
        draft,
      );
      expect(store.events, hasLength(2));
    },
  );

  testWidgets(
    'rewriting retains a draft through a mode switch and locates the error',
    (tester) async {
      await show(tester);
      await tap(tester, 'practice-mode-rewrite');
      await tester.enterText(
        key('practice-answer'),
        'Nos habitar in Buenos Aires',
      );
      await tap(tester, 'practice-mode-order');
      await tap(tester, 'practice-mode-rewrite');
      expect(
        tester.widget<TextField>(key('practice-answer')).controller!.text,
        'Nos habitar in Buenos Aires',
      );
      await tap(tester, 'practice-check');
      expect(find.textContaining('parola 2'), findsOneWidget);
      await tester.enterText(
        key('practice-answer'),
        ' NOS  habita in Buenos Aires!',
      );
      await tap(tester, 'practice-check');
      expect(store.events.last.correct, isTrue);
      expect(store.events.last.independent, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'comprehension follows the passage and stays out of unrelated guided reviews',
    (tester) async {
      const slug = 'duo-appartamentos';
      await show(tester, slug: slug);
      for (final a in catalog.forSource(slug, PracticeMode.reading)) {
        expect(find.text(a.prompt), findsOneWidget);
        await tap(tester, 'practice-reveal');
        expect(find.textContaining(a.explanation), findsOneWidget);
        await tap(tester, 'practice-next');
      }
      expect(find.textContaining('0 / 4'), findsOneWidget);
      expect(
        priorPracticeActivity(
          catalog.activities,
          store.events,
          'lection1',
          DateTime(2100),
        ),
        isNull,
      );
      final reloaded = LearningPracticeStore();
      await reloaded.load();
      expect(reloaded.events, hasLength(4));
      expect(
        reloaded.events.every((e) => e.mode == PracticeMode.reading),
        isTrue,
      );
    },
  );

  testWidgets('free practice switches levels, linked readings and topics', (
    tester,
  ) async {
    await tester.runAsync(LearningPracticeStore.instance.load);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: PracticeScreen(),
          ),
        ),
      ),
    );
    Future<void> settle() async {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }

    await settle();
    expect(find.text('Mi familia'), findsOneWidget);
    await tester.tap(find.text('Nivello 1'));
    await settle();
    await tester.tap(find.text('Nivello 6').last);
    await settle();
    expect(find.text('Duo appartamentos'), findsOneWidget);
    expect(find.text('Le ultime autobus'), findsOneWidget);
    expect(find.text('Mi familia'), findsNothing);
    final first = courseLevels.last.sections
        .expand((s) => s.items)
        .firstWhere((item) => item.kind == CourseItemKind.vocabulary);
    await tester.tap(find.text(first.title).first);
    await settle();
    await tester.tap(find.text('Technologia').last);
    await settle();
    expect(
      find.text(
        catalog.forSource('technologia', PracticeMode.dialogue).first.prompt,
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'new vocabulary is tappable in a paragraph without losing punctuation',
    (tester) async {
      final controller = AppController();
      await tester.runAsync(controller.loadVocab);
      controller.setSelectedLanguage('es');
      const passage = 'Violoncello, balcon e bibliotheca.';
      await tester.pumpWidget(
        AppStateScope(
          controller: controller,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: MeaningRichText(text: passage),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final text = find.text(passage, findRichText: true).first;
      await tester.tapAt(tester.getTopLeft(text) + const Offset(20, 12));
      await tester.pumpAndSettle();
      expect(find.text('violonchelo'), findsOneWidget);
      expect(key('favorite-word-violoncello'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
