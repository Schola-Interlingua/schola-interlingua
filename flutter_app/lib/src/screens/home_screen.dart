import '../widgets/continue_learning.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';

import '../app_state.dart';
import '../data/course_seed.dart';
import '../models/course_models.dart';
import '../models/srs_models.dart';
import '../theme/app_theme.dart';
import '../services/vocab_search_index.dart';
import '../widgets/meaning_rich_text.dart';

const Map<String, String> _languageLabels = <String, String>{
  'es': 'Español',
  'en': 'English',
  'ru': 'Русский',
  'de': 'Deutsch',
  'fr': 'Français',
  'it': 'Italiano',
  'la': 'Lingua Latina',
  'eo': 'Esperanto',
  'pt': 'Português',
  'zh': '中文',
  'ja': '日本語',
  'ca': 'Català',
  'ko': '한국어',
};

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    const gap = SizedBox(height: 16);
    const tools = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InlineVocabSearch(),
        gap,
        _TextReaderCard(),
        gap,
        _AccessCard(),
      ],
    );
    const progress = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ProgressCard(),
        gap,
        _QuickReviewCard(),
        gap,
        _SrsOverviewCard(),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Welcome(),
        gap,
        const _Shortcuts(),
        gap,
        if (wide)
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: tools),
              SizedBox(width: 20),
              Expanded(flex: 4, child: progress),
            ],
          )
        else ...const [
          _InlineVocabSearch(),
          gap,
          _TextReaderCard(),
          gap,
          progress,
          gap,
          _AccessCard(),
        ],
      ],
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome();
  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    return Container(
      constraints: BoxConstraints(minHeight: narrow ? 172 : 246),

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: AppTheme.primary,
        image: const DecorationImage(
          image: AssetImage('assets/images/course/riviera.webp'),
          fit: BoxFit.cover,
          alignment: Alignment(.24, -.45),
        ),
      ),
      child: Container(
        alignment: Alignment.centerLeft,
        padding: EdgeInsets.all(narrow ? 20 : 36),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            colors: const [
              Color(0xF5092850),
              Color(0xB90A315B),
              Color(0x000B2952),
            ],
            stops: [0, narrow ? .39 : .23, narrow ? .88 : .62],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Salute!',
              style: TextStyle(
                fontSize: narrow ? 34 : 46,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Tu session guidate',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 18),
            const ContinueLearning(featured: true),
          ],
        ),
      ),
    );
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts();
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 980;
        return Row(
          children: [
            for (final entry in const [
              ('Curso', Icons.school_rounded, Color(0xFF165EBA), '/course'),
              (
                'Practica',
                Icons.psychology_alt_rounded,
                Color(0xFF00796B),
                '/practica',
              ),
              ('Dialogos', Icons.forum_rounded, Color(0xFFAC580C), '/dialogos'),
              ('Decks', Icons.style_rounded, Color(0xFF7045BA), '/decks'),
              (
                'Favoritos',
                Icons.favorite_rounded,
                Color(0xFFCA375B),
                '/decks/favorites',
              ),
            ]) ...[
              if (entry.$4 != '/course')
                SizedBox(width: constraints.maxWidth < 400 ? 5 : 10),
              Expanded(
                child: Material(
                  color: AppTheme.cardColor(context),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: AppTheme.borderColor(context)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.push(entry.$4),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: wide ? 16 : 10,
                        horizontal: wide ? 14 : 4,
                      ),
                      child: Flex(
                        direction: wide ? Axis.horizontal : Axis.vertical,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircleAvatar(
                            radius: wide ? 20 : 16,
                            backgroundColor: entry.$3.withValues(alpha: .13),
                            child: Icon(
                              entry.$2,
                              size: wide ? 23 : 19,
                              color:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Color.lerp(entry.$3, Colors.white, .46)
                                  : entry.$3,
                            ),
                          ),
                          const SizedBox(width: 12, height: 5),
                          if (wide)
                            Expanded(
                              child: Text(
                                entry.$1,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            )
                          else
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                entry.$1,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          if (wide) ...[
                            const Icon(Icons.chevron_right_rounded, size: 20),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _AccessCard extends StatelessWidget {
  const _AccessCard();

  @override
  Widget build(BuildContext context) {
    final AppController controller = AppStateScope.of(context);

    return ScholaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            controller.isAuthenticated ? 'Session aperte' : 'Accesso',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Text(
            controller.isAuthenticated
                ? controller.currentUser?.email ?? 'Tu session es active.'
                : 'Tu pote entrar pro synchronisar progresso o continuar como invitato.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => context.go('/entrar'),
            child: Text(
              controller.isAuthenticated ? 'Gerer accesso' : 'Entrar',
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineVocabSearch extends StatefulWidget {
  const _InlineVocabSearch();

  @override
  State<_InlineVocabSearch> createState() => _InlineVocabSearchState();
}

class _InlineVocabSearchState extends State<_InlineVocabSearch> {
  final TextEditingController _controller = TextEditingController();
  final _query = ValueNotifier<String>('');
  VocabSearchIndex? _searchIndex;
  List<Map<String, String>>? _indexedItems;
  int _indexedCount = -1;
  String? _indexedLanguage;

  @override
  void dispose() {
    _query.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppController controller = AppStateScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final String language =
        _languageLabels[controller.selectedLanguage] ??
        controller.selectedLanguage;
    final bool compact = MediaQuery.sizeOf(context).width < 430;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 16 : 18,
            vertical: compact ? 10 : 12,
          ),
          decoration: BoxDecoration(
            color: dark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.white.withValues(alpha: 0.40),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppTheme.borderColor(context),
              width: 1.2,
            ),
            boxShadow: AppTheme.glassShadow(context),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.search_rounded,
                size: compact ? 26 : 28,
                color: dark ? const Color(0xFF8BC8FF) : AppTheme.primaryLight,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _controller,
                  onChanged: (value) => _query.value = value.trim(),
                  style: TextStyle(
                    fontSize: compact ? 18 : 20,
                    color: AppTheme.textColor(context),
                    fontWeight: FontWeight.w500,
                    height: 1.2,
                  ),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    hintText: 'Cerca in Interlingua o in $language',
                    hintStyle: TextStyle(
                      fontSize: compact ? 18 : 20,
                      color: AppTheme.mutedTextColor(context),
                      fontWeight: FontWeight.w400,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
              ValueListenableBuilder<String>(
                valueListenable: _query,
                builder: (_, query, clearButton) =>
                    query.isEmpty ? const SizedBox.shrink() : clearButton!,
                child: IconButton(
                  tooltip: 'Vacuar',
                  onPressed: () {
                    _controller.clear();
                    _query.value = '';
                  },
                  icon: const Icon(Icons.close_rounded),
                  color: AppTheme.mutedTextColor(context),
                ),
              ),
            ],
          ),
        ),
        ValueListenableBuilder<String>(
          valueListenable: _query,
          builder: (context, query, _) =>
              _results(context, controller, dark, query),
        ),
      ],
    );
  }

  Widget _results(
    BuildContext context,
    AppController controller,
    bool dark,
    String query,
  ) {
    if (query.isEmpty) return const SizedBox.shrink();
    final items = controller.allVocabItems;
    if (!identical(_indexedItems, items) ||
        _indexedCount != items.length ||
        _indexedLanguage != controller.selectedLanguage) {
      _searchIndex = VocabSearchIndex(items, controller.selectedLanguage);
      _indexedItems = items;
      _indexedCount = items.length;
      _indexedLanguage = controller.selectedLanguage;
    }
    final results = _searchIndex!.search(query);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        decoration: BoxDecoration(
          color: dark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.white.withValues(alpha: 0.34),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppTheme.borderColor(context), width: 1.2),
          boxShadow: AppTheme.glassShadow(context),
        ),
        child: results.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(22),
                child: Text(
                  'Nulle resultato trovate pro "$query".',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppTheme.mutedTextColor(context),
                  ),
                ),
              )
            : Column(
                children: List<Widget>.generate(results.length, (int index) {
                  return _SearchResultTile(
                    item: results[index],
                    isLast: index == results.length - 1,
                  );
                }),
              ),
      ),
    );
  }
}

class _TextReaderCard extends StatefulWidget {
  const _TextReaderCard();

  @override
  State<_TextReaderCard> createState() => _TextReaderCardState();
}

class _TextReaderCardState extends State<_TextReaderCard> {
  late final _ReaderTextEditingController _controller;
  final GlobalKey _readerFieldKey = GlobalKey();
  static final _visibleText = RegExp(r'\S');
  static final _space = RegExp(r'\s');
  static final _wordPattern = RegExp(
    r"[\wáéíóúüñàèìòùâêîôûäëïöç]+(?:[-'][\wáéíóúüñàèìòùâêîôûäëïöç]+)*",
    unicode: true,
  );
  bool _hasText = false;
  Offset? _pointerDownPosition;

  @override
  void initState() {
    super.initState();
    _controller = _ReaderTextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = AppStateScope.of(context);
    if (!controller.vocabLoaded) controller.loadVocab();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    FocusScope.of(context).unfocus();
    setState(() => _hasText = false);
  }

  void _showMeaningAt(Offset globalPosition) {
    final RenderEditable? editable = _findRenderEditable();
    if (editable == null || _controller.text.isEmpty) {
      return;
    }

    final TextPosition position = editable.getPositionForPoint(globalPosition);
    final int offset = position.offset.clamp(0, _controller.text.length);
    // A tap near the end of a pasted document only needs the local word.
    final text = _controller.text;
    final start = offset == 0 ? 0 : text.lastIndexOf(_space, offset - 1) + 1;
    for (final match in _wordPattern.allMatches(text, start)) {
      if (match.start > offset) break;
      if (offset <= match.end) {
        showWordMeaningMenu(
          context: context,
          globalPosition: globalPosition,
          word: match.group(0)!,
          unfocus: true,
        );
        return;
      }
    }
  }

  RenderEditable? _findRenderEditable() {
    final BuildContext? fieldContext = _readerFieldKey.currentContext;
    if (fieldContext == null) {
      return null;
    }

    RenderEditable? result;
    void visit(Element element) {
      if (result != null) {
        return;
      }
      final RenderObject? renderObject = element.renderObject;
      if (renderObject is RenderEditable) {
        result = renderObject;
        return;
      }
      element.visitChildren(visit);
    }

    visit(fieldContext as Element);
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final bool compact = MediaQuery.sizeOf(context).width < 520;

    return ScholaCard(
      padding: EdgeInsets.all(compact ? 20 : 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppTheme.interactiveTextColor(
                    context,
                  ).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderColor(context)),
                ),
                child: Icon(
                  Icons.chrome_reader_mode_rounded,
                  color: AppTheme.interactiveTextColor(context),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Lector de textos',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Incolla un texto in Interlingua e tocca le parolas sublineate pro vider lor traduction.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.mutedTextColor(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Listener(
            key: _readerFieldKey,
            onPointerDown: (PointerDownEvent event) {
              _pointerDownPosition = event.position;
            },
            onPointerMove: (PointerMoveEvent event) {
              final Offset? start = _pointerDownPosition;
              if (start != null && (event.position - start).distance > 8) {
                _pointerDownPosition = null;
              }
            },
            onPointerCancel: (_) {
              _pointerDownPosition = null;
            },
            onPointerUp: (PointerUpEvent event) {
              if (_pointerDownPosition != null) {
                _showMeaningAt(event.position);
              }
              _pointerDownPosition = null;
            },
            child: TextField(
              key: const Key('home-reader-input'),
              controller: _controller,
              minLines: 3,
              maxLines: 9,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (String value) {
                final hasText = _visibleText.hasMatch(value);
                if (hasText != _hasText) setState(() => _hasText = hasText);
              },
              decoration: InputDecoration(
                hintText: 'Incolla hic le texto que tu vole leger...',
                suffixIcon: _hasText
                    ? IconButton(
                        key: const Key('home-reader-clear'),
                        onPressed: _clear,
                        tooltip: 'Vacuar',
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReaderTextEditingController extends TextEditingController {
  // Keep words separate for highlighting. Spaces and punctuation need no lookup.
  static final _tokens = RegExp(
    r'([\wáéíóúüñàèìòùâêîôûäëïöç]+)|[^\wáéíóúüñàèìòùâêîôûäëïöç]+',
    unicode: true,
  );
  (AppController, bool, String, Color)? _dictionary;
  String _rendered = '';
  List<TextSpan> _spans = const [];

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final controller = AppStateScope.of(context);
    final language = controller.selectedLanguage;
    final color = AppTheme.interactiveTextColor(context);
    final dictionary = (controller, controller.vocabLoaded, language, color);
    if (_dictionary != dictionary) {
      _rendered = '';
      _spans = const [];
      _dictionary = dictionary;
    }
    if (_rendered != text) {
      _spans = _highlight(controller, language, color);
      _rendered = text;
    }
    return TextSpan(style: style, children: _spans);
  }

  List<TextSpan> _highlight(
    AppController controller,
    String language,
    Color color,
  ) {
    if (text.isEmpty) return const [];
    final active = TextStyle(
      decoration: TextDecoration.underline,
      decorationStyle: TextDecorationStyle.dotted,
      decorationColor: color,
      color: color,
      fontWeight: FontWeight.w500,
    );

    // Reuse the unedited prefix. Rescan its final token because typing or
    // deleting a separator can join it to the next word. Never mutate a
    // previous TextSpan's list, which may still be on screen.
    final spans = <TextSpan>[];
    var start = 0;
    if (text.startsWith(_rendered)) {
      spans.addAll(_spans);
      start = _rendered.length;
    } else {
      for (final span in _spans) {
        final token = span.text!;
        if (!text.startsWith(token, start)) break;
        start += token.length;
        spans.add(span);
      }
    }
    if (spans.isNotEmpty) start -= spans.removeLast().text!.length;

    // Per-edit only. Discard removed words rather than retaining an input history.
    final tokens = <String, TextSpan>{};
    for (final match in _tokens.allMatches(text, start)) {
      final token = match.group(0)!;
      spans.add(
        tokens.putIfAbsent(token, () {
          final known =
              match.group(1) != null &&
              controller.resolveMeaning(token, language) != null;
          return TextSpan(text: token, style: known ? active : null);
        }),
      );
    }
    return spans;
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard();

  @override
  Widget build(BuildContext context) {
    final AppController controller = AppStateScope.of(context);
    final List<String> trackableKeys = _trackableCompletionKeys();
    final int totalItems = trackableKeys.length;
    final int completedItems = trackableKeys
        .where(controller.isCompleted)
        .length;
    final double progress = totalItems == 0 ? 0 : completedItems / totalItems;
    final int percent = (progress * 100).round();
    final int streak = controller.consecutiveDaysStreak;
    final String summary = completedItems == 0
        ? 'Tu non ha ancora comenciate'
        : '$completedItems de $totalItems completate ($percent%)';

    return ScholaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Tu progresso', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Text(summary, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 16),
          LinearProgressIndicator(
            value: progress,
            semanticsLabel: 'Tu progresso',
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              const Icon(
                Icons.local_fire_department_rounded,
                color: Color(0xFFF47B29),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '$streak dies consecutive',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<String> _trackableCompletionKeys() {
    return courseLevels
        .expand((CourseLevel level) => level.sections)
        .expand((CourseSection section) => section.items)
        .map((CourseItemRef item) {
          switch (item.kind) {
            case CourseItemKind.lesson:
            case CourseItemKind.vocabulary:
              return 'lesson:${item.slug}';
            case CourseItemKind.reading:
              return 'reading:${item.slug}';
            case CourseItemKind.appendix:
              return 'appendix:${item.slug}';
          }
        })
        .toList();
  }
}

class _SrsOverviewCard extends StatelessWidget {
  const _SrsOverviewCard();

  @override
  Widget build(BuildContext context) {
    final AppController controller = AppStateScope.of(context);
    final Map<SrsStage, int> counts = controller.srsStageCounts;
    final int total = controller.trackedSrsWordCount;
    final int due = controller.dueSrsWordCount;
    const Map<SrsStage, Color> colors = <SrsStage, Color>{
      SrsStage.newWord: Color(0xFF7C8AA5),
      SrsStage.learning: Color(0xFF3BA4FF),
      SrsStage.reviewing: Color(0xFF20C997),
      SrsStage.mastered: Color(0xFFF5B942),
    };
    const Map<SrsStage, String> labels = <SrsStage, String>{
      SrsStage.newWord: 'Nove',
      SrsStage.learning: 'In studio',
      SrsStage.reviewing: 'In revision',
      SrsStage.mastered: 'Apprendite',
    };

    return ScholaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Parolas e repetition',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Text(
            total == 0
                ? 'Nulle parola ha entrate ancora in le repetition integrate.'
                : '$total parolas in le systema. $due debite ora.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 18),
          Container(
            height: 18,
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant(context),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppTheme.borderColor(context)),
            ),
            child: total == 0
                ? const SizedBox.expand()
                : Row(
                    children: SrsStage.values.map((SrsStage stage) {
                      final int count = counts[stage] ?? 0;
                      if (count == 0) {
                        return const SizedBox.shrink();
                      }
                      return Expanded(
                        flex: count,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors[stage],
                            borderRadius: BorderRadius.only(
                              topLeft: stage == SrsStage.values.first
                                  ? const Radius.circular(999)
                                  : Radius.zero,
                              bottomLeft: stage == SrsStage.values.first
                                  ? const Radius.circular(999)
                                  : Radius.zero,
                              topRight: stage == SrsStage.values.last
                                  ? const Radius.circular(999)
                                  : Radius.zero,
                              bottomRight: stage == SrsStage.values.last
                                  ? const Radius.circular(999)
                                  : Radius.zero,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: SrsStage.values.map((SrsStage stage) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderColor(context)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: colors[stage],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '${labels[stage]}: ${counts[stage] ?? 0}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  const _SearchResultTile({required this.item, required this.isLast});

  final VocabSearchResult item;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final AppController controller = AppStateScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final bool isFavorite = controller.isFavoriteWord(item.term);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : Border(
                bottom: BorderSide(
                  color: dark
                      ? Colors.white.withValues(alpha: 0.08)
                      : const Color(0xFFDCE4EE).withValues(alpha: 0.9),
                ),
              ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  item.term,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textColor(context),
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.translation,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.mutedTextColor(context),
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          IconButton(
            key: ValueKey<String>(
              'search-favorite-${AppController.normalizeTerm(item.term)}',
            ),
            onPressed: () {
              controller.toggleFavoriteWord(item.term);
            },
            tooltip: isFavorite
                ? 'Retirar del favoritos'
                : 'Adder al favoritos',
            icon: Icon(
              isFavorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: isFavorite
                  ? const Color(0xFFE54867)
                  : AppTheme.mutedTextColor(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickReviewCard extends StatelessWidget {
  const _QuickReviewCard();

  @override
  Widget build(BuildContext context) {
    final AppController controller = AppStateScope.of(context);
    final int due = controller.dueSrsWordCount;

    return ScholaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Repaso rapide', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Text(
            due == 0
                ? 'Tu non ha cartas debite ora. Quando tu vide vocabulario del curso, illos appare hic automaticamente.'
                : 'Tu ha $due cartas preste pro un quiz rapide.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: due == 0 ? null : () => context.go('/review'),
            icon: const Icon(Icons.bolt_rounded),
            label: Text(due == 0 ? 'Nulle repaso ora' : 'Repasar ora'),
          ),
        ],
      ),
    );
  }
}
