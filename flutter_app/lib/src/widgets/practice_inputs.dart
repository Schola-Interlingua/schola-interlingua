import 'dart:math';
import 'package:flutter/material.dart';

import '../models/learning_practice.dart';
import '../theme/app_theme.dart';

extension PracticePresentation on PracticeMode {
  IconData get icon => switch (this) {
    PracticeMode.dialogue => Icons.forum_rounded,
    PracticeMode.order => Icons.view_week_rounded,
    PracticeMode.rewrite => Icons.edit_note_rounded,
    PracticeMode.reading => Icons.auto_stories_rounded,
    PracticeMode.cloze => Icons.short_text_rounded,
    PracticeMode.dictation => Icons.headphones_rounded,
  };
}

class PracticeChoices extends StatelessWidget {
  const PracticeChoices({
    super.key,
    required this.activity,
    required this.input,
    required this.locked,
    required this.solved,
    required this.incorrect,
    required this.onChange,
  });
  final LearningActivity activity;
  final String input;
  final bool locked, solved, incorrect;
  final ValueChanged<String> onChange;

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.interactiveTextColor(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, choice) in activity.choices.indexed)
          Builder(
            builder: (context) {
              final selected = input == choice;
              final right = solved && activity.accepts(choice);
              final wrong = selected && !right && (incorrect || solved);
              final color = right
                  ? AppTheme.successBannerText(context)
                  : wrong
                  ? scheme.error
                  : selected
                  ? accent
                  : scheme.onSurface;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  selected: selected,
                  inMutuallyExclusiveGroup: true,
                  child: OutlinedButton(
                    key: ValueKey('practice-choice-$i'),
                    onPressed: locked || solved ? null : () => onChange(choice),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: color,
                      disabledForegroundColor: color,
                      backgroundColor: selected || right
                          ? color.withValues(alpha: .09)
                          : Colors.transparent,
                      disabledBackgroundColor: right || wrong
                          ? color.withValues(alpha: .09)
                          : Colors.transparent,
                      side: BorderSide(
                        color: selected || right
                            ? color
                            : AppTheme.borderColor(context),
                        width: selected || right ? 1.6 : 1,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          right
                              ? Icons.check_circle_rounded
                              : wrong
                              ? Icons.cancel_rounded
                              : selected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          size: 20,
                          color: color,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            choice,
                            textAlign: TextAlign.start,
                            style: TextStyle(
                              fontSize: 16,
                              height: 1.4,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

// Reconstruct the same draft saved by the text exercises. A tile can contain
// several words. Match whole tiles, and consume each instance at most once.
List<int> selectedTiles(List<String> tiles, String input) {
  if (input.isEmpty) return [];
  final used = <int>[];
  var rest = input;
  while (rest.isNotEmpty) {
    final i = tiles.indexWhere(
      (tile) => rest == tile || rest.startsWith('$tile '),
    );
    if (i < 0 || used.contains(i)) return [];
    used.add(i);
    rest = rest.substring(tiles[i].length).trimLeft();
  }
  return used;
}

class SentenceTiles extends StatelessWidget {
  const SentenceTiles({
    super.key,
    required this.activity,
    required this.runId,
    required this.input,
    required this.locked,
    required this.onChange,
  });
  final LearningActivity activity;
  final String runId, input;
  final bool locked;
  final ValueChanged<String> onChange;

  @override
  Widget build(BuildContext context) {
    final tiles = activity.tiles;
    final used = selectedTiles(tiles, input);
    final order = List.generate(tiles.length, (i) => i)
      ..shuffle(Random(runId.hashCode));
    String sentence(List<int> indices) =>
        indices.map((i) => tiles[i]).join(' ');
    if (activity.accepts(sentence(order))) order.add(order.removeAt(0));
    void change(List<int> next) => onChange(sentence(next));
    final accent = AppTheme.interactiveTextColor(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
          decoration: BoxDecoration(
            color: AppTheme.surfaceVariant(context),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tu phrase · ${used.length}/${tiles.length}',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  IconButton(
                    key: const Key('tiles-clear'),
                    tooltip: 'Vacuar',
                    onPressed: locked || used.isEmpty ? null : () => change([]),
                    icon: const Icon(Icons.restart_alt_rounded),
                  ),
                ],
              ),
              if (used.isEmpty)
                Text(
                  'Tocca le fragmentos in ordine.',
                  style: Theme.of(context).textTheme.bodySmall,
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final i in used)
                      InputChip(
                        key: ValueKey('selected-tile-$i'),
                        backgroundColor: accent.withValues(alpha: .09),
                        side: BorderSide(color: accent.withValues(alpha: .32)),
                        label: Text(
                          tiles[i],
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: locked
                            ? null
                            : () => change([...used]..remove(i)),
                        onDeleted: locked
                            ? null
                            : () => change([...used]..remove(i)),
                        deleteButtonTooltipMessage: 'Remover ${tiles[i]}',
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final i in order)
              if (!used.contains(i))
                ActionChip(
                  key: ValueKey('tile-$i'),
                  side: BorderSide(color: AppTheme.borderColor(context)),
                  backgroundColor: AppTheme.cardColor(context),
                  label: Text(tiles[i]),
                  onPressed: locked ? null : () => change([...used, i]),
                ),
          ],
        ),
      ],
    );
  }
}
