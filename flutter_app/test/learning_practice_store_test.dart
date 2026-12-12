import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:schola_interlingua_flutter/src/services/learning_practice_store.dart';

import 'support/practice_history_fixture.dart';

/// Counts values handed to SharedPreferences, independent of platform I/O.
class _RecordingPreferences extends Fake implements SharedPreferences {
  _RecordingPreferences([Map<String, String> initial = const {}])
    : values = Map.of(initial);
  final Map<String, String> values;
  final writes = <String>[];
  bool rejectNext = false;

  @override
  Set<String> getKeys() => values.keys.toSet();

  @override
  String? getString(String key) => values[key];

  @override
  Future<bool> setString(String key, String value) async {
    writes.add(value);
    await Future<void>.delayed(Duration.zero);
    if (rejectNext) {
      rejectNext = false;
      return false;
    }
    values[key] = value;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const legacyKey = LearningPracticeStore.storageKey;

  test(
    'loads v1 unchanged and reopens partial pages in numeric order',
    () async {
      final events = practiceHistory(208, 5, 123);
      final legacy = jsonEncode(events.take(8).toList());
      SharedPreferences.setMockInitialValues({
        legacyKey: legacy,
        'existing': 'keep',
      });
      final prefs = await SharedPreferences.getInstance();
      final store = LearningPracticeStore();
      await store.load();
      expect(prefs.getKeys(), {legacyKey, 'existing'});
      final snapshot = store.events;
      expect(store.events, same(snapshot));
      await Future.wait(events.take(207).map(store.append));
      expect(snapshot.length, 8);
      expect(() => snapshot.clear(), throwsUnsupportedError);
      expect(prefs.getString(legacyKey), legacy);
      expect(prefs.getString('existing'), 'keep');
      expect(prefs.getKeys().length, 2 + 13);

      // Force deserialization from a fresh preferences cache, including page 10.
      SharedPreferences.setMockInitialValues({
        for (final key in prefs.getKeys()) key: prefs.getString(key)!,
      });
      final reopened = LearningPracticeStore();
      await reopened.append(events.last);
      await reopened.append(events.first);
      expect(jsonEncode(reopened.events), jsonEncode(events));
      final reloaded = await SharedPreferences.getInstance();
      expect(reloaded.getString(legacyKey), legacy);
      expect(reloaded.getKeys().length, 2 + 13);
      for (final key in reloaded.getKeys().difference({
        legacyKey,
        'existing',
      })) {
        expect(
          jsonDecode(reloaded.getString(key)!),
          hasLength(key.endsWith('_12') ? 8 : 16),
        );
      }
    },
  );

  test(
    'source and run lookups preserve insertion order and isolate activity IDs',
    () async {
      final events = practiceHistory(80, 3, 42);
      final prefs = _RecordingPreferences({legacyKey: jsonEncode(events)});
      final store = LearningPracticeStore(preferences: prefs);
      await store.load();
      for (final event in events) {
        final run = store.forRun(event.activityId, event.runId);
        expect(
          run.map((e) => e.id),
          events
              .where(
                (e) =>
                    e.runId == event.runId && e.activityId == event.activityId,
              )
              .map((e) => e.id),
        );
        expect(() => run.clear(), throwsUnsupportedError);
        final source = events.where((e) => e.sourceSlug == event.sourceSlug);
        final copy = store.forSource(event.sourceSlug);
        expect(copy.map((e) => e.id), source.map((e) => e.id));
        copy.clear();
        expect(store.forSource(event.sourceSlug), isNotEmpty);
        expect(store.lastSeenForSource(event.sourceSlug), {
          for (final e in source) e.activityId: e.at,
        });
      }
      expect(store.forRun('missing', 'missing'), isEmpty);
      expect(store.lastSeenForSource('missing'), isEmpty);
    },
  );

  test(
    'concurrent panels serialize writes, deduplicate and recover after a rejected write',
    () async {
      final prefs = _RecordingPreferences();
      final left = LearningPracticeStore(preferences: prefs);
      final right = LearningPracticeStore(preferences: prefs);
      await Future.wait([left.load(), right.load()]);
      var changes = 0;
      left.addListener(() => changes++);
      right.addListener(() => changes++);
      final rows = practiceHistory(20, 4, 5);
      await left.append(rows.first);
      prefs.rejectNext = true;
      await expectLater(right.append(rows[1]), throwsStateError);
      expect(changes, 1);
      expect(left.events, hasLength(1));
      expect(right.events, hasLength(1));
      await Future.wait([
        for (final row in rows.skip(2)) ...[
          left.append(row),
          right.append(row),
        ],
      ]);
      expect(changes, 19);
      final expected = [rows.first, ...rows.skip(2)];
      final disk = _RecordingPreferences(prefs.values);
      final reopened = LearningPracticeStore(preferences: disk);
      await reopened.load();
      expect(jsonEncode(reopened.events), jsonEncode(expected));
      await reopened.append(rows[1]);
      expect(reopened.events, hasLength(20));
    },
  );

  test(
    'invalid data cannot be overwritten or partially indexed on a failed load',
    () async {
      final rows = practiceHistory(4, 2, 7);
      final prefs = _RecordingPreferences({legacyKey: jsonEncode(rows)});
      await LearningPracticeStore(
        preferences: prefs,
      ).append(practiceHistory(5, 2, 7).firstWhere((e) => e.id == 'event-4'));
      final key = prefs.values.keys.singleWhere((key) => key != legacyKey);
      final broken = _RecordingPreferences({...prefs.values, key: '['});
      final store = LearningPracticeStore(preferences: broken);
      await expectLater(store.load(), throwsFormatException);
      expect(store.events, isEmpty);
      expect(broken.writes, isEmpty);
      broken.values[key] = prefs.values[key]!;
      await store.load();
      expect(store.events, hasLength(5));
    },
  );

  test('16 events cap each write even after 1,800 legacy events', () async {
    final events = practiceHistory(1817, 95, 1);
    final legacy = jsonEncode(events.take(1800).toList());
    final prefs = _RecordingPreferences({legacyKey: legacy});
    final store = LearningPracticeStore(preferences: prefs);
    await Future.wait(events.skip(1800).map(store.append));
    expect(prefs.writes, hasLength(17));
    expect(prefs.getString(legacyKey), legacy);
    // Compare all 17 UTF-8 JSON payloads, not just the page rollover.
    // The legacy array grew by one comma and one encoded event at each save.
    var oldBytes = utf8.encode(legacy).length;
    var oldTotal = 0;
    for (final event in events.skip(1800)) {
      oldBytes += 1 + utf8.encode(jsonEncode(event)).length;
      oldTotal += oldBytes;
    }
    final newTotal = prefs.writes.fold<int>(
      0,
      (sum, value) => sum + utf8.encode(value).length,
    );
    expect(newTotal, lessThan(oldTotal ~/ 200));
    final lastBytes = utf8.encode(prefs.writes.last).length;
    expect(lastBytes, utf8.encode(jsonEncode([events.last])).length);
    for (final value in prefs.writes) {
      expect((jsonDecode(value) as List).length, lessThanOrEqualTo(16));
      expect(utf8.encode(value).length, lessThan(oldBytes ~/ 80));
    }
    expect(lastBytes, lessThan(oldBytes ~/ 1000));
  });
}
