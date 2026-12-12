import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/web_content_loader.dart';
import '../models/web_content_models.dart';
import '../theme/app_theme.dart';
import '../widgets/completion_panel.dart';
import '../widgets/learning_practice_panel.dart';
import '../widgets/meaning_rich_text.dart';
import '../widgets/story_image.dart';

class ReadingScreen extends StatefulWidget {
  const ReadingScreen({super.key, required this.slug});

  final String slug;

  @override
  State<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends State<ReadingScreen> {
  late Future<ParsedReadingContent?> _content;
  String get slug => widget.slug;

  @override
  void initState() {
    super.initState();
    _loadContent();
  }

  @override
  void didUpdateWidget(covariant ReadingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.slug != slug) _loadContent();
  }

  void _loadContent() {
    _content = WebContentLoader.loadReading(slug);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ParsedReadingContent?>(
      future: _content,
      builder:
          (
            BuildContext context,
            AsyncSnapshot<ParsedReadingContent?> snapshot,
          ) {
            final ParsedReadingContent? reading = snapshot.data;
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _ReadingErrorState(detail: snapshot.error.toString());
            }
            if (reading == null) {
              return const _ReadingErrorState(
                detail: 'Le lectura non esseva disponibile.',
              );
            }

            final bool mobile = MediaQuery.sizeOf(context).width < 900;

            return CompletionTracker(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (GoRouter.maybeOf(context)?.canPop() == true)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.arrow_back_rounded),
                        onPressed: () => context.pop(),
                        label: const Text('Retornar'),
                      ),
                    ),
                  CompletionBanner(
                    itemKey: 'reading:$slug',
                    message: 'Le lectura es complete!',
                  ),
                  const SizedBox(height: 16),
                  ScholaCard(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        MeaningRichText(
                          text: reading.title,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 24),
                        mobile
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  if (reading.imageAsset != null) ...<Widget>[
                                    StoryImage(imageAsset: reading.imageAsset!),
                                    const SizedBox(height: 16),
                                  ],
                                  _ReadingBody(reading: reading),
                                ],
                              )
                            : Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Expanded(
                                    flex: 3,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 700,
                                      ),
                                      child: _ReadingBody(reading: reading),
                                    ),
                                  ),
                                  if (reading.imageAsset != null) ...<Widget>[
                                    const SizedBox(width: 32),
                                    Expanded(
                                      flex: 2,
                                      child: StoryImage(
                                        imageAsset: reading.imageAsset!,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  LearningPracticePanel(slug: slug),
                  const SizedBox(height: 24),
                  CompletionPanel(
                    itemKey: 'reading:$slug',
                    buttonLabel: 'Refacer le lectura',
                  ),
                ],
              ),
            );
          },
    );
  }
}

class _ReadingErrorState extends StatelessWidget {
  const _ReadingErrorState({required this.detail});

  final String detail;

  @override
  Widget build(BuildContext context) {
    return ScholaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Non pote cargar iste lectura.',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          SelectableText(
            detail,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppTheme.mutedTextColor(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadingBody extends StatelessWidget {
  const _ReadingBody({required this.reading});

  final ParsedReadingContent reading;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: reading.paragraphs
          .map(
            (String paragraph) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: MeaningRichText(
                text: paragraph,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          )
          .toList(),
    );
  }
}
