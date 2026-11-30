import 'package:flutter/material.dart';
import 'package:pseudocode_apk/services/lesson_categories.dart';

export 'package:pseudocode_apk/services/lesson_categories.dart'
    show CategoryGroup, SubtopicGroup, LessonCategories;

// Shared course-outline layout for Lessons, Quizzes, Puzzles, and Code
// Simulation: one overview card with the language's progress ring, then
// category cards (compact ring + status) whose subtopics sit on a numbered
// timeline with their items.

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _blue = Color(0xFF1D4ED8);
const _green = Color(0xFF059669);
const outlineLineColor = Color(0xFFE2E8F0);

/// How an item type is named in the outline, e.g. lesson / lessons /
/// completed.
class OutlineNoun {
  const OutlineNoun(this.singular, this.plural, this.doneVerb);

  final String singular;
  final String plural;

  /// Past tense shown in progress text: "completed", "passed", "solved".
  final String doneVerb;

  String count(int n) => '$n ${n == 1 ? singular : plural}';

  static const lesson = OutlineNoun('lesson', 'lessons', 'completed');
  static const quiz = OutlineNoun('quiz', 'quizzes', 'finished');
  static const puzzle = OutlineNoun('puzzle', 'puzzles', 'solved');
  static const task = OutlineNoun('task', 'tasks', 'passed');
}

/// The language's overall progress: the only full summary on the page, so
/// categories can show their own progress compactly.
class CategoryOverviewCard extends StatelessWidget {
  const CategoryOverviewCard({
    super.key,
    required this.language,
    required this.noun,
    required this.completed,
    required this.total,
    required this.categoryCount,
    required this.subtopicCount,
    this.sequential = true,
  });

  final String language;
  final OutlineNoun noun;
  final int completed;
  final int total;
  final int categoryCount;
  final int subtopicCount;

  /// Items unlock one at a time (lessons, quizzes, puzzles).
  final bool sequential;

  @override
  Widget build(BuildContext context) {
    final ratio = total == 0 ? 0.0 : completed / total;
    final done = total > 0 && completed == total;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B2A6B), Color(0xFF1D4ED8)],
        ),
      ),
      child: Row(
        children: [
          ProgressRing(
            value: ratio,
            size: 68,
            stroke: 7,
            color: done ? const Color(0xFF34D399) : const Color(0xFF93C5FD),
            trackColor: Colors.white.withValues(alpha: 0.18),
            child: Text(
              '${(ratio * 100).round()}%',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  done
                      ? 'All $language ${noun.plural} ${noun.doneVerb}'
                      : '$completed of ${noun.count(total)} ${noun.doneVerb}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  done
                      ? 'Open any ${noun.singular} to review it.'
                      : sequential
                      ? '${_capitalize(noun.plural)} unlock one at a time, in '
                            'order.'
                      : 'Pick any ${noun.singular} below to work on it.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _OverviewChip(
                      icon: Icons.folder_rounded,
                      label:
                          '$categoryCount '
                          '${categoryCount == 1 ? 'category' : 'categories'}',
                    ),
                    _OverviewChip(
                      icon: Icons.topic_rounded,
                      label:
                          '$subtopicCount '
                          '${subtopicCount == 1 ? 'subtopic' : 'subtopics'}',
                    ),
                    _OverviewChip(
                      icon: Icons.checklist_rounded,
                      label: noun.count(total),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _capitalize(String text) =>
      text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}

class _OverviewChip extends StatelessWidget {
  const _OverviewChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// A circular progress indicator with content in the middle.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.child,
    this.size = 46,
    this.stroke = 4,
    this.color = _blue,
    this.trackColor = outlineLineColor,
  });

  final double value;
  final Widget child;
  final double size;
  final double stroke;
  final Color color;
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: value.clamp(0, 1),
              strokeWidth: stroke,
              strokeCap: StrokeCap.round,
              color: color,
              backgroundColor: trackColor,
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// "Categories" heading followed by one card per category.
class CategoryOutline<T> extends StatelessWidget {
  const CategoryOutline({
    super.key,
    required this.categories,
    required this.noun,
    required this.storageKey,
    required this.isDone,
    required this.itemBuilder,
    this.isLocked,
    this.isExpanded,
  });

  final List<CategoryGroup<T>> categories;
  final OutlineNoun noun;

  /// Distinguishes this outline's sections (e.g. 'quizzes-C++'), so each
  /// screen and language remembers its own open sections.
  final String storageKey;
  final bool Function(T item) isDone;
  final Widget Function(BuildContext context, T item) itemBuilder;

  /// Null when items never lock (Code Simulation).
  final bool Function(T item)? isLocked;

  /// Which categories start open; defaults to the first unfinished one.
  final bool Function(CategoryGroup<T> category)? isExpanded;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();
    final firstOpen = categories.indexWhere(
      (c) => c.items.any((item) => !isDone(item)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Categories',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: _ink,
          ),
        ),
        const SizedBox(height: 10),
        for (final (index, category) in categories.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: CategorySection<T>(
              key: PageStorageKey('$storageKey-${category.name}'),
              number: index + 1,
              category: category,
              noun: noun,
              isDone: isDone,
              isLocked: isLocked,
              itemBuilder: itemBuilder,
              initiallyExpanded:
                  isExpanded?.call(category) ??
                  index == (firstOpen == -1 ? 0 : firstOpen),
            ),
          ),
      ],
    );
  }
}

