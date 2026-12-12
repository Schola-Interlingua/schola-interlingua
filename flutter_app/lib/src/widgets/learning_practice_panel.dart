import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../models/learning_practice.dart';
import '../services/learning_activity_catalog.dart';
import '../services/learning_practice_store.dart';
import '../theme/app_theme.dart';
import 'practice_inputs.dart';

class LearningPracticePanel extends StatefulWidget {
  const LearningPracticePanel({
    super.key,
    required this.slug,
    this.store,
    this.catalog,
    this.playAudio,
    this.activity,
    this.runId,
    this.initialInput = '',
    this.onInputChanged,
    this.onAdvance,
    this.conversation = false,
  });
  final String slug;
  final LearningActivity? activity;
  final bool conversation;
  final String? runId;
  final String initialInput;
  final ValueChanged<String>? onInputChanged;
  final Future<void> Function(bool needsReview)? onAdvance;
  final LearningPracticeStore? store;
  final Future<LearningActivityCatalog>? catalog;

  /// Allows device-independent tests; production plays the bundled asset.
  final Future<void> Function(String asset)? playAudio;
  @override
  State<LearningPracticePanel> createState() => _LearningPracticePanelState();
}

class _ExerciseState {
  final started = DateTime.now();
  _ExerciseState({String? runId})
    : runId = runId ?? DateTime.now().microsecondsSinceEpoch.toString();
  final String runId;
  final support = <String>{};
  String input = '';
  String? feedback;
  bool solved = false;
  bool get independent => solved && checks == 1 && support.isEmpty;
  int plays = 0;
  int checks = 0;
}

class _LearningPracticePanelState extends State<LearningPracticePanel> {
  late Future<LearningActivityCatalog?> _loading;
  late LearningPracticeStore _store;
  final _input = TextEditingController();
  final _resultKey = GlobalKey();
  final _hintKey = GlobalKey();

