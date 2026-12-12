class VocabSearchResult {
  const VocabSearchResult({required this.term, required this.translation});

  final String term;
  final String translation;
}

/// A language-specific snapshot. Normalize once, not per keystroke.
class VocabSearchIndex {
  VocabSearchIndex(List<Map<String, String>> items, String language) {
    final unique = <String, _SearchEntry>{};
    for (final item in items) {
      final term = (item['term'] ?? '').trim();
      final translation = (item[language] ?? item['es'] ?? '').trim();
      if (term.isEmpty || translation.isEmpty) continue;
      final key = '${term.toLowerCase()}|${translation.toLowerCase()}';
      unique.putIfAbsent(
        key,
        () => _SearchEntry(
          VocabSearchResult(term: term, translation: translation),
        ),
      );
    }
    _entries = unique.values.toList();
  }

  late final List<_SearchEntry> _entries;
  // Retain only the small result lists shown while typing / backspacing.
  // Do not retain large pasted strings or a caller's full-catalog results.
  final _recent = <(String, int), List<VocabSearchResult>>{};

  List<VocabSearchResult> search(String query, {int limit = 8}) {
    if (query.trim().isEmpty || limit <= 0) return const [];
    final normalized = _normalizeSearch(query);
    final key = (normalized, limit);
    final cacheable = normalized.length <= 64 && limit <= 16;
    if (cacheable) {
      final previous = _recent.remove(key);
      if (previous != null) return _recent[key] = previous;
    }
    final matches = <_SearchEntry>[];
    for (final entry in _entries) {
      final termAt = entry.term.indexOf(normalized);
      final translationAt = termAt == 0
          ? -1
          : entry.translation.indexOf(normalized);
      if (termAt == -1 && translationAt == -1) continue;
      entry.starts = termAt == 0 || translationAt == 0;
      matches.add(entry);
    }
    // Preserve input order and the original comparator, including ties.
    matches.sort((a, b) {
      if (a.starts != b.starts) return a.starts ? -1 : 1;
      return a.result.term.compareTo(b.result.term);
    });
    final result = List<VocabSearchResult>.unmodifiable(
      matches.take(limit).map((entry) => entry.result),
    );
    if (cacheable) {
      if (_recent.length == 32) _recent.remove(_recent.keys.first);
      _recent[key] = result;
    }
    return result;
  }
}

class _SearchEntry {
  _SearchEntry(this.result)
    : term = _normalizeSearch(result.term),
      translation = _normalizeSearch(result.translation);

  bool starts = false;
  final VocabSearchResult result;
  final String term;
  final String translation;
}

final _punctuation = RegExp(r'[^\w\s]', unicode: true);
final _whitespace = RegExp(r'\s+');

final _plainTerm = RegExp(r'^[a-z0-9_]+$');
final _accented = RegExp('[áéíóúüñ]');
const _fold = {
  'á': 'a',
  'é': 'e',
  'í': 'i',
  'ó': 'o',
  'ú': 'u',
  'ü': 'u',
  'ñ': 'n',
};

String _normalizeSearch(String value) {
  final lower = value.toLowerCase();
  if (_plainTerm.hasMatch(lower)) return lower;
  final folded = lower.replaceAllMapped(_accented, (match) => _fold[match[0]]!);
  return folded
      .replaceAll(_punctuation, ' ')
      .replaceAll(_whitespace, ' ')
      .trim();
}
