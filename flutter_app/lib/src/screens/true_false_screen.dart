import 'dart:math';

import 'package:flutter/material.dart';

import '../models/game_word.dart';
import '../services/random_sample.dart';
import '../theme/app_theme.dart';
import '../widgets/game_result.dart';

class TrueFalseScreen extends StatefulWidget {
  const TrueFalseScreen({super.key, required this.words});

  final List<GameWord> words;

  @override
  State<TrueFalseScreen> createState() => _TrueFalseScreenState();
}

typedef _Pair = ({GameWord word, String proposal});

class _TrueFalseScreenState extends State<TrueFalseScreen> {
  static const _count = 8;
  final _random = Random();
  late List<_Pair> _pairs;
  final _answers = <bool>[];
  int _index = 0;
  int _streak = 0;
  int _best = 0;

  @override
  void initState() {
    super.initState();
    _newRound();
  }

  void _newRound() {
    // Four distractors come from outside the eight question words, so no
    // translation is repeated and one card never gives away another.
    final pool = sampleWithoutReplacement(widget.words, _count + 4, _random);
    _pairs = [
      for (var i = 0; i < _count; i++)
        (word: pool[i], proposal: pool[i < 4 ? i : i + 4].meaning),
    ]..shuffle(_random);
    _answers.clear();
    _index = _streak = _best = 0;
  }

  void _choose(_Pair pair, bool choice) {
    // Swipes finish asynchronously. Never count one after another input.
    if (!mounted ||
        _answers.length != _index ||
        _index == _count ||
        _pairs[_index] != pair) {
      return;
    }
    final correct = choice == (pair.proposal == pair.word.meaning);
    setState(() {
      _answers.add(correct);
      _streak = correct ? _streak + 1 : 0;
      _best = max(_best, _streak);
    });
  }

  Widget _result() {
    final missed = [
      for (var i = 0; i < _count; i++)
        if (!_answers[i]) _pairs[i].word,
    ];
    return GameResult(
      score: _count - missed.length,
      total: _count,
      caption: 'Melior serie · $_best',
      onReplay: () => setState(_newRound),
      details: missed.isEmpty
          ? null
          : Column(
              spacing: 6,
              children: [
                const Text(
                  'A repassar',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                for (final word in missed)
                  Text(
                    '${word.term} → ${word.meaning}',
                    textAlign: TextAlign.center,
                  ),
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_index == _count) return _result();
    final pair = _pairs[_index];
    final answered = _answers.length > _index;
    final valid = pair.word.meaning == pair.proposal;
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final green = dark ? const Color(0xFF6FE4BD) : const Color(0xFF007455);
    final coral = dark ? const Color(0xFFFFA398) : const Color(0xFFBB4037);
    final accent = answered
        ? (_answers.last ? green : coral)
        : AppTheme.interactiveTextColor(context);

    Widget option(bool value) {
      final color = value ? green : coral;
      return Expanded(
        child: FilledButton.icon(
          key: ValueKey('tf-$value'),
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: dark ? AppTheme.darkBackground : Colors.white,
            minimumSize: const Size(0, 54),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          ),
          onPressed: () => _choose(pair, value),
          icon: Icon(value ? Icons.check_rounded : Icons.close_rounded),
          label: Text(
            value ? 'Ver' : 'False',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }

    Widget swipeTarget(bool value) {
      final color = value ? green : coral;
      return Container(
        decoration: BoxDecoration(
          color: color.withValues(alpha: .15),
          borderRadius: BorderRadius.circular(20),
        ),
        padding: const EdgeInsets.all(16),
        alignment: value ? Alignment.centerLeft : Alignment.centerRight,
        child: Icon(
          value ? Icons.check_circle_rounded : Icons.cancel_rounded,
          color: color,
          size: 32,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Es le traduction correcte?', style: theme.textTheme.bodyLarge),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text(
              'Parola ${_index + 1} / $_count',
              style: theme.textTheme.labelLarge,
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.local_fire_department_rounded,
                  size: 20,
                  color: dark
                      ? const Color(0xFFFFBD70)
                      : const Color(0xFFBB5600),
                ),
                const SizedBox(width: 4),
                Text('Serie · $_streak', style: theme.textTheme.labelLarge),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          spacing: 5,
          children: [
            for (var i = 0; i < _count; i++)
              Expanded(
                child: Container(
                  height: 7,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: i < _answers.length
                        ? (_answers[i] ? green : coral)
                        : i == _index
                        ? accent
                        : AppTheme.borderColor(context),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Dismissible(
          key: ValueKey('tf-card-$_index'),
          direction: answered
              ? DismissDirection.none
              : DismissDirection.horizontal,
          background: swipeTarget(true),
          secondaryBackground: swipeTarget(false),
          movementDuration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 150),
          confirmDismiss: (direction) async {
            _choose(pair, direction == DismissDirection.startToEnd);
            return false;
          },
          child: ScholaCard(
            child: Column(
              children: [
                Text(
                  pair.word.term,
                  key: const Key('tf-term'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineLarge?.copyWith(
                    color: AppTheme.textColor(context),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Icon(
                        !answered
                            ? Icons.swap_vert_rounded
                            : valid
                            ? Icons.check_circle_rounded
                            : Icons.cancel_rounded,
                        size: 28,
                        semanticLabel: answered
                            ? (valid ? 'Ver' : 'False')
                            : null,
                        color: !answered ? accent : (valid ? green : coral),
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  pair.proposal,
                  key: const Key('tf-proposal'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: AppTheme.textColor(context),
                    decoration: answered && !valid
                        ? TextDecoration.lineThrough
                        : null,
                    decorationColor: coral,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (!answered)
          Row(spacing: 12, children: [option(false), option(true)])
        else ...[
          Semantics(
            liveRegion: true,
            child: Text(
              '${_answers.last ? "Correcte!" : "Incorrecte."}  ${pair.word.term} → ${pair.word.meaning}',
              key: const Key('tf-feedback'),
              style: theme.textTheme.titleMedium?.copyWith(
                color: accent,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('tf-next'),
            onPressed: () {
              if (_answers.length > _index) setState(() => _index++);
            },
            child: Text(_index + 1 == _count ? 'Vider resultato' : 'Sequente'),
          ),
        ],
      ],
    );
  }
}
