import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../models/game_word.dart';
import '../services/random_sample.dart';
import '../theme/app_theme.dart';
import '../widgets/game_result.dart';

typedef _Card = ({int pair, bool translation});

class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key, required this.words, required this.language});
  final List<GameWord> words;
  final String language;

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  final _random = Random();
  final _matched = <int>{};
  late List<GameWord> _round;
  late List<_Card> _cards;
  int? _first;
  int? _second;
  int _attempts = 0;
  bool _peek = false;
  bool _assisted = false;
  bool _done = false;
  Timer? _delay;

  @override
  void initState() {
    super.initState();
    _deal(6);
  }

  void _deal(int pairs) {
    _delay?.cancel();
    _first = _second = null;
    _peek = _assisted = _done = false;
    _matched.clear();
    _attempts = 0;
    _round = sampleWithoutReplacement(widget.words, pairs, _random);
    _cards = [
      for (int i = 0; i < _round.length; i++) ...[
        (pair: i, translation: false),
        (pair: i, translation: true),
      ],
    ]..shuffle(_random);
  }

  @override
  void dispose() {
    _delay?.cancel();
    super.dispose();
  }

  bool _available(int i) =>
      !_peek &&
      _second == null &&
      _first != i &&
      !_matched.contains(_cards[i].pair);

  void _turn(int index) {
    if (!_available(index)) return;
    setState(() {
      if (_first == null) {
        _first = index;
        return;
      }
      _attempts++;
      final pair = _cards[index].pair;
      if (_cards[_first!].pair != pair) {
        _second = index;
        _delay = Timer(const Duration(milliseconds: 1250), () {
          setState(() => _first = _second = null);
        });
        return;
      }
      _matched.add(pair);
      _first = null;
      if (_matched.length == _round.length) {
        _delay = Timer(
          const Duration(milliseconds: 700),
          () => setState(() => _done = true),
        );
      }
    });
  }

  void _hint() {
    if (_assisted || _second != null || _matched.length == _round.length) {
      return;
    }
    setState(() => _peek = _assisted = true);
    _delay = Timer(
      const Duration(seconds: 3),
      () => setState(() => _peek = false),
    );
  }

  Widget _results() {
    return GameResult(
      score: _matched.length,
      total: _round.length,
      caption:
          'Pares trovate in $_attempts tentativas${_assisted ? " con adjuta" : ""}.',
      onReplay: () => setState(() => _deal(_round.length)),
      details: Column(
        children: [
          for (final word in _round)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      word.term,
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14),
                    child: Icon(Icons.swap_horiz_rounded, size: 19),
                  ),
                  Expanded(child: Text(word.meaning)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return _results();
    final theme = Theme.of(context).textTheme;
    final used =
        _assisted || _second != null || _matched.length == _round.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Revela duo cartas. Uni cata parola in Interlingua con su traduction.',
          style: theme.bodyLarge,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Pares', style: theme.titleMedium),
            for (final size in [4, 6, 8])
              ChoiceChip(
                key: ValueKey('memory-size-$size'),
                label: Text('$size'),
                showCheckmark: false,
                selectedColor: AppTheme.primaryLight,
                backgroundColor: AppTheme.cardColor(context),
                side: BorderSide(
                  color: _round.length == size
                      ? AppTheme.primaryLight
                      : AppTheme.borderColor(context),
                ),
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: _round.length == size
                      ? Colors.white
                      : AppTheme.textColor(context),
                ),
                selected: _round.length == size,
                onSelected: (selected) {
                  if (selected) setState(() => _deal(size));
                },
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Icon(
              Icons.layers_rounded,
              color: AppTheme.interactiveTextColor(context),
              size: 21,
            ),
            const SizedBox(width: 6),
            Semantics(
              liveRegion: true,
              label: 'Pares trovate',
              child: Text(
                '${_matched.length} / ${_round.length}',
                style: theme.titleMedium,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FittedBox(
                alignment: Alignment.centerRight,
                fit: BoxFit.scaleDown,
                child: Text('Tentativas: $_attempts', style: theme.labelLarge),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              key: const Key('memory-reset'),
              onPressed: () => setState(() => _deal(_round.length)),
              tooltip: 'Nove partita',
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        LinearProgressIndicator(
          value: _matched.length / _round.length,
          borderRadius: BorderRadius.circular(8),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, bounds) {
            final compact = bounds.maxWidth < 480;
            final columns = compact && _round.length == 6 ? 3 : 4;
            final gap = compact ? 7.0 : 12.0;
            final width = (bounds.maxWidth - (columns - 1) * gap) / columns;
            final height = (width * .8).clamp(72.0, 110.0);
            return Wrap(
              key: ObjectKey(_cards),
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final (i, card) in _cards.indexed)
                  SizedBox(
                    width: width,
                    height: height,
                    child: _MemoryTile(
                      index: i,
                      language: card.translation
                          ? widget.language.toUpperCase()
                          : 'IA',
                      value: card.translation
                          ? _round[card.pair].meaning
                          : _round[card.pair].term,
                      matched: _matched.contains(card.pair),
                      showing:
                          _peek ||
                          _first == i ||
                          _second == i ||
                          _matched.contains(card.pair),
                      onTap: _available(i) ? () => _turn(i) : null,
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Center(
          child: _peek || _second != null
              ? Semantics(
                  liveRegion: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      _peek
                          ? 'Memorisa le cartas!'
                          : 'Iste cartas non face un par.',
                      style: theme.titleSmall,
                    ),
                  ),
                )
              : OutlinedButton.icon(
                  key: const Key('memory-hint'),
                  icon: Icon(
                    used
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 19,
                  ),
                  onPressed: used ? null : _hint,
                  label: Text(
                    _assisted ? 'Indicio usate' : 'Vider tote le cartas · 3 s',
                  ),
                ),
        ),
      ],
    );
  }
}

class _MemoryTile extends StatelessWidget {
  const _MemoryTile({
    required this.index,
    required this.language,
    required this.value,
    required this.matched,
    required this.showing,
    required this.onTap,
  });
  final int index;
  final String language, value;
  final bool matched, showing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = showing
        ? '$language, $value${matched ? ", par trovate" : ""}'
        : 'Carta ${index + 1}';
    final accent = matched
        ? AppTheme.successBannerText(context)
        : AppTheme.interactiveTextColor(context);
    return Semantics(
      label: label,
      button: true,
      enabled: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('memory-card-$index'),
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: TweenAnimationBuilder<double>(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 240),
            tween: Tween<double>(end: showing ? 1 : 0),
            curve: Curves.easeInOut,
            builder: (context, t, _) {
              final front = t >= .5;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .001)
                  ..rotateY(pi * (front ? t - 1 : t)),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: front
                        ? matched
                              ? AppTheme.successBannerBackground(context)
                              : AppTheme.cardColor(context)
                        : null,
                    gradient: front
                        ? null
                        : const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xff237bdb), Color(0xff124eaa)],
                          ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: front ? accent : const Color(0xff4189db),
                      width: 1.5,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x20113e7b),
                        offset: Offset(0, 3),
                        blurRadius: 3,
                      ),
                    ],
                  ),
                  child: front
                      ? Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 4,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (matched) ...[
                                    Icon(
                                      Icons.check_rounded,
                                      size: 14,
                                      color: accent,
                                    ),
                                    const SizedBox(width: 3),
                                  ],
                                  Text(
                                    language,
                                    style: TextStyle(
                                      color: accent,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  value,
                                  style: TextStyle(
                                    color: AppTheme.textColor(context),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 20,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : const _CardBack(),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CardBack extends StatelessWidget {
  const _CardBack();
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0x54ffffff)),
        borderRadius: BorderRadius.circular(9),
      ),
      child: const Stack(
        alignment: Alignment.center,
        children: [
          Center(
            child: Icon(Icons.star_rounded, color: Color(0xffffd272), size: 36),
          ),
          Positioned(
            left: 4,
            top: 4,
            child: Icon(Icons.auto_awesome, size: 10, color: Colors.white70),
          ),
          Positioned(
            right: 4,
            bottom: 4,
            child: Icon(Icons.auto_awesome, size: 10, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}
