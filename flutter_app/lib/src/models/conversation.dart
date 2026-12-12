import 'dart:convert';

import 'package:flutter/services.dart';

import 'learning_practice.dart';

/// A scene is separate from the short, single-question dialogue activities.
/// Only the current scene's turns are ever offered together.
class Conversation {
  Conversation.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      level = json['level'] as int,
      title = json['title'] as String,
      speaker = json['speaker'] as String,
      goal = json['goal'] as String,
      image = 'assets/images/course/${json['image']}.webp',
      closing = json['closing'] as String {
    turns = List.unmodifiable([
      for (final (index, turn) in (json['turns'] as List).indexed)
        ConversationTurn.fromJson(slug, index, turn as Map<String, dynamic>),
    ]);
  }

  final String id, title, speaker, goal, image, closing;
  final int level;
  String get slug => 'dialogos/$id';
  late final List<ConversationTurn> turns;

  static List<Conversation>? _scenes;
  static Future<List<Conversation>>? _loading;

  static Future<List<Conversation>> load() async {
    final cached = _scenes;
    if (cached != null) return cached;
    final loading = _loading ??= _read();
    try {
      return _scenes = await loading;
    } finally {
      if (identical(loading, _loading)) _loading = null;
    }
  }

  static Future<List<Conversation>> _read() async {
    final raw = await rootBundle.loadString(
      'assets/data/conversations.json',
      cache: false,
    );
    return List.unmodifiable(
      (jsonDecode(raw) as List).cast<Map<String, dynamic>>().map(
        Conversation.fromJson,
      ),
    );
  }
}

class ConversationTurn {
  const ConversationTurn(this.line, this.reply, this.activity);
  final String line, reply;
  final LearningActivity activity;

  factory ConversationTurn.fromJson(
    String slug,
    int index,
    Map<String, dynamic> data,
  ) {
    List<String> strings(String key) =>
        List<String>.unmodifiable(data[key] as List? ?? const []);
    final choices = strings('choices');
    final tiles = strings('tiles');
    final reply = data['reply'] as String;
    final mode = choices.isNotEmpty
        ? PracticeMode.dialogue
        : tiles.isNotEmpty
        ? PracticeMode.order
        : PracticeMode.cloze;

    return ConversationTurn(
      data['line'] as String,
      reply,
      LearningActivity(
        id: '$slug/${index + 1}',
        sourceSlug: slug,
        mode: mode,
        prompt:
            data['gap'] as String? ??
            (choices.isNotEmpty ? 'Elige tu responsa' : 'Construe tu responsa'),
        answers: mode == PracticeMode.cloze ? strings('words') : [reply],
        explanation: data['why'] as String,
        hint: data['hint'] as String,
        choices: choices,
        tiles: tiles,
      ),
    );
  }

  String responseFor(PracticeEvent event) {
    if (activity.mode != PracticeMode.cloze || event.correct != true) {
      return reply;
    }
    final accepted = activity.answers.firstWhere(
      (word) =>
          normalizePracticeAnswer(word) ==
          normalizePracticeAnswer(event.answer ?? ''),
      orElse: () => activity.answers.first,
    );
    return activity.prompt.replaceFirst('___', accepted);
  }
}
