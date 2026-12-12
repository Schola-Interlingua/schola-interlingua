import 'dart:collection';
import 'dart:convert';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'data/vocabulary_data.dart';
import 'data/course_seed.dart';
import 'models/course_models.dart';
import 'models/deck_models.dart';
import 'models/srs_models.dart';
import 'services/exportable_vocab_catalog.dart';
import 'services/progress_sync_queue.dart';

class AppController extends ChangeNotifier {
  static const int _completionStorageVersion = 3;
  static const String _favoriteWordsStorageKey = 'favorite_word_ids_v1';
  static const String _customDecksStorageKey = 'custom_decks_v1';
  static const Map<String, Map<String, String>> _glossaryOverrides =
      <String, Map<String, String>>{
        'definite': <String, String>{
          'es': 'definido',
          'en': 'definite',
          'pt': 'definido',
          'it': 'definito',
          'fr': 'défini',
          'de': 'definit',
          'ca': 'definit',
        },
        'indefinite': <String, String>{
          'es': 'indefinido',
          'en': 'indefinite',
          'pt': 'indefinido',
          'it': 'indefinito',
          'fr': 'indéfini',
          'de': 'unbestimmt',
          'ca': 'indefinit',
        },
        'pronomines': <String, String>{
          'es': 'pronombres',
          'en': 'pronouns',
          'pt': 'pronomes',
          'it': 'pronomi',
          'fr': 'pronoms',
          'de': 'Pronomen',
          'ca': 'pronoms',
        },
        'variationes': <String, String>{
          'es': 'variaciones',
          'en': 'variations',
          'pt': 'variações',
          'it': 'variazioni',
          'fr': 'variations',
          'de': 'Variationen',
          'ca': 'variacions',
        },
        'verbo': <String, String>{
          'es': 'verbo',
          'en': 'verb',
          'pt': 'verbo',
          'it': 'verbo',
          'fr': 'verbe',
          'de': 'Verb',
          'ca': 'verb',
        },
        'verbos': <String, String>{
          'es': 'verbos',
          'en': 'verbs',
          'pt': 'verbos',
          'it': 'verbi',
          'fr': 'verbes',
          'de': 'Verben',
          'ca': 'verbs',
        },
        'presente': <String, String>{
          'es': 'presente',
          'en': 'present',
          'pt': 'presente',
          'it': 'presente',
          'fr': 'présent',
          'de': 'Präsens',
          'ca': 'present',
        },
      };

  String _selectedLanguage = 'es';
  VocabularyData? _vocabulary;
  final _meanings = <String, String?>{};
  String? _meaningLanguage;
  Map<String, VocabularyWord> get _vocabularyWordsById =>
      _vocabulary?.byId ?? const {};
  final Set<String> _favoriteWordIds = <String>{};
  final Map<String, CustomDeck> _customDecks = <String, CustomDeck>{};
  final Map<String, SrsCardProgress> _srsProgress = <String, SrsCardProgress>{};
  final ValueNotifier<ThemeMode> _themeModeNotifier = ValueNotifier<ThemeMode>(
    ThemeMode.dark,
  );
  bool _darkMode = true;
  Future<void>? _loadVocabFuture;
  SharedPreferences? _prefs;
  final Map<String, String> _completedItems = <String, String>{};
  User? _currentUser;
  StreamSubscription<AuthState>? _authSubscription;
  Future<void>? _accountChange;
  final _registeredSlugs = <String>{};
  late final _sync = ProgressSyncQueue(
    _syncProgressToRemote,
    (error) => debugPrint('Progress sync failed: $error'),
  );

