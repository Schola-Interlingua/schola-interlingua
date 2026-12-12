/// A single Interlingua word paired with its translation in the active language.
class GameWord {
  const GameWord({required this.term, required this.meaning});
  final String term;
  final String meaning;

  /// Keep short, single-answer clues. An identical label anywhere on the
  /// board would let two different cards look like a valid match.
  static List<GameWord> fromVocabulary(
    List<Map<String, String>> rows,
    String language,
  ) {
    final simple = RegExp(r'^[a-z]{3,9}$');
    final ambiguous = RegExp(r'[,;:/.!?()\[\]|\n]');
    final labels = <String>{};
    final words = <GameWord>[];
    for (final row in rows) {
      final term = row['term']?.trim() ?? '';
      final meaning = row[language]?.trim() ?? '';
      if (!simple.hasMatch(term) ||
          term.split('').toSet().length < 2 ||
          meaning.isEmpty ||
          meaning.runes.length > 10 ||
          ambiguous.hasMatch(meaning)) {
        continue;
      }
      final key = meaning.toLowerCase();
      if (key == term || labels.contains(key) || labels.contains(term)) {
        continue;
      }
      labels.addAll([term, key]);
      words.add(GameWord(term: term, meaning: meaning));
    }
    return List.unmodifiable(words);
  }
}
