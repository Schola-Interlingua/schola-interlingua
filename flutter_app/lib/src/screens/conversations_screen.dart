import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/conversation.dart';
import '../models/learning_practice.dart';
import '../services/learning_practice_store.dart';
import '../theme/app_theme.dart';
import '../widgets/learning_practice_panel.dart';
import '../widgets/meaning_rich_text.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({
    super.key,
    this.level = 1,
    this.sceneId,
    this.store,
  });
  final int level;
  final String? sceneId;
  final LearningPracticeStore? store;

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  late final store = widget.store ?? LearningPracticeStore.instance;
  late Future<List<Conversation>> loading = _load();
  late int level = widget.level;

  Future<List<Conversation>> _load() async {
    final (scenes, _) = await (Conversation.load(), store.load()).wait;
    return scenes;
  }

  @override
  void didUpdateWidget(ConversationsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.level != widget.level) level = widget.level;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Conversation>>(
    future: loading,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return ScholaCard(
          child: Column(
            children: [
              const Text('Non pote cargar le dialogos.'),
              TextButton(
                onPressed: () => setState(() => loading = _load()),
                child: const Text('Reprobar'),
              ),
            ],
          ),
        );
      }
      final scenes = snapshot.data;
      if (scenes == null) {
        return const Center(child: CircularProgressIndicator());
      }
      if (widget.sceneId != null) {
        final i = scenes.indexWhere((scene) => scene.id == widget.sceneId);
        if (i < 0) {
          return TextButton(
            onPressed: () => context.go('/dialogos'),
            child: const Text('Vider tote le dialogos'),
          );
        }
        final scene = scenes[i];
        return _ConversationPlayer(
          key: ValueKey(scene.id),
          scene: scene,
          next: i + 1 < scenes.length ? scenes[i + 1] : null,
          store: store,
        );
      }
      final levels = scenes.map((s) => s.level).toSet();
      final selected = levels.contains(level) ? level : levels.first;
      final items = scenes.where((s) => s.level == selected);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Heading('Dialogos'),
          const SizedBox(height: 6),
          Text(
            'Elige un scena e responde in Interlingua. Cata dialogo ha quatro turnos.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          Text('Nivello', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 390),
              child: Row(
                spacing: 6,
                children: [
                  for (final l in levels)
                    Expanded(
                      child: Semantics(
                        selected: l == selected,
                        child: OutlinedButton(
                          key: ValueKey('dialogue-level-$l'),
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            foregroundColor: l == selected
                                ? Colors.white
                                : AppTheme.textColor(context),
                            backgroundColor: l == selected
                                ? AppTheme.primaryLight
                                : AppTheme.cardColor(context),
                            side: BorderSide(
                              color: l == selected
                                  ? AppTheme.primaryLight
                                  : AppTheme.borderColor(context),
                            ),
                          ),
                          onPressed: () => setState(() => level = l),
                          child: Text('$l', semanticsLabel: 'Nivello $l'),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          ListenableBuilder(
            listenable: store,
            builder: (context, _) => LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 780;
                final cards = [
                  for (final item in items)
                    _SceneCard(scene: item, store: store, wide: wide),
                ];
                if (!wide) return Column(spacing: 12, children: cards);
                return IntrinsicHeight(
                  child: Row(
                    spacing: 16,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (final card in cards) Expanded(child: card)],
                  ),
                );
              },
            ),
          ),
        ],
      );
    },
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, {this.fallback = '/'});
  final String title, fallback;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: 'Retornar',
        onPressed: () =>
            context.canPop() ? context.pop() : context.go(fallback),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.headlineSmall),
      ),
    ],
  );
}

