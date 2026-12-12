import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme/app_theme.dart';

Future<void> showWordMeaningMenu({
  required BuildContext context,
  required Offset globalPosition,
  required String word,
  bool unfocus = false,
}) async {
  final AppController controller = AppStateScope.of(context);
  final clean = AppController.normalizeTerm(word);
  final String? translation = controller.resolveMeaning(
    clean,
    controller.selectedLanguage,
  );
  if (translation == null || translation.trim().isEmpty) {
    return;
  }

  if (unfocus) FocusScope.of(context).unfocus();
  final bool isFavorite = controller.isFavoriteWord(clean);
  final RenderBox overlay =
      Overlay.of(context).context.findRenderObject()! as RenderBox;
  const double popupWidth = 232;
  const double popupHeight = 66;
  const double edgePadding = 12;
  const double gap = 6;

  final double left = math.min(
    math.max(edgePadding, globalPosition.dx - (popupWidth / 2)),
    overlay.size.width - popupWidth - edgePadding,
  );
  final double top = math.max(
    edgePadding,
    globalPosition.dy - popupHeight - gap,
  );
  final RelativeRect position = RelativeRect.fromLTRB(
    left,
    top,
    math.max(edgePadding, overlay.size.width - left - popupWidth),
    math.max(edgePadding, overlay.size.height - top - popupHeight),
  );

  await showMenu<void>(
    context: context,
    position: position,
    color: Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF173251)
        : const Color(0xFFF7FBFF),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: AppTheme.borderColor(context)),
    ),
    items: <PopupMenuEntry<void>>[
      PopupMenuItem<void>(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: SizedBox(
          width: 190,
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  translation,
                  style: TextStyle(
                    color: AppTheme.textColor(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton(
                key: ValueKey<String>('favorite-word-$clean'),
                onPressed: () {
                  controller.toggleFavoriteWord(clean);
                  Navigator.of(context).pop();
                },
                tooltip: isFavorite
                    ? 'Retirar del favoritos'
                    : 'Adder al favoritos',
                style: IconButton.styleFrom(
                  backgroundColor: isFavorite
                      ? const Color(0xFFE54867).withValues(alpha: 0.16)
                      : AppTheme.surfaceVariant(context),
                  side: BorderSide(
                    color: isFavorite
                        ? const Color(0xFFE54867)
                        : AppTheme.borderColor(context),
                  ),
                  minimumSize: const Size(34, 34),
                  maximumSize: const Size(34, 34),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 19,
                  color: isFavorite
                      ? const Color(0xFFE54867)
                      : AppTheme.mutedTextColor(context),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class MeaningRichText extends StatefulWidget {
  const MeaningRichText({super.key, required this.text, this.style});

  final String text;
  final TextStyle? style;

  @override
  State<MeaningRichText> createState() => _MeaningRichTextState();
}

class _MeaningRichTextState extends State<MeaningRichText> {
  static final _word = RegExp(r'[\p{L}\d]+(?:-[\p{L}\d]+)*', unicode: true);
  final _taps = <TapGestureRecognizer>[];
  (AppController, bool, String, String, Color)? _rendered;
  TextSpan? _paragraph;

  void _clearRecognizers() {
    for (final tap in _taps) {
      tap.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _clearRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final activeColor = AppTheme.interactiveTextColor(context);
    final key = (
      controller,
      controller.vocabLoaded,
      controller.selectedLanguage,
      widget.text,
      activeColor,
    );
    // Progress and favorite notifications do not change word availability.
    if (_rendered != key) {
      _clearRecognizers();
      _paragraph = _buildParagraph(controller, activeColor);
      _rendered = key;
    }
    return Text.rich(
      _paragraph!,
      style: widget.style ?? Theme.of(context).textTheme.bodyLarge,
    );
  }

  TextSpan _buildParagraph(AppController controller, Color activeColor) {
    final text = widget.text;
    // Resolve repeated words once, including misses. Retain only recognizers
    // used by the displayed paragraph after this build.
    final byWord = <String, TapGestureRecognizer?>{};
    final activeStyle = TextStyle(
      decoration: TextDecoration.underline,
      decorationStyle: TextDecorationStyle.dotted,
      decorationColor: activeColor.withValues(alpha: .65),
      color: activeColor,
    );
    // Keep punctuation and spaces in the same paragraph as the tappable
    // words so Flutter can break lines normally on small screens.
    final spans = <TextSpan>[];
    var start = 0;
    for (final match in _word.allMatches(text)) {
      final word = match.group(0)!;
      final clean = word.toLowerCase();
      final tap = byWord.putIfAbsent(clean, () {
        if (controller.resolveMeaning(clean, controller.selectedLanguage) ==
            null) {
          return null;
        }
        final recognizer = TapGestureRecognizer()
          ..onTapUp = (details) => showWordMeaningMenu(
            context: context,
            globalPosition: details.globalPosition,
            word: clean,
          );
        _taps.add(recognizer);
        return recognizer;
      });
      if (tap == null) continue;
      if (start < match.start) {
        spans.add(TextSpan(text: text.substring(start, match.start)));
      }
      spans.add(
        TextSpan(
          text: word,
          style: activeStyle,
          recognizer: tap,
          mouseCursor: SystemMouseCursors.click,
        ),
      );
      start = match.end;
    }
    if (start < text.length) spans.add(TextSpan(text: text.substring(start)));
    return TextSpan(children: spans);
  }
}
