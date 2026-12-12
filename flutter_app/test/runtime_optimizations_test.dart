import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schola_interlingua_flutter/src/app_state.dart';
import 'package:schola_interlingua_flutter/src/services/guided_session_store.dart';
import 'package:schola_interlingua_flutter/src/services/progress_sync_queue.dart';
import 'package:schola_interlingua_flutter/src/services/random_sample.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'shared vocabulary keeps favorites, reviews and languages independent',
    () async {
      final a = AppController();
      final b = AppController();
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      expect(a.resolveMeaning('parlar', 'es'), isNull);
      await Future.wait([a.loadVocab(), b.loadVocab(), a.loadVocab()]);
      expect(identical(a.allVocabItems, b.allVocabItems), isTrue);
      expect(() => a.allVocabItems.first.clear(), throwsUnsupportedError);
      expect(a.resolveMeaning('parlar', 'es'), 'hablar');
      expect(a.resolveMeaning('Parlar!', 'en'), 'to speak');
      a.toggleFavoriteWord('parlar');
      expect(b.favoriteWordIds, isEmpty);
      var updates = 0;
      a.addListener(() => updates++);
      a.markCompleted('lesson:lection1');
      expect(updates, 1);
      a.registerVocabularySeen('lection1');
      expect(updates, 1);
      a.recordSrsReviewForSlugTerm('lection2', 'leger', success: true);
      expect(updates, 2);
      expect(a.srsProgressForSlugTerm('lection2', 'leger')?.successCount, 1);
      expect(b.srsProgressForSlugTerm('lection2', 'leger'), isNull);
    },
  );

  const session = GuidedSession(
    slug: 'lection1',
    id: 'run',
    steps: ['intro', 'dictation', 'finish'],
    index: 1,
    partId: 'lection1-part-1',
    partCount: 2,
  );
  test(
    'typing saves only draft data and a checkpoint invalidates old text',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final store = GuidedSessionStore();
      var updates = 0;
      store.addListener(() => updates++);
      await store.save(session);
      final checkpoint = prefs.getString(GuidedSessionStore.storageKey);
      await Future.wait([
        for (var i = 1; i <= 20; i++) store.save(session.copy(draft: 'Io $i')),
      ]);
      expect(prefs.getString(GuidedSessionStore.storageKey), checkpoint);
      expect(updates, 1);
      final restored = GuidedSessionStore();
      await restored.load();
      expect(restored.current!.draft, 'Io 20');
      expect(restored.forPart(session.slug, session.partId!)!.draft, 'Io 20');
      await restored.save(restored.current!.advance());
      final finished = GuidedSessionStore();
      await finished.load();
      expect(finished.current!.draft, isEmpty);
      expect(finished.nextPartIndex(session.slug, 2), 1);
      await finished.save(session);
      final restarted = GuidedSessionStore();
      await restarted.load();
      expect(restarted.current!.draft, isEmpty);
    },
  );

  test(
    'v1 sessions retain their text, including an explicitly erased draft',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        GuidedSessionStore.storageKey,
        jsonEncode({
          'current': session.slug,
          'sessions': {session.slug: session.copy(draft: 'Salute')},
        }),
      );
      final store = GuidedSessionStore();
      await store.load();
      expect(store.current!.draft, 'Salute');
      await store.save(store.current!.copy(draft: ''));
      final cleared = GuidedSessionStore();
      await cleared.load();
      expect(cleared.current!.draft, isEmpty);
      await cleared.save(cleared.current!.copy(draft: 'Io parla'));
      await cleared.save(
        const GuidedSession(slug: 'lection2', id: 'run', steps: ['intro']),
      );
      final switched = GuidedSessionStore();
      await switched.load();
      expect(switched.current!.draft, isEmpty);
      expect(switched.forSource(session.slug)!.draft, 'Io parla');
    },
  );

  test(
    'sync coalesces changes and cancels queued work on account switch',
    () async {
      final gate = Completer<void>();
      final owners = <String>[];
      final errors = <Object>[];
      final queue = ProgressSyncQueue((owner) async {
        owners.add(owner);
        if (owners.length == 1) await gate.future;
        if (owners.length == 2) throw StateError('offline');
      }, errors.add);
      for (var i = 0; i < 3; i++) {
        queue.schedule('first');
      }
      await Future<void>.delayed(Duration.zero);
      for (var i = 0; i < 8; i++) {
        queue.schedule('first');
      }
      await Future<void>.delayed(Duration.zero);
      expect(owners, ['first']);
      final pending = queue.flush();
      gate.complete();
      await pending;
      expect(owners, ['first', 'first']);
      expect(errors.single, isA<StateError>());
      queue.schedule('first');
      queue.cancelPending();
      await Future<void>.delayed(Duration.zero);
      expect(owners.length, 2);
      queue.schedule('next');
      await queue.flush();
      expect(owners, ['first', 'first', 'next']);
    },
  );

  test(
    'small random samples have no duplicate positions or source mutations',
    () {
      final random = Random(71);
      final values = List.generate(100, (i) => i);
      final seen = <int>{};
      for (var i = 0; i < 500; i++) {
        final sample = sampleWithoutReplacement(values, 4, random);
        expect(sample.toSet(), hasLength(4));
        seen.addAll(sample);
      }
      expect(seen, unorderedEquals(values));
      expect(
        sampleWithoutReplacement(values, 102, random),
        unorderedEquals(values),
      );
      expect(sampleWithoutReplacement(values, 0, random), isEmpty);
      expect(sampleWithoutReplacement([], 4, random), isEmpty);
      expect(values, List.generate(100, (i) => i));
    },
  );

  test(
    'every illustrated reading includes a separate small thumbnail',
    () async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest.listAssets().toSet();
      const path = 'assets/images/course/';
      final readings = assets.where((p) => p.startsWith('${path}lectura-'));
      expect(readings, isNotEmpty);
      for (final full in readings) {
        final thumb = full.replaceFirst(path, '${path}thumb-');
        expect(assets, contains(thumb));
        expect(
          (await rootBundle.load(thumb)).lengthInBytes,
          lessThan((await rootBundle.load(full)).lengthInBytes),
        );
      }
    },
  );
}
