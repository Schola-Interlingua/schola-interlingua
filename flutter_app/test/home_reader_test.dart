import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schola_interlingua_flutter/src/app_state.dart';
import 'package:schola_interlingua_flutter/src/screens/home_screen.dart';
import 'package:schola_interlingua_flutter/src/theme/app_theme.dart';
import 'package:schola_interlingua_flutter/src/widgets/meaning_rich_text.dart';

void main() {
  testWidgets('search refreshes when the language changes and clears results', (
    WidgetTester tester,
  ) async {
    final controller = AppController();
    await tester.runAsync(controller.loadVocab);
    await tester.pumpWidget(_ReaderTestApp(controller: controller));
    final search = find.byType(TextField).first;
    await tester.enterText(search, 'parlar');
    await tester.pump();
    expect(find.text('hablar'), findsWidgets);

    controller.setSelectedLanguage('en');
    await tester.pump();
    expect(find.text('to speak'), findsWidgets);
    expect(find.text('hablar'), findsNothing);

    await tester.enterText(search, '');
    await tester.pump();
    expect(find.text('to speak'), findsNothing);
  });

  testWidgets('reader reuses pasted words on selection and edits', (
    WidgetTester tester,
  ) async {
    final controller = _CountingController();
    await tester.runAsync(controller.loadVocab);
    await tester.pumpWidget(_ReaderTestApp(controller: controller));
    final reader = find.byKey(const Key('home-reader-input'));
    final field = tester.widget<TextField>(reader).controller!;
    TextSpan rendered() => field.buildTextSpan(
      context: tester.element(reader),
      style: const TextStyle(),
      withComposing: false,
    );

    final prefix = List.filled(40, 'homine, ').join();
    controller.lookups.clear();
    await tester.enterText(reader, '${prefix}parla');
    await tester.pump();
    final first = rendered();
    expect(first.toPlainText(), '${prefix}parla');
    expect(controller.lookups, ['homine', 'parla']);

    controller.lookups.clear();
    field.selection = const TextSelection.collapsed(offset: 3);
    await tester.pump();
    expect(rendered().children, same(first.children));
    expect(controller.lookups, isEmpty);

    await tester.enterText(reader, '${prefix}parlax');
    await tester.pump();
    final edited = rendered();
    expect(edited.toPlainText(), '${prefix}parlax');
    expect(edited.children!.first, same(first.children!.first));
    expect(edited.children!.last.style, isNull);
    expect(controller.lookups, ['parlax']);
    expect(first.toPlainText(), '${prefix}parla');

    await tester.enterText(reader, 'homi ne');
    await tester.pump();
    await tester.enterText(reader, 'homine');
    await tester.pump();
    expect(
      rendered().children!.single.style?.decoration,
      TextDecoration.underline,
    );
  });

  testWidgets('interactive paragraphs refresh only when inputs change', (
    WidgetTester tester,
  ) async {
    final controller = _CountingController();
    Widget paragraph(String text) => AppStateScope(
      controller: controller,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: MeaningRichText(text: text)),
      ),
    );
    TextSpan rendered() =>
        tester
                .widget<Text>(
                  find.descendant(
                    of: find.byType(MeaningRichText),
                    matching: find.byType(Text),
                  ),
                )
                .textSpan!
            as TextSpan;
    await tester.pumpWidget(paragraph('Homine, homine! qzz, qzz.'));
    expect(controller.lookups, ['homine', 'qzz']);
    controller.lookups.clear();
    await tester.runAsync(controller.loadVocab);
    await tester.pump();
    final first = rendered();
    expect(controller.lookups, ['homine', 'qzz']);
    final active = first.children!.whereType<TextSpan>().where(
      (span) => span.recognizer != null,
    );
    expect(active, hasLength(2));
    expect(active.first.recognizer, same(active.last.recognizer));

    controller.lookups.clear();
    controller.refresh();
    await tester.pump();
    expect(rendered(), same(first));
    expect(controller.lookups, isEmpty);

    controller.setSelectedLanguage('en');
    await tester.pump();
    expect(controller.lookups, ['homine', 'qzz']);
    controller.lookups.clear();
    await tester.pumpWidget(paragraph('Parla.'));
    expect(rendered().toPlainText(), 'Parla.');
    expect(controller.lookups, ['parla']);
    await tester.tapAt(
      tester.getTopLeft(find.byType(MeaningRichText)) + const Offset(12, 10),
    );
    await tester.pumpAndSettle();
    expect(find.text('to speak'), findsOneWidget);
  });

  testWidgets('reader highlights pasted text in place and translates a word', (
    WidgetTester tester,
  ) async {
    final AppController controller = AppController();
    await tester.runAsync(controller.loadVocab);
    expect(AppController.normalizeTerm('parlar'), 'parlar');
    expect(
      controller.allVocabItems.where(
        (Map<String, String> item) => item['term'] == 'parlar',
      ),
      isNotEmpty,
    );
    expect(controller.resolveMeaning('Le', 'es'), isNotNull);
    expect(controller.resolveMeaning('homine', 'es'), 'hombre');
    expect(controller.lookupMeaning('parlar')?['es'], 'hablar');
    expect(controller.resolveMeaning('parla', 'es'), 'hablar');
    await tester.pumpWidget(_ReaderTestApp(controller: controller));

    await tester.enterText(
      find.byKey(const Key('home-reader-input')),
      'Le homine parla mysteriose.',
    );
    await tester.pump();

    expect(find.text('Texto in Interlingua'), findsNothing);
    expect(find.byKey(const Key('home-reader-preview')), findsNothing);
    expect(find.text('Lectura interactive'), findsNothing);
    expect(find.textContaining('Traduction in'), findsNothing);

    final TextField field = tester.widget<TextField>(
      find.byKey(const Key('home-reader-input')),
    );
    final TextSpan renderedText = field.controller!.buildTextSpan(
      context: tester.element(find.byKey(const Key('home-reader-input'))),
      style: const TextStyle(),
      withComposing: false,
    );
    final Map<String, TextSpan> renderedWords = <String, TextSpan>{
      for (final TextSpan span in renderedText.children!.whereType<TextSpan>())
        if (<String>{'Le', 'homine', 'parla'}.contains(span.text))
          span.text!: span,
    };
    final TextSpan unknownWord = renderedText.children!
        .whereType<TextSpan>()
        .singleWhere((TextSpan span) => span.text == 'mysteriose');
    expect(renderedWords.keys, containsAll(<String>['Le', 'homine', 'parla']));
    for (final TextSpan knownWord in renderedWords.values) {
      expect(knownWord.style?.decoration, TextDecoration.underline);
    }
    expect(unknownWord.style, isNull);

    await _tapWordInReader(tester, 'homine');

    expect(find.text('hombre'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('favorite-word-homine')),
      findsOneWidget,
    );

    tester
        .widget<IconButton>(
          find.byKey(const ValueKey<String>('favorite-word-homine')),
        )
        .onPressed
        ?.call();
    await tester.pump(const Duration(milliseconds: 350));
    expect(controller.isFavoriteWord('homine'), isTrue);

    await tester.tap(find.byKey(const Key('home-reader-clear')));
    await tester.pump();

    expect(find.byKey(const Key('home-reader-preview')), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('home-reader-input')))
          .controller
          ?.text,
      isEmpty,
    );
  });

  testWidgets('reader uses the selected language on a compact layout', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppController controller = AppController();
    await tester.runAsync(controller.loadVocab);
    controller.setSelectedLanguage('en');
    await tester.pumpWidget(_ReaderTestApp(controller: controller));

    expect(find.text('Traduction in English'), findsNothing);

    await tester.enterText(
      find.byKey(const Key('home-reader-input')),
      'Io parla.',
    );
    await tester.pump();
    await _tapWordInReader(tester, 'parla');

    expect(find.text('to speak'), findsOneWidget);
  });
}

