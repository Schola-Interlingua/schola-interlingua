import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/deck_models.dart';
import '../services/exportable_vocab_catalog.dart';
import 'content_seed.dart';

final _nonTermCharacters = RegExp(
  r'[^\wáéíóúüñàèìòùâêîôûäëïöç-]',
  unicode: true,
);

String normalizeVocabularyTerm(String input) =>
    input.replaceAll(_nonTermCharacters, '').toLowerCase();

/// Bundled, read-only data shared by the reader, practice and decks.
/// No progress, selected language or other user state lives here.
class VocabularyData {
  VocabularyData._(this.lessons);
  static Future<VocabularyData>? _loading;

  static Future<VocabularyData> load() =>
      _loading ??= _read().catchError((Object error) {
        _loading = null;
        throw error;
      });

  static Future<VocabularyData> _read() async {
    const path = 'assets/data/vocab.json';
    final raw = await rootBundle.loadString(path, cache: false);
    final data = jsonDecode(raw) as Map<String, dynamic>;
    return VocabularyData._(
      Map.unmodifiable({
        for (final entry in data.entries)
          entry.key: List<Map<String, String>>.unmodifiable(
            (entry.value as List).map(
              (row) => Map<String, String>.unmodifiable(row as Map),
            ),
          ),
      }),
    );
  }

  final Map<String, List<Map<String, String>>> lessons;
  late final List<Map<String, String>> items = List.unmodifiable(
    lessons.values.expand((group) => group),
  );

  // A search only needs the rows. Translation and deck indexes are separate
  // so first paint and a simple search do not allocate the entire SRS catalog.
  late final Map<String, VocabularyWord> byId = _indexWords();
  late final List<VocabularyWord> words = List.unmodifiable(
    byId.values.toList()
      ..sort((a, b) => a.term.toLowerCase().compareTo(b.term.toLowerCase())),
  );

  Map<String, VocabularyWord> _indexWords() {
    final words = <String, VocabularyWord>{};
    for (final row in items) {
      final term = row['term']!.trim();
      final id = normalizeVocabularyTerm(term);
      if (id.isEmpty) continue;
      words[id] = VocabularyWord(
        id: id,
        term: term,
        translations: Map.unmodifiable({
          for (final entry in row.entries)
            if (entry.key != 'term' && entry.value.isNotEmpty)
              entry.key: entry.value,
        }),
      );
    }
    for (final word in vocabMeanings.values) {
      final id = normalizeVocabularyTerm(word.term);
      words.putIfAbsent(
        id,
        () => VocabularyWord(
          id: id,
          term: word.term,
          translations: Map.unmodifiable(word.meanings),
        ),
      );
    }
    return Map.unmodifiable(words);
  }

  late final List<ExportableVocabCard> cards = List.unmodifiable(
    buildExportableVocabCatalog(lessons),
  );
  late final Map<String, ExportableVocabCard> cardsById = Map.unmodifiable({
    for (final card in cards) card.id: card,
  });
  late final Map<String, List<ExportableVocabCard>> cardsBySlug = _groupCards();

  Map<String, List<ExportableVocabCard>> _groupCards() {
    final grouped = <String, List<ExportableVocabCard>>{};
    for (final card in cards) {
      (grouped[card.sourceSlug] ??= []).add(card);
    }
    return Map.unmodifiable({
      for (final entry in grouped.entries)
        entry.key: List<ExportableVocabCard>.unmodifiable(entry.value),
    });
  }

  late final Map<String, ExportableVocabCard> _firstCourseCard = _indexCourse();
  Map<String, ExportableVocabCard> _indexCourse() {
    final first = <String, ExportableVocabCard>{};
    for (final card in cards) {
      first.putIfAbsent(normalizeVocabularyTerm(card.term), () => card);
    }
    return first;
  }

  final _reviewById = <String, ExportableVocabCard>{};
  ExportableVocabCard? reviewCard(String wordId) {
    final word = byId[wordId];
    if (word == null) return null;
    return _reviewById.putIfAbsent(wordId, () {
      final source = _firstCourseCard[wordId];
      return ExportableVocabCard(
        id: 'word:$wordId',
        term: word.term,
        translations: word.translations,
        levelSlug: source?.levelSlug ?? 'vocabulario',
        levelTitle: source?.levelTitle ?? 'Vocabulario',
        sourceSlug: source?.sourceSlug ?? 'vocabulario',
        sourceTitle: source?.sourceTitle ?? 'Vocabulario del app',
      );
    });
  }

  late final List<ExportableVocabCard> reviewCards = List.unmodifiable(
    words.map((w) => reviewCard(w.id)!),
  );
}