  String get selectedLanguage => _selectedLanguage;
  bool get vocabLoaded => _vocabulary != null;
  bool get darkMode => _darkMode;
  ThemeMode get themeMode => _darkMode ? ThemeMode.dark : ThemeMode.light;
  ValueListenable<ThemeMode> get themeModeListenable => _themeModeNotifier;
  User? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  List<ExportableVocabCard> get exportableCards =>
      _vocabulary?.cards ?? const [];
  List<ExportableVocabCard> get srsReviewCards =>
      _vocabulary?.reviewCards ?? const [];
  List<Map<String, String>> get allVocabItems => _vocabulary?.items ?? const [];
  List<VocabularyWord> get vocabularyWords => _vocabulary?.words ?? const [];
  Set<String> get favoriteWordIds =>
      UnmodifiableSetView<String>(_favoriteWordIds);
  List<VocabularyWord> get favoriteWords {
    final List<VocabularyWord> words = _favoriteWordIds
        .map((String id) => _vocabularyWordsById[id])
        .whereType<VocabularyWord>()
        .toList();
    words.sort(
      (VocabularyWord a, VocabularyWord b) =>
          a.term.toLowerCase().compareTo(b.term.toLowerCase()),
    );
    return words;
  }

  List<CustomDeck> get customDecks {
    final List<CustomDeck> decks = _customDecks.values.toList();
    decks.sort((CustomDeck a, CustomDeck b) {
      final int byDate = a.createdAt.compareTo(b.createdAt);
      if (byDate != 0) return byDate;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return decks;
  }

  Set<String> get completedKeys =>
      UnmodifiableSetView<String>(_completedItems.keys.toSet());
  Map<SrsStage, int> get srsStageCounts {
    final Map<SrsStage, int> counts = <SrsStage, int>{
      for (final SrsStage stage in SrsStage.values) stage: 0,
    };
    for (final SrsCardProgress progress in _srsProgress.values) {
      counts[progress.stage] = (counts[progress.stage] ?? 0) + 1;
    }
    return counts;
  }

  int get trackedSrsWordCount => _srsProgress.length;
  Iterable<SrsCardProgress> get _due {
    final now = DateTime.now();
    return _srsProgress.values.where((item) => !item.dueAt.isAfter(now));
  }

  int get dueSrsWordCount => _due.length;
  List<SrsCardProgress> get dueSrsProgress =>
      _due.toList()..sort((SrsCardProgress a, SrsCardProgress b) {
        final int byDue = a.dueAt.compareTo(b.dueAt);
        if (byDue != 0) return byDue;
        return a.cardId.compareTo(b.cardId);
      });
  int get consecutiveDaysStreak {
    final Set<DateTime> completionDays = _completedItems.values
        .map(DateTime.tryParse)
        .whereType<DateTime>()
        .map((DateTime value) {
          final DateTime local = value.toLocal();
          return DateTime(local.year, local.month, local.day);
        })
        .toSet();

    if (completionDays.isEmpty) return 0;

    DateTime current = _today();
    int streak = 0;

    while (completionDays.contains(current)) {
      streak += 1;
      current = current.subtract(const Duration(days: 1));
    }

    return streak;
  }

  Map<String, String>? lookupMeaning(String term) =>
      _vocabularyWordsById[normalizeTerm(term)]?.translations;
  String? resolveMeaning(String term, String language) {
    final normalized = normalizeTerm(term);
    if (_meaningLanguage != language) {
      _meaningLanguage = language;
      _meanings.clear();
    }
    // The reader also queries arbitrary pasted text. Bound negative entries
    // and clear the cache as soon as the underlying vocabulary changes.
    if (_meanings.length >= 512 && !_meanings.containsKey(normalized)) {
      _meanings.clear();
    }
    return _meanings.putIfAbsent(
      normalized,
      () => _resolve(normalized, language),
    );
  }

  String? _resolve(String normalized, String language) {
    String? pick(Map<String, String>? source, String key) {
      final String? value = source?[key]?.trim();
      return value == null || value.isEmpty ? null : value;
    }

    final List<String> fallbackOrder = <String>[
      language,
      'es',
      'en',
      'pt',
      'it',
      'fr',
      'de',
      'ca',
      'ru',
      'zh',
      'ja',
      'ko',
    ];

    for (final String candidate in _meaningCandidates(normalized)) {
      final Map<String, String>? override = _glossaryOverrides[candidate];
      final meaning = _vocabularyWordsById[candidate]?.translations;
      if (meaning == null && override == null) continue;
      for (final String key in fallbackOrder) {
        final String? overrideValue = pick(override, key);
        if (overrideValue != null) return overrideValue;
        final String? vocabValue = pick(meaning, key);
        if (vocabValue != null) return vocabValue;
      }
    }

    return null;
  }

  Iterable<String> _meaningCandidates(String normalized) sync* {
    if (normalized.isEmpty) return;

    final Set<String> candidates = <String>{normalized};
    if (normalized.endsWith('es') && normalized.length > 2) {
      candidates.add(normalized.substring(0, normalized.length - 2));
    }
    if (normalized.endsWith('s') && normalized.length > 1) {
      candidates.add(normalized.substring(0, normalized.length - 1));
    }

    if (!normalized.endsWith('r')) {
      candidates.add('${normalized}r');
    }
    for (final String suffix in const <String>['va', 'ra', 'te']) {
      if (normalized.endsWith(suffix) && normalized.length > suffix.length) {
        candidates.add(
          '${normalized.substring(0, normalized.length - suffix.length)}r',
        );
      }
    }

    yield* candidates;
  }

  VocabularyWord? vocabularyWordForTerm(String term) =>
      _vocabularyWordsById[normalizeTerm(term)];

  bool isFavoriteWord(String term) =>
      _favoriteWordIds.contains(normalizeTerm(term));

  bool toggleFavoriteWord(String term) {
    final String wordId = normalizeTerm(term);
    if (wordId.isEmpty) return false;

    final bool isNowFavorite;
    if (_favoriteWordIds.remove(wordId)) {
      isNowFavorite = false;
    } else {
      _favoriteWordIds.add(wordId);
      isNowFavorite = true;
    }
    _prefs?.setStringList(
      _favoriteWordsStorageKey,
      _favoriteWordIds.toList()..sort(),
    );
    notifyListeners();
    return isNowFavorite;
  }

  CustomDeck? customDeckById(String deckId) => _customDecks[deckId];

  List<VocabularyWord> wordsForCustomDeck(String deckId) {
    final CustomDeck? deck = _customDecks[deckId];
    if (deck == null) return const <VocabularyWord>[];
    return deck.wordIds
        .map((String id) => _vocabularyWordsById[id])
        .whereType<VocabularyWord>()
        .toList();
  }

  String createCustomDeck(String name) {
    final String trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Le nomine non pote esser vacue');
    }
    final DateTime now = DateTime.now();
    final String id = 'custom-${now.microsecondsSinceEpoch}';
    _customDecks[id] = CustomDeck(
      id: id,
      name: trimmedName,
      wordIds: const <String>[],
      createdAt: now,
    );
    _persistCustomDecks();
    notifyListeners();
    return id;
  }

  void deleteCustomDeck(String deckId) {
    if (_customDecks.remove(deckId) == null) return;
    _persistCustomDecks();
    notifyListeners();
  }

  void addWordToCustomDeck(String deckId, String term) {
    final CustomDeck? deck = _customDecks[deckId];
    final String wordId = normalizeTerm(term);
    if (deck == null || wordId.isEmpty || deck.wordIds.contains(wordId)) return;
    _customDecks[deckId] = deck.copyWith(
      wordIds: <String>[...deck.wordIds, wordId],
    );
    _persistCustomDecks();
    notifyListeners();
  }

  void removeWordFromCustomDeck(String deckId, String term) {
    final CustomDeck? deck = _customDecks[deckId];
    final String wordId = normalizeTerm(term);
    if (deck == null || !deck.wordIds.contains(wordId)) return;
    _customDecks[deckId] = deck.copyWith(
      wordIds: deck.wordIds.where((String id) => id != wordId).toList(),
    );
    _persistCustomDecks();
    notifyListeners();
  }

  List<Map<String, String>> lessonItems(String slug) =>
      _vocabulary?.lessons[slug] ?? const <Map<String, String>>[];

  List<ExportableVocabCard> exportableCardsForSlug(String slug) =>
      _vocabulary?.cardsBySlug[slug] ?? const <ExportableVocabCard>[];
  ExportableVocabCard? exportableCardById(String cardId) =>
      _vocabulary?.reviewCard(_wordIdFromCard(cardId)) ??
      _vocabulary?.cardsById[cardId];

  List<ExportableVocabCard> exportableCardsForLevels(Set<String> levelSlugs) {
    return exportableCards
        .where(
          (ExportableVocabCard card) => levelSlugs.contains(card.levelSlug),
        )
        .toList();
  }

  SrsCardProgress? srsProgressForCard(String cardId) =>
      _srsProgress[_canonicalSrsCardId(cardId)];

  SrsCardProgress? srsProgressForSlugTerm(String slug, String term) {
    return _srsProgress[_srsCardIdForTerm(term)];
  }

  ExportableVocabCard? srsCardForSlugTerm(String slug, String term) {
    return _vocabulary?.cardsById['$slug:${term.trim().toLowerCase()}'] ??
        _vocabulary?.reviewCard(normalizeTerm(term));
  }

  List<String> srsCardIdsForTerms(Iterable<String> terms) {
    return terms
        .map(normalizeTerm)
        .where(_vocabularyWordsById.containsKey)
        .map((id) => 'word:$id')
        .toSet()
        .toList();
  }

  Future<void> initialize() async {
    _currentUser = Supabase.instance.client.auth.currentUser;
    _prefs = await SharedPreferences.getInstance();
    _selectedLanguage =
        _prefs?.getString('selected_language') ?? _selectedLanguage;
    _darkMode = _prefs?.getBool('dark_mode') ?? true;
    _themeModeNotifier.value = themeMode;
    _loadDeckLibrary();
    final prefs = _prefs!;
    // Older builds persisted these fields locally. Keep the migration, but
    // don't write to preferences on every launch or every completed lesson.
    for (final key in ['completed_items', 'srs_progress']) {
      if (prefs.containsKey(key)) await prefs.remove(key);
    }
    if ((prefs.getInt('completion_storage_version') ?? 0) <
        _completionStorageVersion) {
      await prefs.setInt(
        'completion_storage_version',
        _completionStorageVersion,
      );
    }
    _completedItems.clear();
    _srsProgress.clear();
    _registeredSlugs.clear();

    if (_currentUser != null) {
      await _loadProgressFromRemote();
    }

    _authSubscription?.cancel();
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((
      AuthState data,
    ) {
      unawaited(
        _handleAuthStateChange(data.session?.user).catchError((Object error) {
          debugPrint('Could not load progress: $error');
        }),
      );
    });
  }

  Future<void> loadVocab() async {
    if (vocabLoaded) return;
    final Future<void> inFlight = _loadVocabFuture ??= _loadVocabInternal();
    try {
      await inFlight;
    } finally {
      if (identical(_loadVocabFuture, inFlight)) {
        _loadVocabFuture = null;
      }
    }
  }

  Future<void> _loadVocabInternal() async {
    _vocabulary = await VocabularyData.load();
    _meanings.clear();
    notifyListeners();
  }

  void setSelectedLanguage(String language) {
    if (_selectedLanguage == language) return;
    _selectedLanguage = language;
    _prefs?.setString('selected_language', language);
    notifyListeners();
  }

  void toggleDarkMode() {
    _darkMode = !_darkMode;
    _themeModeNotifier.value = themeMode;
    _prefs?.setBool('dark_mode', _darkMode);
    notifyListeners();
  }

  void markCompleted(String key) {
    final String timestamp = DateTime.now().toIso8601String();
    _completedItems[key] = timestamp;
    final String slug = _slugFromCompletionKey(key);
    _registerVocabularySeen(slug);
    _scheduleProgressSync();
    notifyListeners();
  }

  void clearCompleted(String key) {
    if (_completedItems.remove(key) == null) return;
    _scheduleProgressSync();
    notifyListeners();
  }

  bool isCompleted(String key) => _completedItems.containsKey(key);

  String? completionDate(String key) => _completedItems[key];

  void registerVocabularySeen(String slug) {
    if (!_registerVocabularySeen(slug)) return;
    _scheduleProgressSync();
    notifyListeners();
  }

  bool _registerVocabularySeen(String slug) {
    if (lessonItems(slug).isEmpty || !_registeredSlugs.add(slug)) return false;
    final List<String> cardIds = srsCardIdsForTerms(
      lessonItems(slug).map((Map<String, String> item) => item['term'] ?? ''),
    );
    final DateTime now = DateTime.now();
    bool changed = false;
    for (final String cardId in cardIds) {
      if (_srsProgress.containsKey(cardId)) continue;
      _srsProgress[cardId] = SrsCardProgress(
        cardId: cardId,
        stage: SrsStage.newWord,
        intervalDays: 0,
        ease: 2.3,
        successCount: 0,
        failureCount: 0,
        dueAt: now,
        seenAt: now,
        updatedAt: now,
      );
      changed = true;
    }
    return changed;
  }

  void recordSrsReview(String cardId, {required bool success}) {
    final ExportableVocabCard? card = exportableCardById(cardId);
    if (card == null) return;
    final String globalCardId = _srsCardIdForTerm(card.term);
    final DateTime now = DateTime.now();
    final SrsCardProgress current =
        _srsProgress[globalCardId] ??
        SrsCardProgress(
          cardId: globalCardId,
          stage: SrsStage.newWord,
          intervalDays: 0,
          ease: 2.3,
          successCount: 0,
          failureCount: 0,
          dueAt: now,
          seenAt: now,
          updatedAt: now,
        );
    final SrsCardProgress next = success
        ? _advanceSrsCard(current, now)
        : _resetSrsCard(current, now);
    _srsProgress[globalCardId] = next;
    _scheduleProgressSync();
    notifyListeners();
  }

  void recordSrsReviewForSlugTerm(
    String slug,
    String term, {
    required bool success,
  }) {
    final ExportableVocabCard? card = srsCardForSlugTerm(slug, term);
    if (card == null) return;
    _registerVocabularySeen(slug);
    recordSrsReview(card.id, success: success);
  }

  Future<void> signInWithEmailOtp(String email) async {
    await Supabase.instance.client.auth.signInWithOtp(email: email);
  }

  Future<void> verifyEmailOtp({
    required String email,
    required String token,
  }) async {
    await Supabase.instance.client.auth.verifyOTP(
      email: email,
      token: token,
      type: OtpType.email,
    );
    // Verification also emits an auth event. Join the same progress load.
    await _handleAuthStateChange(Supabase.instance.client.auth.currentUser);
  }

  Future<void> signOut() async {
    final auth = Supabase.instance.client.auth;
    final owner = auth.currentUser?.id;
    // Give the last review time to sync without blocking logout offline.
    await _sync.flush().timeout(const Duration(seconds: 5), onTimeout: () {});
    if (auth.currentUser?.id == owner) await auth.signOut();
  }

  Future<void> deleteCurrentAccount() async {
    if (_currentUser == null) {
      throw StateError('No authenticated user');
    }

    final FunctionResponse response = await Supabase.instance.client.functions
        .invoke('delete-account', method: HttpMethod.post);

    if (response.status != 200) {
      final Object? data = response.data;
      final String message = data is Map && data['error'] != null
          ? data['error'].toString()
          : 'Delete account failed';
      throw Exception(message);
    }

    await Supabase.instance.client.auth.signOut();
    await _clearLocalUserData();
    _currentUser = null;
    notifyListeners();
  }

  static String normalizeTerm(String input) => normalizeVocabularyTerm(input);

  static String _srsCardIdForTerm(String term) => 'word:${normalizeTerm(term)}';

  static String _canonicalSrsCardId(String cardId) =>
      'word:${_wordIdFromCard(cardId)}';
  static String _wordIdFromCard(String cardId) {
    final String trimmed = cardId.trim();
    final int separator = trimmed.indexOf(':');
    return normalizeTerm(
      separator < 0 ? trimmed : trimmed.substring(separator + 1),
    );
  }

  SrsCardProgress _advanceSrsCard(SrsCardProgress current, DateTime now) {
    final int successes = current.successCount + 1;
    final double ease = (current.ease + 0.12).clamp(1.4, 3.1);
    late final int intervalDays;
    late final SrsStage stage;

    if (successes == 1) {
      intervalDays = 1;
      stage = SrsStage.learning;
    } else if (successes == 2) {
      intervalDays = 3;
      stage = SrsStage.reviewing;
    } else {
      final int baseInterval = current.intervalDays <= 0
          ? 3
          : current.intervalDays;
      intervalDays = (baseInterval * ease).round().clamp(baseInterval + 1, 180);
      stage = intervalDays >= 14 || successes >= 5
          ? SrsStage.mastered
          : SrsStage.reviewing;
    }

    return current.copyWith(
      stage: stage,
      intervalDays: intervalDays,
      ease: ease,
      successCount: successes,
      dueAt: now.add(Duration(days: intervalDays)),
      updatedAt: now,
      lastReviewedAt: now,
    );
  }

  SrsCardProgress _resetSrsCard(SrsCardProgress current, DateTime now) {
    final double ease = (current.ease - 0.18).clamp(1.3, 3.1);
    return current.copyWith(
      stage: SrsStage.learning,
      intervalDays: 0,
      ease: ease,
      failureCount: current.failureCount + 1,
      dueAt: now.add(const Duration(minutes: 15)),
      updatedAt: now,
      lastReviewedAt: now,
    );
  }

  DateTime _today() {
    final DateTime now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  Future<void> _handleAuthStateChange(User? nextUser) {
    final previous = _currentUser;
    _currentUser = nextUser;
    if (previous?.id == nextUser?.id) {
      if (!identical(previous, nextUser)) notifyListeners();
      return _accountChange ?? Future<void>.value();
    }
    final owner = nextUser?.id;
    return _accountChange = _switchAccount(owner).whenComplete(() {
      if (_currentUser?.id == owner) _accountChange = null;
    });
  }

  Future<void> _switchAccount(String? owner) async {
    await _clearLocalUserData();
    if (_currentUser?.id != owner) return;
    if (owner == null) {
      notifyListeners();
    } else {
      await _loadProgressFromRemote();
    }
  }

  Future<void> _loadProgressFromRemote() async {
    final owner = _currentUser?.id;
    if (owner == null) return;

    final PostgrestMap? row = await Supabase.instance.client
        .from('progress')
        .select('data')
        .eq('user_id', owner)
        .maybeSingle();
    if (_currentUser?.id != owner) return;

    final Map<String, dynamic> progress =
        (row?['data'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    final Map<String, dynamic> lessons =
        (progress['lessons'] as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};
    final Map<String, dynamic> srs =
        (progress['srs'] as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};
    final Map<String, String> merged = <String, String>{};
    lessons.forEach((String slug, dynamic value) {
      if (value is! Map) return;
      if (value['completed'] != true) return;
      final String key = _completionKeyFromSlug(slug);
      merged[key] = value['last_done']?.toString() ?? _todayIso();
    });
    _completedItems
      ..clear()
      ..addAll(merged);
    final Map<String, SrsCardProgress> mergedSrs = <String, SrsCardProgress>{};
    bool migratedLegacySrs = false;
    srs.forEach((String cardId, dynamic value) {
      if (value is! Map) return;
      final String globalCardId = _canonicalSrsCardId(cardId);
      migratedLegacySrs = migratedLegacySrs || globalCardId != cardId;
      final SrsCardProgress candidate = SrsCardProgress.fromJson(
        cardId,
        value.cast<String, dynamic>(),
      ).copyWith(cardId: globalCardId);
      final SrsCardProgress? existing = mergedSrs[globalCardId];
      if (existing == null ||
          candidate.updatedAt.isAfter(existing.updatedAt) ||
          (candidate.updatedAt == existing.updatedAt &&
              candidate.successCount > existing.successCount)) {
        mergedSrs[globalCardId] = candidate;
      }
    });
    _registeredSlugs.clear();
    _srsProgress
      ..clear()
      ..addAll(mergedSrs);
    if (migratedLegacySrs) {
      _scheduleProgressSync();
    }
    notifyListeners();
  }

  void _scheduleProgressSync() {
    final owner = _currentUser?.id;
    if (owner != null) _sync.schedule(owner);
  }

  Future<void> _syncProgressToRemote(String owner) async {
    if (_currentUser?.id != owner) return;
    final lessons = <String, dynamic>{};
    String? lastDate;
    for (final entry in _completedItems.entries) {
      final day = _dateOnly(entry.value);
      if (lastDate == null || day.compareTo(lastDate) > 0) lastDate = day;
      lessons[_slugFromCompletionKey(entry.key)] = {
        'completed': true,
        'last_done': day,
      };
    }
    final streak = consecutiveDaysStreak;
    final Map<String, dynamic> srs = <String, dynamic>{};
    _srsProgress.forEach((String key, SrsCardProgress value) {
      srs[key] = value.toJson();
    });

    await Supabase.instance.client.from('progress').upsert(<String, dynamic>{
      'user_id': owner,
      'data': <String, dynamic>{
        'lessons': lessons,
        'srs': srs,
        'streak': <String, dynamic>{
          'current': streak,
          'best': streak,
          'last_study_date': lastDate,
        },
      },
    }, onConflict: 'user_id');
  }

  void _loadDeckLibrary() {
    _favoriteWordIds
      ..clear()
      ..addAll(
        (_prefs?.getStringList(_favoriteWordsStorageKey) ?? const <String>[])
            .map(normalizeTerm)
            .where((String id) => id.isNotEmpty),
      );

    _customDecks.clear();
    final String? encodedDecks = _prefs?.getString(_customDecksStorageKey);
    if (encodedDecks == null || encodedDecks.trim().isEmpty) return;

    try {
      final dynamic decoded = jsonDecode(encodedDecks);
      if (decoded is! List<dynamic>) return;
      for (final dynamic value in decoded) {
        if (value is! Map<String, dynamic>) continue;
        final CustomDeck deck = CustomDeck.fromJson(value);
        if (deck.id.isEmpty || deck.name.trim().isEmpty) continue;
        _customDecks[deck.id] = deck;
      }
    } on FormatException {
      _customDecks.clear();
    }
  }

  void _persistCustomDecks() {
    _prefs?.setString(
      _customDecksStorageKey,
      jsonEncode(customDecks.map((CustomDeck deck) => deck.toJson()).toList()),
    );
  }

  Future<void> _clearLocalUserData() async {
    _sync.cancelPending();
    _registeredSlugs.clear();
    _completedItems.clear();
    _srsProgress.clear();
    _favoriteWordIds.clear();
    _customDecks.clear();
    for (final key in [
      'completed_items',
      'srs_progress',
      _favoriteWordsStorageKey,
      _customDecksStorageKey,
    ]) {
      if (_prefs?.containsKey(key) == true) await _prefs!.remove(key);
    }
  }

  String _todayIso() => _today().toIso8601String();

  String _dateOnly(String isoDate) {
    final DateTime parsed =
        DateTime.tryParse(isoDate)?.toLocal() ?? DateTime.now();
    final String month = parsed.month.toString().padLeft(2, '0');
    final String day = parsed.day.toString().padLeft(2, '0');
    return '${parsed.year}-$month-$day';
  }

  String _slugFromCompletionKey(String key) => key.split(':').last;

  String _completionKeyFromSlug(String slug) {
    for (final CourseLevel level in courseLevels) {
      for (final CourseSection section in level.sections) {
        for (final CourseItemRef item in section.items) {
          if (item.slug != slug) continue;
          switch (item.kind) {
            case CourseItemKind.lesson:
            case CourseItemKind.vocabulary:
              return 'lesson:$slug';
            case CourseItemKind.reading:
              return 'reading:$slug';
            case CourseItemKind.appendix:
              return 'appendix:$slug';
          }
        }
      }
    }
    return 'lesson:$slug';
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _themeModeNotifier.dispose();
    super.dispose();
  }
}

class AppStateScope extends InheritedNotifier<AppController> {
  const AppStateScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) {
    final AppStateScope? scope = context
        .dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'AppStateScope not found in context');
    return scope!.notifier!;
  }
}
