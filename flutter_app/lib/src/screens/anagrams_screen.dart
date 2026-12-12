import 'dart:math';

import 'package:flutter/material.dart';

import '../models/game_word.dart';
import '../services/random_sample.dart';
import '../theme/app_theme.dart';
import '../widgets/game_result.dart';

class AnagramsScreen extends StatefulWidget {
  const AnagramsScreen({super.key, required this.words});

  final List<GameWord> words;

  @override
  State<AnagramsScreen> createState() => _AnagramsScreenState();
}

class _AnagramsScreenState extends State<AnagramsScreen> {
  final _random = Random();
  late List<GameWord> _round;
  final _scores = <bool>[];
  late List<String> _letters;
  // A tile is identified by its position, even when two letters are identical.
  final _picked = <int>[];
  bool _assisted = false;

  GameWord get _word => _round[_scores.length];
  String get _answer => _word.term.toUpperCase();

  int get _prefix {
    final target = _answer;
    for (var i = 0; i < _picked.length; i++) {
      if (_letters[_picked[i]] != target[i]) return i;
    }
    return _picked.length;
  }

  bool get _full => _picked.length == _letters.length;
  bool get _solved => _full && _prefix == _letters.length;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _scores.clear();
    _round = sampleWithoutReplacement(widget.words, 5, _random)
      ..sort((a, b) => a.term.length.compareTo(b.term.length));
    _prepare();
  }

  void _prepare() {
    _picked.clear();
    _assisted = false;
    _letters = _answer.split('')..shuffle(_random);
    if (_letters.join() == _answer) _letters.add(_letters.removeAt(0));
  }

  void _pick(int tile) {
    if (_full || _picked.contains(tile)) return;
    setState(() {
      _picked.add(tile);
      if (_full && !_solved) _assisted = true;
    });
  }

  void _hint() {
    if (_solved) return;
    setState(() {
      _assisted = true;
      // Preserve the correct prefix, returning misplaced tiles to the rack.
      final next = _prefix;
      _picked.length = next;
      final letter = _answer[next];
      _picked.add(
        Iterable<int>.generate(
          _letters.length,
        ).firstWhere((i) => !_picked.contains(i) && _letters[i] == letter),
      );
    });
  }

  void _advance() {
    if (_scores.length == _round.length || !_solved) return;
    setState(() {
      _scores.add(!_assisted);
      if (_scores.length < _round.length) _prepare();
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? const Color(0xFFCFB6FF) : const Color(0xFF6632AC);
    final success = AppTheme.successBannerText(context);
    final theme = Theme.of(context).textTheme;
    if (_scores.length == _round.length) {
      return GameResult(
        score: _scores.where((s) => s).length,
        total: _round.length,
        caption: 'Parolas correcte al prime tentativa sin adjuta',
        onReplay: () => setState(_start),
        details: Column(
          children: [
            for (final (i, word) in _round.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      _scores[i]
                          ? Icons.check_circle_rounded
                          : Icons.school_rounded,
                      color: _scores[i] ? success : accent,
                      size: 20,
                      semanticLabel: _scores[i] ? 'Sin adjuta' : 'Con practica',
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(word.term, style: theme.titleMedium)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(word.meaning, textAlign: TextAlign.end),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    final prefix = _prefix;
    final solved = prefix == _letters.length;
    final wrong = _full && !solved;
    final error = Theme.of(context).colorScheme.error;
    final count = _letters.length;
    final color = solved
        ? success
        : wrong
        ? error
        : accent;
    return ScholaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Parola ${_scores.length + 1} / ${_round.length}',
                  style: theme.labelLarge?.copyWith(color: accent),
                ),
              ),
              for (var i = 0; i < _round.length; i++)
                Container(
                  margin: const EdgeInsets.only(left: 5),
                  width: 17,
                  height: 7,
                  decoration: BoxDecoration(
                    color: i < _scores.length
                        ? (_scores[i] ? success : accent.withValues(alpha: .5))
                        : i == _scores.length
                        ? accent
                        : AppTheme.borderColor(context),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Ordina le litteras pro formar le parola in Interlingua.',
            textAlign: TextAlign.center,
            style: theme.bodyMedium?.copyWith(
              color: AppTheme.mutedTextColor(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _word.meaning,
            key: const Key('anagram-meaning'),
            textAlign: TextAlign.center,
            style: theme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 18),
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: count * 52.0),
              child: Row(
                spacing: 4,
                children: [
                  for (var i = 0; i < count; i++)
                    Expanded(
                      child: _Slot(
                        key: ValueKey('anagram-slot-$i'),
                        color: wrong && i != prefix ? accent : color,
                        current: i == _picked.length,
                        letter: i < _picked.length
                            ? _letters[_picked[i]]
                            : null,
                        onRemove: i < _picked.length && !solved
                            ? () => setState(() => _picked.removeAt(i))
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (!solved) ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final columns = ((width + 8) ~/ 56).clamp(1, count);
                final rows = (count / columns).ceil();
                final perRow = (count / rows).ceil();
                final size = min(58.0, (width - 8 * (perRow - 1)) / perRow);
                return Column(
                  spacing: 10,
                  children: [
                    for (var row = 0; row < rows; row++)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 8,
                        children: [
                          for (
                            var i = row * perRow;
                            i < min(count, (row + 1) * perRow);
                            i++
                          )
                            SizedBox(
                              width: size,
                              height: 54,
                              child: _LetterButton(
                                key: ValueKey('anagram-letter-$i'),
                                letter: _letters[i],
                                onTap: _picked.contains(i)
                                    ? null
                                    : () => _pick(i),
                              ),
                            ),
                        ],
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                IconButton(
                  key: const Key('anagram-reset'),
                  tooltip: 'Vacuar',
                  onPressed: _picked.isEmpty
                      ? null
                      : () => setState(_picked.clear),
                  icon: const Icon(Icons.restart_alt_rounded),
                ),
                OutlinedButton.icon(
                  key: const Key('anagram-hint'),
                  style: OutlinedButton.styleFrom(foregroundColor: accent),
                  onPressed: _hint,
                  icon: const Icon(Icons.lightbulb_outline_rounded, size: 19),
                  label: const Text('Indicio'),
                ),
                IconButton(
                  key: const Key('anagram-undo'),
                  tooltip: 'Remover le ultime littera',
                  onPressed: _picked.isEmpty
                      ? null
                      : () => setState(_picked.removeLast),
                  icon: const Icon(Icons.backspace_outlined),
                ),
              ],
            ),
          ],
          if (_assisted || solved) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                solved
                    ? (_assisted ? 'Ben facite!' : 'Correcte sin adjuta!')
                    : wrong
                    ? 'Revisa le littera numero ${prefix + 1}.'
                    : 'Continua. Tu pote usar un indicio.',
                key: const Key('anagram-feedback'),
                textAlign: TextAlign.center,
                style: theme.titleSmall?.copyWith(color: color),
              ),
            ),
          ],
          if (solved) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              key: const Key('anagram-next'),
              onPressed: _advance,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(
                _scores.length + 1 == _round.length
                    ? 'Vider resultato'
                    : 'Parola sequente',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({
    super.key,
    required this.color,
    required this.current,
    required this.letter,
    required this.onRemove,
  });

  final Color color;
  final bool current;
  final String? letter;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final active = current || letter != null;
    return Material(
      color: color.withValues(alpha: letter == null ? .05 : .14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(color: color.withValues(alpha: active ? .70 : .26)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onRemove,
        child: SizedBox(
          height: 48,
          child: Center(
            child: letter == null
                ? Container(
                    width: 12,
                    height: 2,
                    color: color.withValues(alpha: current ? .9 : .25),
                  )
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      letter!,
                      semanticsLabel: onRemove == null
                          ? letter
                          : 'Remover $letter',
                      style: TextStyle(
                        fontSize: 22,
                        color: color,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _LetterButton extends StatelessWidget {
  const _LetterButton({super.key, required this.letter, required this.onTap});
  final String letter;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(12);
    final bevel = dark ? const Color(0xFF7656BD) : const Color(0xFF46218F);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: onTap == null ? AppTheme.borderColor(context) : bevel,
        borderRadius: radius,
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: onTap == null ? 1 : 4),
        child: FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(borderRadius: radius),
            backgroundColor: dark
                ? const Color(0xFFC4ABFF)
                : const Color(0xFF7547CC),
            foregroundColor: dark ? const Color(0xFF281445) : Colors.white,
            disabledBackgroundColor: AppTheme.surfaceVariant(context),
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              letter,
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ),
    );
  }
}