enum _CategoryStatus { completed, inProgress, locked }

/// One category: a header with a progress ring and status, then its
/// subtopics on a numbered timeline with their items.
class CategorySection<T> extends StatelessWidget {
  const CategorySection({
    super.key,
    required this.number,
    required this.category,
    required this.noun,
    required this.isDone,
    required this.itemBuilder,
    required this.initiallyExpanded,
    this.isLocked,
  });

  final int number;
  final CategoryGroup<T> category;
  final OutlineNoun noun;
  final bool Function(T item) isDone;
  final bool Function(T item)? isLocked;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final items = category.items;
    final done = items.where(isDone).length;
    final status = items.isNotEmpty && done == items.length
        ? _CategoryStatus.completed
        : isLocked != null && items.every(isLocked!)
        ? _CategoryStatus.locked
        : _CategoryStatus.inProgress;
    final ratio = items.isEmpty ? 0.0 : done / items.length;
    final subtopicCount = category.subtopics.length;
    final (statusLabel, statusColor, statusFill) = switch (status) {
      _CategoryStatus.completed => (
        'Completed',
        _green,
        const Color(0xFFD1FAE5),
      ),
      _CategoryStatus.inProgress => (
        done == 0 && isLocked == null ? 'Not started' : 'In progress',
        _blue,
        const Color(0xFFDBEAFE),
      ),
      _CategoryStatus.locked => ('Locked', _muted, const Color(0xFFF1F5F9)),
    };

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: outlineLineColor),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          maintainState: true,
          tilePadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          leading: ProgressRing(
            value: ratio,
            color: status == _CategoryStatus.completed ? _green : _blue,
            child: switch (status) {
              _CategoryStatus.completed => const Icon(
                Icons.check_rounded,
                size: 22,
                color: _green,
                semanticLabel: 'Category completed',
              ),
              _CategoryStatus.locked => const Icon(
                Icons.lock_rounded,
                size: 18,
                color: _muted,
                semanticLabel: 'Category locked',
              ),
              _CategoryStatus.inProgress => Text(
                '$number',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: _blue,
                ),
              ),
            },
          ),
          title: Text(
            category.name,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: _ink,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusFill,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: statusColor,
                    ),
                  ),
                ),
                Text(
                  '$subtopicCount '
                  '${subtopicCount == 1 ? 'subtopic' : 'subtopics'}'
                  '  ·  $done of ${noun.count(items.length)}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _muted,
                  ),
                ),
              ],
            ),
          ),
          children: [
            const Divider(height: 1, color: outlineLineColor),
            const SizedBox(height: 14),
            for (final (index, subtopic) in category.subtopics.indexed)
              _SubtopicGroup<T>(
                label: '$number.${index + 1}',
                subtopic: subtopic,
                isDone: isDone,
                itemBuilder: itemBuilder,
                isLast: index == category.subtopics.length - 1,
              ),
          ],
        ),
      ),
    );
  }
}

/// A subtopic on the category's timeline: a numbered node, its name and
/// progress, and its items, joined to the next subtopic by a rail.
class _SubtopicGroup<T> extends StatelessWidget {
  const _SubtopicGroup({
    required this.label,
    required this.subtopic,
    required this.isDone,
    required this.itemBuilder,
    required this.isLast,
  });

  /// Outline number, e.g. "2.1" for the first subtopic of category 2.
  final String label;
  final SubtopicGroup<T> subtopic;
  final bool Function(T item) isDone;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final items = subtopic.items;
    final done = items.where(isDone).length;
    final complete = items.isNotEmpty && done == items.length;
    // A Stack (not IntrinsicHeight) so items may contain LayoutBuilders.
    return Stack(
      children: [
        // Rail from this subtopic's node down to the next subtopic's node.
        if (!isLast)
          const Positioned(
            left: 19,
            top: 30,
            bottom: 4,
            child: SizedBox(
              width: 2,
              child: ColoredBox(color: outlineLineColor),
            ),
          ),
        Positioned(
          left: 0,
          top: 0,
          child: Container(
            width: 40,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: complete ? const Color(0xFFD1FAE5) : Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: complete ? _green : const Color(0xFFBFDBFE),
                width: 1.5,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: complete ? _green : _blue,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 52),
          child: Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 26,
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            subtopic.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                        ),
                      ),
                      Text(
                        '$done/${items.length} done',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: complete ? _green : _muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                for (final (i, item) in items.indexed)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i == items.length - 1 ? 0 : 10,
                    ),
                    child: itemBuilder(context, item),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The flat card style items use inside a category.
ShapeBorder outlineItemShape({required bool done}) => RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(14),
  side: BorderSide(color: done ? const Color(0xFFBBF7D0) : outlineLineColor),
);

Color outlineItemColor({required bool done}) =>
    done ? const Color(0xFFF7FDF9) : const Color(0xFFF8FAFC);
