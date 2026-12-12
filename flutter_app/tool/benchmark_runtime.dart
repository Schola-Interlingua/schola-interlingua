// Run with flutter test --no-pub tool/benchmark_runtime.dart -r expanded.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:schola_interlingua_flutter/src/app_state.dart';
import 'package:schola_interlingua_flutter/src/services/guided_session_store.dart';
import 'package:schola_interlingua_flutter/src/services/learning_activity_catalog.dart';
import 'package:schola_interlingua_flutter/src/services/vocab_search_index.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'real bundled vocabulary, incremental search and a long course',
    () async {
      final controller = AppController();
      final watch = Stopwatch()..start();
      await controller.loadVocab();
      stdout.writeln(
        'First vocabulary load (us): ${watch.elapsedMicroseconds}',
      );
      watch.reset();
      final catalog = await LearningActivityCatalog.load();
      stdout.writeln(
        'Practice after vocabulary (us): ${watch.elapsedMicroseconds}',
      );
      stdout.writeln(
        'Items: ${controller.allVocabItems.length}, activities: ${catalog.activities.length}',
      );
      var checksum = 0;
      void bench(String label, void Function() body) {
        body();
        final samples = <int>[];
        for (var n = 0; n < 7; n++) {
          watch.reset();
          body();
          samples.add(watch.elapsedMicroseconds);
        }
        samples.sort();
        stdout.writeln('$label median (us): ${samples[3]}');
      }

      const queries = [
        'a',
        'ap',
        'app',
        'appr',
        'apprend',
        'apr',
        'apre',
        'c',
        'ca',
        'cas',
        'casa',
        'casa ',
        'casa d',
        'l',
        'le',
        'leo',
        'p',
        'pa',
        'par',
        'parla',
        'parlar',
        'zzzzzz',
      ];
      final items = controller.allVocabItems;
      bench('110 fresh searches including 5 index builds', () {
        for (var i = 0; i < 5; i++) {
          final index = VocabSearchIndex(items, 'es');
          for (final q in queries) {
            checksum += index.search(q).length;
          }
        }
      });
      final index = VocabSearchIndex(items, 'es');
      bench('440 searches with backtracking', () {
        for (var i = 0; i < 10; i++) {
          for (final q in queries.followedBy(queries.reversed)) {
            checksum += index.search(q).length;
          }
        }
      });
      final words = items.take(200).map((e) => e['term']!).toList();
      bench('4000 dictionary lookups', () {
        for (var i = 0; i < 20; i++) {
          for (final word in words) {
            checksum += controller.resolveMeaning(word, 'es')?.length ?? 0;
          }
        }
      });
      // This benchmark runs only via flutter test, outside the test/ tree.
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({});
      final store = GuidedSessionStore();
      final prefs = await SharedPreferences.getInstance();
      GuidedSession? current;
      for (var i = 0; i < 100; i++) {
        final slug = 'basico${i ~/ 5}';
        current = GuidedSession(
          slug: slug,
          id: 'run-$i',
          steps: const ['intro', 'grammar', 'dictation', 'finish'],
          index: 2,
          partId: '$slug-part-${i % 5 + 1}',
          partIndex: i % 5,
          partCount: 5,
        );
        await store.save(current);
      }
      final before = {for (final k in prefs.getKeys()) k: prefs.getString(k)};
      await store.save(current!.copy(draft: 'Io parla interlingua.'));
      final bytes = prefs
          .getKeys()
          .where((k) => before[k] != prefs.getString(k))
          .fold<int>(0, (n, k) => n + utf8.encode(prefs.getString(k)!).length);
      stdout.writeln(
        'Updated preference values per draft with 100 parts (UTF-8 bytes): $bytes',
      );
      final reloaded = GuidedSessionStore();
      await reloaded.load();
      expect(reloaded.current!.draft, 'Io parla interlingua.');
      stdout.writeln('Checksum: $checksum');
      controller.dispose();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
