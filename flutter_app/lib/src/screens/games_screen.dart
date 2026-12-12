import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app_state.dart';
import '../data/language_labels.dart';
import '../models/game_word.dart';
import '../theme/app_theme.dart';
import '../widgets/game_artwork.dart';
import 'anagrams_screen.dart';
import 'memory_screen.dart';
import 'true_false_screen.dart';
import 'wordsearch_screen.dart';

enum CourseGame {
  memory(
    'memotest',
    'Memotest',
    'Trova le parolas e lor traductiones.',
    '4, 6 o 8 pares',
    GameArtwork.memory,
  ),
  anagrams(
    'anagrammas',
    'Anagrammas',
    'Ordina le litteras pro formar un parola.',
    '5 parolas',
    GameArtwork.letters,
  ),
  truth(
    'ver-o-false',
    'Ver o false?',
    'Decide si le traduction es correcte.',
    '8 turnos',
    GameArtwork.verdict,
  ),
  search(
    'wordsearch',
    'Cerca de parolas',
    'Discoperi le parolas celate in le grillia.',
    '6 a 8 parolas',
    GameArtwork.search,
  );

  const CourseGame(
    this.slug,
    this.title,
    this.description,
    this.lengthLabel,
    this.artwork,
  );
  final String slug, title, description, lengthLabel;
  final GameArtwork artwork;
  String get path => '/jocos/$slug';
}

class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Jocos', style: theme.headlineLarge),
        const SizedBox(height: 4),
        Text(
          'Elige un joco pro practicar le vocabulario del curso.',
          style: theme.bodyLarge?.copyWith(
            color: AppTheme.mutedTextColor(context),
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, bounds) {
            const spacing = 16.0;
            final twoColumns = bounds.maxWidth >= 720;
            final width = twoColumns
                ? (bounds.maxWidth - spacing) / 2
                : bounds.maxWidth;
            return Wrap(
              spacing: spacing,
              runSpacing: twoColumns ? spacing : 12,
              children: [
                for (final game in CourseGame.values)
                  SizedBox(
                    width: width,
                    child: _GameCard(game: game, width: width),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.game, required this.width});
  final CourseGame game;
  final double width;

  @override
  Widget build(BuildContext context) {
    final compact = width < 415;
    final style = Theme.of(context).textTheme;
    final accent = game.artwork.color;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? Color.lerp(accent, Colors.white, .52)! : accent;
    return Material(
      color: AppTheme.cardColor(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(21),
        side: BorderSide(color: AppTheme.borderColor(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('game-${game.slug}'),
        onTap: () => context.push(game.path),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: .345,
                  child: GameIllustration(game.artwork),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                width * .345 + (compact ? 14 : 22),
                compact ? 14 : 24,
                compact ? 14 : 22,
                compact ? 14 : 24,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: compact ? 106 : 132),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      game.title,
                      style: style.titleLarge?.copyWith(
                        fontSize: compact ? 18 : 23,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      game.description,
                      style: style.bodyMedium?.copyWith(
                        fontSize: compact ? 14 : 15,
                        height: 1.35,
                        color: AppTheme.mutedTextColor(context),
                      ),
                    ),
                    SizedBox(height: compact ? 10 : 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            game.lengthLabel,
                            style: style.labelLarge?.copyWith(
                              color: ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Icon(Icons.arrow_forward_rounded, size: 21, color: ink),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.game});
  final CourseGame game;
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final controller = AppStateScope.of(context);
  late Future<void>? load = controller.vocabLoaded
      ? null
      : controller.loadVocab();
  List<GameWord>? _words;
  String? _language;

  Widget _play(String language) {
    if (widget.game != CourseGame.search && _language != language) {
      _words = GameWord.fromVocabulary(controller.allVocabItems, language);
      _language = language;
    }
    final words = _words ?? const <GameWord>[];
    if (widget.game != CourseGame.search && words.length < 16) {
      return const Text(
        'Non ha assatis parolas. Selige un altere lingua in Config.',
      );
    }
    return KeyedSubtree(
      key: ValueKey(language),
      child: switch (widget.game) {
        CourseGame.memory => MemoryScreen(words: words, language: language),
        CourseGame.anagrams => AnagramsScreen(words: words),
        CourseGame.truth => TrueFalseScreen(words: words),
        CourseGame.search => const WordsearchScreen(),
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final language = AppStateScope.of(context).selectedLanguage;
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Retornar a Jocos',
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/jocos'),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            Expanded(
              child: Text(widget.game.title, style: theme.headlineSmall),
            ),
            if (widget.game != CourseGame.search)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 100),
                child: DefaultTextStyle.merge(
                  style: theme.labelMedium?.copyWith(
                    color: AppTheme.mutedTextColor(context),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('IA'),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Icon(
                          Icons.swap_horiz_rounded,
                          size: 16,
                          color: AppTheme.mutedTextColor(context),
                        ),
                      ),
                      Flexible(
                        child: Text(languageLabels[language] ?? language),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (load == null)
          _play(language)
        else
          FutureBuilder<void>(
            future: load,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return TextButton.icon(
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Recargar le vocabulario'),
                  onPressed: () =>
                      setState(() => load = controller.loadVocab()),
                );
              }
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              return _play(language);
            },
          ),
      ],
    );
  }
}
