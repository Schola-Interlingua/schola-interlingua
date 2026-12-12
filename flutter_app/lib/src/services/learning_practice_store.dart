import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/learning_practice.dart';

class LearningPracticeStore extends ChangeNotifier {
  LearningPracticeStore({SharedPreferences? preferences})
    : _preferences = preferences;
  static final instance = LearningPracticeStore();
  static const storageKey = 'learning_practice_events_v1';

  // Stores using the same preferences cache must serialize against the same
  // tail. Otherwise two panels could both overwrite the last page.
  static final _histories = Expando<_PracticeHistory>();
  final SharedPreferences? _preferences;
  _PracticeHistory? _history;
  Future<void>? _loading;

  Future<void> load() {
    if (_history != null) return Future.value();
    return _loading ??= _load().catchError((Object error) {
      _loading = null;
      throw error;
    });
  }

  Future<void> _load() async {
    final prefs = _preferences ?? await SharedPreferences.getInstance();
    _history = _histories[prefs] ??= _PracticeHistory(prefs);
  }

  Future<void> append(PracticeEvent event) async {
    await load();
    if (await _history!.append(event)) notifyListeners();
  }

  List<PracticeEvent> get events => _history?.snapshot ?? const [];

  PracticeEvent? latestForSource(String slug) =>
      _history?.bySource[slug]?.lastOrNull;

  List<PracticeEvent> forSource(String slug) =>
      List.of(_history?.bySource[slug] ?? const <PracticeEvent>[]);

  List<PracticeEvent> forRun(String activityId, String runId) {
    final events = _history?.byRun[(activityId, runId)];
    return events == null ? const [] : UnmodifiableListView(events);
  }

  Map<String, DateTime> lastSeenForSource(String slug) {
    final times = _history?.lastSeen[slug];
    return times == null ? const {} : UnmodifiableMapView(times);
  }
}

class _PracticeHistory {
  static const _pagePrefix = 'learning_practice_events_v2_';
  static const _pageSize = 16;
  final SharedPreferences prefs;
  final _events = <PracticeEvent>[];
  final _ids = <String>{};
  final bySource = <String, List<PracticeEvent>>{};
  final byRun = <(String, String), List<PracticeEvent>>{};
  final lastSeen = <String, Map<String, DateTime>>{};
  List<PracticeEvent>? _snapshot;
  List<PracticeEvent> get snapshot =>
      _snapshot ??= List<PracticeEvent>.unmodifiable(_events);

  Future<void>? _writes;
  int _page = 0;
  List<String> _tail = [];

  _PracticeHistory(this.prefs) {
    // V1 remains an immutable prefix. No startup rewrite, duplicate copy of
    // the old data or multi-key migration to recover after an interruption.
    final legacy = prefs.getString(LearningPracticeStore.storageKey);
    if (legacy != null) _read(legacy);
    final pages = [
      for (final key in prefs.getKeys())
        if (key.startsWith(_pagePrefix))
          int.parse(key.substring(_pagePrefix.length)),
    ]..sort();
    for (final page in pages) {
      final rows = _read(prefs.getString('$_pagePrefix$page')!);
      if (page == pages.last) {
        _page = page;
        if (rows.length >= _pageSize) {
          _page++;
        } else {
          _tail = rows.map(jsonEncode).toList();
        }
      }
    }
  }

  List<dynamic> _read(String raw) {
    final rows = jsonDecode(raw) as List;
    for (final row in rows) {
      _index(PracticeEvent.fromJson(row as Map<String, dynamic>));
    }
    return rows;
  }

  void _index(PracticeEvent event) {
    if (!_ids.add(event.id)) return;
    _events.add(event);
    _snapshot = null;
    (bySource[event.sourceSlug] ??= []).add(event);
    (byRun[(event.activityId, event.runId)] ??= []).add(event);
    // Preserve the panel's original append order, even if the clock changed.
    (lastSeen[event.sourceSlug] ??= {})[event.activityId] = event.at;
  }

  Future<bool> append(PracticeEvent event) async {
    // Wait only for outstanding writes. A failed save must release the queue
    // too, without retaining the completed future (and its zone) indefinitely.
    final previous = _writes;
    final done = Completer<void>();
    _writes = done.future;
    try {
      if (previous != null) await previous;
      if (_ids.contains(event.id)) return false;
      // Encode only the new event. A single key commits the page including
      // its length, so there is no separate cursor that could fall behind.
      final next = [..._tail, jsonEncode(event.toJson())];
      final saved = await prefs.setString(
        '$_pagePrefix$_page',
        '[${next.join(',')}]',
      );
      if (!saved) throw StateError('Practice history could not be saved');
      if (next.length == _pageSize) {
        _page++;
        _tail = [];
      } else {
        _tail = next;
      }
      _index(event);
      return true;
    } finally {
      if (identical(_writes, done.future)) _writes = null;
      done.complete();
    }
  }
}