// Reuse the practice log as the cursor. A saved answer survives leaving the
// scene before pressing Continue, without another write or guided-session ID.
List<PracticeEvent> _responses(
  Conversation scene,
  LearningPracticeStore store,
  String? runId,
) {
  if (runId == null) return const [];
  final events = <PracticeEvent>[];
  for (final turn in scene.turns) {
    final last = store.forRun(turn.activity.id, runId).lastOrNull;
    if (last == null ||
        (last.correct != true && last.kind != PracticeEventKind.reveal)) {
      break;
    }
    events.add(last);
  }
  return events;
}

class _SceneCard extends StatelessWidget {
  const _SceneCard({
    required this.scene,
    required this.store,
    required this.wide,
  });
  final Conversation scene;
  final LearningPracticeStore store;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final run = store.latestForSource(scene.slug)?.runId;
    final count = _responses(scene, store, run).length;
    final done = count == scene.turns.length;
    final label = done
        ? 'Finite'
        : run == null
        ? 'Comenciar'
        : 'Continuar · $count/${scene.turns.length}';
    final color = done
        ? AppTheme.successBannerText(context)
        : AppTheme.interactiveTextColor(context);
    final summary = Padding(
      padding: EdgeInsets.all(wide ? 18 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            scene.title,
            style: wide
                ? Theme.of(context).textTheme.titleLarge
                : Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Con ${scene.speaker}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (wide) const Spacer(),
          const SizedBox(height: 14),
          Row(
            children: [
              if (done) ...[
                Icon(Icons.check_circle_rounded, color: color, size: 18),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontWeight: FontWeight.w700, color: color),
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: color, size: 20),
            ],
          ),
        ],
      ),
    );
    final image = Image.asset(
      scene.image,
      width: wide ? double.infinity : 96,
      height: wide ? 162 : 124,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
    );
    return Material(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppTheme.borderColor(context)),
      ),
      clipBehavior: Clip.antiAlias,
      color: AppTheme.cardColor(context),
      child: InkWell(
        key: ValueKey('scene-${scene.id}'),
        onTap: () => context.push('/dialogos/${scene.id}'),
        child: wide
            ? Column(
                children: [
                  image,
                  Expanded(child: summary),
                ],
              )
            : Row(
                children: [
                  image,
                  Expanded(child: summary),
                ],
              ),
      ),
    );
  }
}

class _ConversationPlayer extends StatefulWidget {
  const _ConversationPlayer({
    super.key,
    required this.scene,
    required this.store,
    required this.next,
  });
  final Conversation scene;
  final Conversation? next;
  final LearningPracticeStore store;
  @override
  State<_ConversationPlayer> createState() => _ConversationPlayerState();
}

class _ConversationPlayerState extends State<_ConversationPlayer> {
  Conversation get scene => widget.scene;
  late String run =
      widget.store.latestForSource(scene.slug)?.runId ?? _newRun();
  late List<PracticeEvent> responses = _responses(scene, widget.store, run);
  final _top = GlobalKey();
  final _question = GlobalKey();

  String _newRun() => '${scene.id}-${DateTime.now().microsecondsSinceEpoch}';