  void _showResult({bool hint = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = (hint ? _hintKey : _resultKey).currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          duration: MediaQuery.disableAnimationsOf(target)
              ? Duration.zero
              : const Duration(milliseconds: 200),
        );
      }
    });
  }

  final _states = <String, _ExerciseState>{};
  final _indices = <PracticeMode, int>{};
  Map<PracticeMode, List<LearningActivity>>? _round;
  PracticeMode? _mode;
  bool _busy = false;
  bool _playing = false;
  String? _error;
  AudioPlayer? _player;
  int _generation = 0;
  int _eventSerial = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _store = widget.store ?? LearningPracticeStore.instance;
    // A supplied activity is already complete. In particular, opening a
    // conversation need not fetch every other exercise or the audio manifest.
    if (widget.activity != null) {
      _loading = _store.load().then((_) => null);
      return;
    }
    _loading = Future.wait([
      widget.catalog ?? LearningActivityCatalog.load(),
      _store.load(),
    ]).then((values) => values.first as LearningActivityCatalog);
  }

  @override
  void didUpdateWidget(covariant LearningPracticePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final dataChanged =
        oldWidget.store != widget.store ||
        oldWidget.catalog != widget.catalog ||
        (oldWidget.activity == null) != (widget.activity == null);
    if (dataChanged ||
        oldWidget.slug != widget.slug ||
        oldWidget.activity?.id != widget.activity?.id ||
        oldWidget.runId != widget.runId) {
      _generation++;
      unawaited(_player?.stop());
      _states.clear();
      _indices.clear();
      _round = null;
      _mode = null;
      _input.clear();
      _busy = false;
      _playing = false;
      _error = null;
      if (dataChanged) _load();
    }
  }

  @override
  void dispose() {
    _generation++;
    _input.dispose();
    unawaited(_player?.dispose());
    super.dispose();
  }

  void _prepare(LearningActivityCatalog? catalog) {
    if (widget.activity case final activity?) {
      _round = {
        for (final mode in PracticeMode.values)
          mode: mode == activity.mode ? [activity] : [],
      };
      _mode = activity.mode;
      final state = _ExerciseState(runId: widget.runId);
      final events = _store.forRun(activity.id, state.runId);
      for (final event in events) {
        state.support.addAll(event.support);
        state.plays = event.plays;
        state.checks = event.attemptNumber;
        if (event.kind == PracticeEventKind.answer) {
          state.input = event.answer ?? '';
          state.solved = event.correct == true;
          if (event.correct == false) state.support.add('retry');
          state.feedback = event.correct == true
              ? 'Correcte! ${activity.explanation}'
              : _retry(activity, state.input);
        } else if (event.kind == PracticeEventKind.reveal) {
          state.solved = true;
          state.feedback = _solution(activity);
        }
      }
      if (!state.solved) {
        if (state.input != widget.initialInput) state.feedback = null;
        state.input = widget.initialInput;
      }
      _states[activity.id] = state;
      _input.text = state.input;
      return;
    }
    _round = {
      for (final mode in PracticeMode.values) mode: _series(catalog!, mode),
    };
    _mode = _round![PracticeMode.dialogue]!.isNotEmpty
        ? PracticeMode.dialogue
        : PracticeMode.values.where((m) => _round![m]!.isNotEmpty).firstOrNull;
  }

  List<LearningActivity> _series(
    LearningActivityCatalog catalog,
    PracticeMode mode,
  ) {
    final items = catalog.forSource(widget.slug, mode);
    // Follow the authored progression from retrieval to inference.
    if (mode == PracticeMode.reading || items.length < 2) return items;
    final lastSeen = _store.lastSeenForSource(widget.slug);
    // Short phrases first for listening, then single words and long phrases.
    int rank(LearningActivity item) {
      if (mode != PracticeMode.dictation) return 0;
      final words = item.answers.first.split(' ').length;
      if (words < 3) return 1;
      return words <= 9 ? 0 : 2;
    }

    final unseen = DateTime(1970);
    items.sort((a, b) {
      final bySeen = (lastSeen[a.id] ?? unseen).compareTo(
        lastSeen[b.id] ?? unseen,
      );
      if (bySeen != 0) return bySeen;
      final byRank = rank(a).compareTo(rank(b));
      return byRank != 0 ? byRank : a.id.compareTo(b.id);
    });
    return items.take(8).toList();
  }

  void _restart(PracticeMode mode, List<LearningActivity> next) {
    setState(() {
      for (final item in _round![mode]!) {
        _states.remove(item.id);
      }
      _indices.remove(mode);
      _input.clear();
      _round![mode] = next;
      _error = null;
    });
  }

  Future<void> _record(
    LearningActivity activity,
    _ExerciseState state,
    PracticeEventKind kind, {
    String? answer,
    bool? correct,
  }) async {
    final now = DateTime.now();
    await _store.append(
      PracticeEvent(
        id: '${now.microsecondsSinceEpoch}-${_eventSerial++}',
        runId: state.runId,
        activityId: activity.id,
        sourceSlug: widget.slug,
        mode: activity.mode,
        kind: kind,
        at: now,
        support: state.support.toList(),
        plays: state.plays,
        attemptNumber: state.checks,
        elapsedMs: now.difference(state.started).inMilliseconds,
        answer: answer,
        correct: correct,
      ),
    );
  }

  Future<void> _action(Future<void> Function() action) async {
    if (_busy || _playing) return;
    final generation = _generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(
          () => _error = 'Non pote salvar le practica local. Essaya de novo.',
        );
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  Future<void> _listen(LearningActivity activity, _ExerciseState state) async {
    if (_busy || _playing) return;
    final generation = _generation;
    setState(() {
      _playing = true;
      _error = null;
    });
    try {
      if (widget.playAudio != null) {
        await widget.playAudio!(activity.audioAsset!);
      } else {
        final player = _player ??= AudioPlayer();
        await player.setAsset(activity.audioAsset!);
        if (!mounted || generation != _generation) return;
        await player.seek(Duration.zero);
        await player.play();
      }
      if (!mounted || generation != _generation) return;
      state.plays++;
      if (state.plays > 1) state.support.add('replay');
      await _record(activity, state, PracticeEventKind.audio);
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(
          () => _error =
              'Non pote reproducer o registrar le audio. Essaya de novo.',
        );
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _playing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<LearningActivityCatalog?>(
    future: _loading,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return ScholaCard(
          child: Column(
            children: [
              const Text('Non pote cargar le practica.'),
              TextButton(
                onPressed: () => setState(_load),
                child: const Text('Reprobar'),
              ),
            ],
          ),
        );
      }
      if (snapshot.connectionState != ConnectionState.done) {
        return const SizedBox.shrink();
      }
      final catalog = snapshot.data;
      if (_round == null) _prepare(catalog);
      if (_round!.values.every((items) => items.isEmpty)) {
        return const SizedBox.shrink();
      }
      final mode = _mode!;
      final activities = _round![mode]!;
      final index = _indices[mode] ?? 0;
      final missed = activities
          .where((a) => _states[a.id]?.independent != true)
          .toList();
      return ScholaCard(
        key: const Key('learning-practice-panel'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.activity == null) ...[
              Text(
                mode == PracticeMode.reading
                    ? 'Comprension del texto'
                    : 'Practica in contexto',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (_round!.values.where((items) => items.isNotEmpty).length > 1)
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  children: [
                    for (final choice in const [
                      PracticeMode.dialogue,
                      PracticeMode.order,
                      PracticeMode.rewrite,
                      PracticeMode.cloze,
                      PracticeMode.dictation,
                      PracticeMode.reading,
                    ])
                      if (_round![choice]!.isNotEmpty)
                        ChoiceChip(
                          key: ValueKey('practice-mode-${choice.name}'),
                          label: Text(switch (choice) {
                            PracticeMode.cloze => 'Completar',
                            PracticeMode.order => 'Ordinar',
                            _ => choice.label,
                          }),
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          side: BorderSide.none,
                          backgroundColor: AppTheme.surfaceVariant(context),
                          selectedColor: AppTheme.primaryLight,
                          labelStyle: TextStyle(
                            color: mode == choice
                                ? Colors.white
                                : AppTheme.textColor(context),
                            fontWeight: FontWeight.w600,
                          ),
                          avatar: Icon(
                            choice.icon,
                            size: 18,
                            color: mode == choice
                                ? Colors.white
                                : AppTheme.interactiveTextColor(context),
                          ),
                          showCheckmark: false,
                          selected: mode == choice,
                          onSelected: _busy || _playing
                              ? null
                              : (_) => setState(() {
                                  _mode = choice;
                                  final list = _round![choice]!;
                                  final nextIndex = _indices[choice] ?? 0;
                                  _input.text = nextIndex < list.length
                                      ? (_states[list[nextIndex].id]?.input ??
                                            '')
                                      : '';
                                  _error = null;
                                }),
                        ),
                  ],
                ),
              const SizedBox(height: 14),
            ],
            if (index >= activities.length) ...[
              Text(
                'Tu ha finite iste serie.',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                'Correcte sin adjuta al prime tentativa: ${activities.length - missed.length} / ${activities.length}',
              ),
              if (missed.isNotEmpty) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const Key('practice-retry-missed'),
                  onPressed: () => _restart(mode, missed),
                  icon: const Icon(Icons.replay_rounded),
                  label: Text('Revider le difficultates (${missed.length})'),
                ),
              ],
              TextButton(
                onPressed: () => _restart(mode, _series(catalog!, mode)),
                child: const Text('Nove session'),
              ),
            ] else
              _exercise(activities[index], index, activities.length),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  key: const Key('practice-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );

  Widget _exercise(LearningActivity activity, int index, int total) {
    final state = _states.putIfAbsent(activity.id, _ExerciseState.new);
    final locked = _busy || _playing;
    final aid = activity.hint == null ? 'first-letter' : 'context';
    final applied =
        widget.conversation ||
        activity.mode.isApplication ||
        activity.mode == PracticeMode.reading;
    final ordering = activity.mode == PracticeMode.order;
    final choice = activity.choices.isNotEmpty;
    final incomplete =
        ordering &&
            selectedTiles(activity.tiles, state.input).length <
                activity.tiles.length ||
        (choice || widget.conversation) && state.input.trim().isEmpty;
    void update(String value) {
      setState(() {
        state.input = value;
        if (_input.text != value) _input.text = value;
        state.feedback = null;
        _error = null;
      });
      widget.onInputChanged?.call(value);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              activity.mode.icon,
              size: 20,
              color: AppTheme.interactiveTextColor(context),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.conversation
                    ? activity.mode == PracticeMode.cloze
                          ? 'Completa tu responsa'
                          : 'Tu turno'
                    : activity.mode == PracticeMode.reading
                    ? 'Question'
                    : activity.mode.label,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            if (widget.activity == null) Text('${index + 1} / $total'),
          ],
        ),
        const SizedBox(height: 12),
        if (activity.context case final passage?) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant(context),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(passage, style: Theme.of(context).textTheme.bodyLarge),
          ),
          const SizedBox(height: 12),
        ],
        Text(
          activity.prompt,
          key: const Key('practice-prompt'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (activity.mode == PracticeMode.dictation) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('practice-audio'),
            onPressed: locked ? null : () => _listen(activity, state),
            icon: Icon(
              _playing ? Icons.hourglass_top : Icons.volume_up_rounded,
            ),
            label: Text(
              _playing
                  ? 'Ascoltante…'
                  : state.plays == 0
                  ? 'Ascoltar'
                  : 'Reascoltar (${state.plays})',
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (choice)
          PracticeChoices(
            activity: activity,
            input: state.input,
            locked: locked,
            solved: state.solved,
            incorrect: state.feedback != null && !state.solved,
            onChange: update,
          )
        else if (ordering) ...[
          if (!state.solved)
            SentenceTiles(
              activity: activity,
              runId: state.runId,
              input: state.input,
              locked: locked,
              onChange: update,
            )
          else if (!state.support.contains('reveal'))
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.surfaceVariant(context),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                state.input,
                key: const Key('practice-complete-sentence'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
        ] else
          TextField(
            key: const Key('practice-answer'),
            maxLines: activity.mode == PracticeMode.rewrite ? 3 : 1,
            minLines: 1,
            controller: _input,
            readOnly: state.solved || locked,
            maxLength: 300,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            onChanged: update,
            decoration: InputDecoration(
              labelText: activity.mode == PracticeMode.rewrite
                  ? 'Scribe le phrase complete'
                  : 'Scribe in Interlingua',
              counterText: '',
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (_) {
              if (!locked && !state.solved) _check(activity, state);
            },
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (!state.solved || !applied)
              FilledButton(
                key: const Key('practice-check'),
                onPressed: locked || state.solved || incomplete
                    ? null
                    : () => _check(activity, state),
                child: Text(widget.conversation ? 'Responder' : 'Verificar'),
              ),
            if (!state.solved) ...[
              OutlinedButton(
                key: const Key('practice-hint'),
                onPressed: locked || state.solved || state.support.contains(aid)
                    ? null
                    : () => _action(() async {
                        state.support.add(aid);
                        try {
                          await _record(
                            activity,
                            state,
                            PracticeEventKind.hint,
                          );
                          _showResult(hint: true);
                        } catch (_) {
                          state.support.remove(aid);
                          rethrow;
                        }
                      }),
                child: const Text('Indicio'),
              ),
              TextButton(
                key: const Key('practice-reveal'),
                onPressed: locked || state.solved
                    ? null
                    : () => _action(() async {
                        state.support.add('reveal');
                        try {
                          await _record(
                            activity,
                            state,
                            PracticeEventKind.reveal,
                          );
                        } catch (_) {
                          state.support.remove('reveal');
                          rethrow;
                        }
                        state.solved = true;
                        state.feedback = _solution(activity);
                        _showResult();
                      }),
                child: const Text('Vider responsa'),
              ),
            ],
            if (state.solved || !applied)
              TextButton(
                key: const Key('practice-next'),
                style: state.solved
                    ? TextButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Theme.of(
                          context,
                        ).colorScheme.onPrimary,
                      )
                    : null,
                onPressed: locked || (widget.onAdvance != null && !state.solved)
                    ? null
                    : () {
                        if (widget.onAdvance != null) {
                          _action(
                            () => widget.onAdvance!(
                              state.checks != 1 ||
                                  state.support.any((s) => s != 'replay'),
                            ),
                          );
                        } else {
                          setState(() {
                            _indices[activity.mode] = index + 1;
                            _input.clear();
                            _error = null;
                          });
                        }
                      },
                child: Text(
                  widget.activity == null && index + 1 == total
                      ? 'Vider resultato'
                      : widget.conversation
                      ? 'Continuar'
                      : 'Sequente',
                ),
              ),
          ],
        ),
        if (state.support.contains(aid) && !state.solved)
          Padding(
            key: _hintKey,
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              activity.hint ??
                  'Prime littera: ${activity.answers.first.substring(0, 1)}',
              key: const Key('practice-hint-text'),
            ),
          ),
        if (state.feedback != null)
          _Feedback(
            key: _resultKey,
            message: state.feedback!,
            solved: state.solved,
            revealed: state.support.contains('reveal'),
          ),
      ],
    );
  }

  String _solution(LearningActivity activity) {
    final answer = activity.answers.first;
    return 'Responsa: $answer${RegExp(r'[.!?]$').hasMatch(answer) ? '' : '.'} ${activity.explanation}';
  }

  String _retry(LearningActivity activity, String answer) {
    if (activity.mode == PracticeMode.order) {
      final tileIds = selectedTiles(activity.tiles, answer);
      final valid = activity.answers.map(
        (a) => selectedTiles(activity.tiles, a),
      );
      for (var i = 0; i < tileIds.length; i++) {
        if (!valid.any(
          (ids) =>
              ids.length > i &&
              ids.take(i + 1).join(',') == tileIds.take(i + 1).join(','),
        )) {
          return 'Non ancora. Reconsidera le fragmento ${i + 1}.';
        }
      }
    }
    if (activity.mode == PracticeMode.rewrite) {
      final words = normalizePracticeAnswer(answer).split(' ');
      final reference = normalizePracticeAnswer(
        activity.answers.first,
      ).split(' ');
      final position =
          words.indexed
              .where((e) => e.$1 >= reference.length || e.$2 != reference[e.$1])
              .firstOrNull
              ?.$1 ??
          words.length;
      return 'Compara tu phrase con le instruction. Revisa le parola ${position + 1}.';
    }
    return switch (activity.mode) {
      PracticeMode.dialogue => 'Non ancora. Que vole saper tu interlocutor?',
      PracticeMode.reading =>
        'Non ancora. Cerca un detalio que confirma tu responsa in le texto.',
      PracticeMode.dictation => 'Reascolta le audio e compara le parolas.',
      _ => 'Non ancora. Relege le phrase e essaya de novo.',
    };
  }

  void _check(LearningActivity activity, _ExerciseState state) {
    if (_input.text.trim().isEmpty) {
      setState(() => _error = 'Scribe un responsa ante verificar.');
      return;
    }
    if (activity.mode == PracticeMode.dictation && state.plays == 0) {
      setState(() => _error = 'Ascolta le audio ante verificar.');
      return;
    }
    _action(() async {
      final answer = _input.text.trim();
      final correct = activity.accepts(answer);
      state.checks++;
      try {
        await _record(
          activity,
          state,
          PracticeEventKind.answer,
          answer: answer,
          correct: correct,
        );
      } catch (_) {
        state.checks--;
        rethrow;
      }
      state.solved = correct;
      state.feedback = correct
          ? '${state.support.isEmpty && state.checks == 1 ? "Correcte sin adjuta!" : "Correcte post practica o adjuta."} ${activity.explanation}'
          : _retry(activity, answer);
      if (!correct) state.support.add('retry');
      _showResult();
    });
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback({
    super.key,
    required this.message,
    required this.solved,
    required this.revealed,
  });
  final String message;
  final bool solved, revealed;

  @override
  Widget build(BuildContext context) {
    final color = revealed
        ? AppTheme.interactiveTextColor(context)
        : solved
        ? AppTheme.successBannerText(context)
        : Theme.of(context).colorScheme.error;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        margin: const EdgeInsets.only(top: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              revealed
                  ? Icons.lightbulb_outline_rounded
                  : solved
                  ? Icons.check_circle_rounded
                  : Icons.refresh_rounded,
              color: color,
              size: 21,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                key: const Key('practice-feedback'),
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
