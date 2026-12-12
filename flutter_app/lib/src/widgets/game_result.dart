import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// The games have their own scores and never write to course progress.
class GameResult extends StatelessWidget {
  const GameResult({
    super.key,
    required this.score,
    required this.total,
    required this.caption,
    required this.onReplay,
    this.details,
  });

  final int score;
  final int total;
  final String caption;
  final VoidCallback onReplay;
  final Widget? details;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return ScholaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.emoji_events_rounded,
            color: Color(0xffe8a127),
            size: 56,
          ),
          const SizedBox(height: 8),
          Text(
            'Partita finite!',
            textAlign: TextAlign.center,
            style: theme.titleLarge,
          ),
          const SizedBox(height: 6),
          Semantics(
            liveRegion: true,
            child: Text(
              '$score / $total',
              textAlign: TextAlign.center,
              style: theme.headlineLarge,
            ),
          ),
          Text(caption, textAlign: TextAlign.center, style: theme.bodyMedium),
          const SizedBox(height: 20),
          Center(
            child: FilledButton.icon(
              key: const Key('game-replay'),
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Jocar de novo'),
              onPressed: onReplay,
            ),
          ),
          if (details != null) ...[const SizedBox(height: 20), details!],
        ],
      ),
    );
  }
}
