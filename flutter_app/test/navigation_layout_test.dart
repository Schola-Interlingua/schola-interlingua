import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schola_interlingua_flutter/src/app.dart';
import 'package:schola_interlingua_flutter/src/app_state.dart';
import 'package:schola_interlingua_flutter/src/routing/app_router.dart';

void main() {
  testWidgets('retired chat bookmarks lead to the home screen', (tester) async {
    final controller = AppController();
    await tester.runAsync(controller.loadVocab);
    await tester.pumpWidget(ScholaInterlinguaApp(controller: controller));
    AppRouter.router.go('/chat');
    await tester.pumpAndSettle();
    expect(AppRouter.router.routeInformationProvider.value.uri.path, '/');
    expect(find.text('Salute!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'home shortcuts return to the same screen and levels are playable',
    (tester) async {
      final controller = AppController();
      await tester.runAsync(controller.loadVocab);
      await tester.pumpWidget(ScholaInterlinguaApp(controller: controller));
      AppRouter.router.go('/');
      await tester.pumpAndSettle();
      for (final title in ['Decks', 'Favoritos']) {
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Retornar'), findsOneWidget);
        await tester.tap(find.byTooltip('Retornar'));
        await tester.pumpAndSettle();
        expect(find.text('Salute!'), findsOneWidget);
      }
      await tester.tap(find.text('Curso'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ir a un nivello'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nivello 2').last);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('course-node-lesson-lection6')),
        findsOneWidget,
      );
      expect(find.text('Nivello 1'), findsNothing);
      AppRouter.router.go('/');
      await tester.pumpAndSettle();
    },
  );

  testWidgets('compact navigation does not constrain long course pages', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppController controller = AppController();
    await tester.runAsync(controller.loadVocab);
    await tester.pumpWidget(ScholaInterlinguaApp(controller: controller));

    for (final String route in <String>[
      '/course',
      '/lesson/lection1',
      '/course',
      '/decks',
      '/course',
    ]) {
      AppRouter.router.go(route);
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Unexpected layout exception after navigating to $route',
      );
    }

    expect(find.text('Nivello 1'), findsOneWidget);
    expect(find.text('Nivello 6'), findsOneWidget);
  });
}
