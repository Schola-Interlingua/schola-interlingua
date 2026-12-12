import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/course_seed.dart';
import '../models/course_models.dart';
import '../theme/app_theme.dart';
import '../widgets/learning_practice_panel.dart';

/// Short practice without replacing the student's active guided session.
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key});

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  CourseLevel level = courseLevels.first;
  CourseItemRef? topic;

  @override
  Widget build(BuildContext context) {
    final items = level.sections.expand((s) => s.items);
    final topics = items.where(
      (i) =>
          i.kind == CourseItemKind.lesson ||
          i.kind == CourseItemKind.vocabulary,
    );
    final selected = topic ?? topics.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Retornar',
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/'),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            Expanded(
              child: Text(
                'Practica libere',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide =
                constraints.maxWidth >= 346 &&
                MediaQuery.textScalerOf(context).scale(16) <= 18;
            final levels = _Selector<CourseLevel>(
              value: level,
              label: 'Nivello',
              items: {for (final l in courseLevels) l: l.title},
              onChanged: (l) => setState(() {
                level = l;
                topic = null;
              }),
            );
            final themes = _Selector<CourseItemRef>(
              value: selected,
              label: 'Thema',
              items: {for (final t in topics) t: t.title},
              onChanged: (item) => setState(() => topic = item),
            );
            return wide
                ? Row(
                    children: [
                      Expanded(flex: 2, child: levels),
                      const SizedBox(width: 12),
                      Expanded(flex: 3, child: themes),
                    ],
                  )
                : Column(
                    children: [levels, const SizedBox(height: 12), themes],
                  );
          },
        ),
        const SizedBox(height: 16),
        Material(
          color: AppTheme.cardColor(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: AppTheme.borderColor(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            key: const Key('practice-conversations'),
            leading: Icon(
              Icons.forum_rounded,
              color: AppTheme.interactiveTextColor(context),
            ),
            title: const Text('Dialogos'),
            subtitle: const Text('Conversa in quatro turnos.'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push(
              '/dialogos?nivello=${courseLevels.indexOf(level) + 1}',
            ),
          ),
        ),
        const SizedBox(height: 16),
        LearningPracticePanel(slug: selected.slug),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => context.push('/lesson/${selected.slug}'),
          icon: const Icon(Icons.menu_book_rounded),
          label: Text('Consultar le material · ${selected.title}'),
        ),
        const SizedBox(height: 24),
        Text(
          'Leger e responder',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 6),
        for (final reading in items.where(
          (i) => i.kind == CourseItemKind.reading,
        ))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/images/course/thumb-lectura-${reading.slug}.webp',
                width: 76,
                height: 52,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
            title: Text(reading.title),
            subtitle: Text(
              '4 questiones',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppTheme.mutedTextColor(context),
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/reading/${reading.slug}'),
          ),
      ],
    );
  }
}

class _Selector<T extends Object> extends StatelessWidget {
  const _Selector({
    required this.value,
    required this.items,
    required this.label,
    required this.onChanged,
  });
  final T value;
  final Map<T, String> items;
  final String label;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) => DropdownButtonHideUnderline(
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        fillColor: AppTheme.cardColor(context),
      ),
      child: DropdownButton<T>(
        isDense: true,
        isExpanded: true,
        value: value,
        dropdownColor: AppTheme.cardColor(context),
        items: [
          for (final entry in items.entries)
            DropdownMenuItem(
              value: entry.key,
              child: Text(entry.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (item) {
          if (item != null) onChanged(item);
        },
      ),
    ),
  );
}