Future<void> _tapWordInReader(WidgetTester tester, String word) async {
  final Finder fieldFinder = find.byKey(const Key('home-reader-input'));
  await tester.ensureVisible(fieldFinder);
  await tester.pumpAndSettle();
  final TextField field = tester.widget<TextField>(fieldFinder);
  final int wordOffset = field.controller!.text.indexOf(word);
  expect(wordOffset, greaterThanOrEqualTo(0));

  final Finder editableFinder = find.descendant(
    of: fieldFinder,
    matching: find.byType(EditableText),
  );
  final RenderEditable editable = tester
      .state<EditableTextState>(editableFinder)
      .renderEditable;
  final Rect caret = editable.getLocalRectForCaret(
    TextPosition(offset: wordOffset + 1),
  );
  await tester.tapAt(editable.localToGlobal(caret.center));
  await tester.pumpAndSettle();
}

class _CountingController extends AppController {
  final lookups = <String>[];

  @override
  String? resolveMeaning(String term, String language) {
    lookups.add(term);
    return super.resolveMeaning(term, language);
  }

  void refresh() => notifyListeners();
}

class _ReaderTestApp extends StatelessWidget {
  const _ReaderTestApp({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AppStateScope(
      controller: controller,
      child: MaterialApp(
        theme: AppTheme.light().copyWith(splashFactory: NoSplash.splashFactory),
        home: const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: HomeScreen(),
          ),
        ),
      ),
    );
  }
}