  void _scrollTo(GlobalKey key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = key.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          duration: MediaQuery.disableAnimationsOf(target)
              ? Duration.zero
              : const Duration(milliseconds: 180),
        );
      }
    });
  }

  Future<void> _advance(bool _) async {
    FocusScope.of(context).unfocus();
    setState(() => responses = _responses(scene, widget.store, run));
    _scrollTo(
      responses.length == scene.turns.length ||
              MediaQuery.sizeOf(context).width >= 860
          ? _top
          : _question,
    );
  }

  void _restart() {
    setState(() {
      run = _newRun();
      responses = [];
    });
    _scrollTo(_top);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final at = responses.length;
    final total = scene.turns.length;
    final done = at == total;
    final turn = done ? null : scene.turns[at];
    final next = widget.next;
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final transcript = <Widget>[
      for (final (i, event) in responses.indexed) ...[
        _Bubble(scene.speaker, scene.turns[i].line),
        _Bubble('Tu', scene.turns[i].responseFor(event), mine: true),
      ],
    ];
    // Keep the current question beside the controls even on the last turn.
    // On taller screens, leave the previous exchange visible for context.
    final keep = wide && MediaQuery.sizeOf(context).height >= 720 ? 2 : 0;
    final hidden = done || transcript.length <= keep
        ? 0
        : transcript.length - keep;
    final chat = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hidden > 0)
          ExpansionTile(
            key: PageStorageKey((scene.id, at)),
            tilePadding: EdgeInsets.zero,
            title: Text(
              'Messages precedente ($hidden)',
              style: theme.labelLarge,
            ),
            children: transcript.take(hidden).toList(),
          ),
        ...transcript.skip(hidden),
        KeyedSubtree(
          key: _question,
          child: _Bubble(scene.speaker, turn?.line ?? scene.closing),
        ),
      ],
    );
    final response = turn == null
        ? ScholaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.task_alt_rounded,
                  size: 42,
                  color: AppTheme.successBannerText(context),
                ),
                const SizedBox(height: 10),
                Text(
                  'Dialogo finite!',
                  style: theme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  '${responses.where((e) => e.independent).length} / $total',
                  style: theme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                const Text(
                  'Correcte al prime tentativa sin adjuta',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  key: const Key('conversation-next'),
                  onPressed: () => next == null
                      ? context.go('/dialogos?nivello=${scene.level}')
                      : context.replace('/dialogos/${next.id}'),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text(
                    next == null ? 'Tote le dialogos' : 'Dialogo sequente',
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('conversation-restart'),
                  onPressed: _restart,
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Repeter le dialogo'),
                ),
              ],
            ),
          )
        : LearningPracticePanel(
            key: ValueKey((turn.activity.id, run)),
            activity: turn.activity,
            runId: run,
            slug: scene.slug,
            conversation: true,
            store: widget.store,
            initialInput:
                widget.store
                    .forRun(turn.activity.id, run)
                    .where((e) => e.kind == PracticeEventKind.answer)
                    .lastOrNull
                    ?.answer ??
                '',
            onAdvance: _advance,
          );

    return Column(
      key: _top,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(scene.title, fallback: '/dialogos?nivello=${scene.level}'),
        const SizedBox(height: 10),
        ScholaCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              if (MediaQuery.sizeOf(context).width >= 360) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    scene.image,
                    fit: BoxFit.cover,
                    width: wide ? 142 : 76,
                    height: wide ? 94 : 86,
                    excludeFromSemantics: true,
                  ),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nivello ${scene.level}   ·   ${done ? "Finite" : "Turno ${at + 1} / $total"}',
                      style: theme.labelLarge?.copyWith(
                        color: AppTheme.interactiveTextColor(context),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(scene.goal, style: theme.bodyMedium),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: at / total,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: chat),
              const SizedBox(width: 24),
              Expanded(child: response),
            ],
          )
        else if (done) ...[
          response,
          const SizedBox(height: 16),
          chat,
        ] else ...[
          chat,
          response,
        ],
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.speaker, this.line, {this.mine = false});
  final String speaker, line;
  final bool mine;
  @override
  Widget build(BuildContext context) {
    final accent = mine
        ? AppTheme.successBannerText(context)
        : AppTheme.interactiveTextColor(context);
    const round = Radius.circular(17);
    const corner = Radius.circular(4);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(
          bottom: 12,
          right: mine ? 0 : 24,
          left: mine ? 24 : 0,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: mine
              ? Color.alphaBlend(
                  const Color(0x2200B995),
                  AppTheme.cardColor(context),
                )
              : AppTheme.cardColor(context),
          border: Border.all(color: AppTheme.borderColor(context)),
          borderRadius: BorderRadius.only(
            topLeft: mine ? round : corner,
            topRight: mine ? corner : round,
            bottomLeft: round,
            bottomRight: round,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              speaker,
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 3),
            MeaningRichText(
              text: line,
              style: const TextStyle(fontSize: 17, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}
