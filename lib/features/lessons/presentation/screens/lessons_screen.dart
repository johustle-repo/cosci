import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:pseudocode_apk/app/routes/app_routes.dart';
import 'package:pseudocode_apk/models/lesson.dart';
import 'package:pseudocode_apk/providers/lessons_provider.dart';
import 'package:pseudocode_apk/services/language_tracks.dart';
import 'package:pseudocode_apk/services/lesson_categories.dart';
import 'package:pseudocode_apk/shared/widgets/app_scaffold.dart';
import 'package:pseudocode_apk/shared/widgets/language_picker.dart';

class LessonsScreen extends StatefulWidget {
  const LessonsScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<LessonsScreen> createState() => _LessonsScreenState();
}

class _LessonsScreenState extends State<LessonsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<LessonsProvider>().loadLessons(forceRefresh: true);
    });
  }

  /// The language the student picked. Null shows the language picker first,
  /// so no lesson is visible until a programming language is chosen.
  String? _language;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LessonsProvider>();
    List<Lesson> trackOf(String language) => provider.lessons
        .where((l) => LanguageTracks.normalize(l.language) == language)
        .toList();

    final Widget body;
    if (provider.isLoading && provider.lessons.isEmpty) {
      body = const Center(child: CircularProgressIndicator());
    } else if (provider.errorMessage != null && provider.lessons.isEmpty) {
      body = _LessonsStateCard(
        icon: Icons.cloud_off_rounded,
        message: provider.errorMessage!,
        actionLabel: 'Try again',
        onPressed: () =>
            context.read<LessonsProvider>().loadLessons(forceRefresh: true),
      );
    } else if (_language == null) {
      body = LanguagePickerView(
        title: 'Choose a programming language',
        subtitle: 'Pick the language you want to study. Its lessons open next.',
        languages: pickerLanguagesFor(context, provider.languages),
        totalFor: (language) => trackOf(language).length,
        doneFor: (language) =>
            trackOf(language).where((l) => provider.isCompleted(l.id)).length,
        unitLabel: 'lessons completed',
        emptyLabel: 'No lessons yet',
        onSelected: (language) {
          setState(() => _language = language);
          selectOnlyLanguage(context, language);
        },
      );
    } else {
      body = _LanguageLessons(
        language: _language!,
        provider: provider,
        onBack: () => setState(() => _language = null),
      );
    }

    final content = LanguageBackScope(
      languageChosen: _language != null,
      onBack: () => setState(() => _language = null),
      child: Padding(padding: AppScaffold.pagePadding(context), child: body),
    );

    if (widget.embedded) {
      return content;
    }

    return AppScaffold(title: 'Lessons', body: content, maxContentWidth: 1280);
  }
}

/// Second step of Lessons: the lessons of the chosen language only.
class _LanguageLessons extends StatelessWidget {
  const _LanguageLessons({
    required this.language,
    required this.provider,
    required this.onBack,
  });

  final String language;
  final LessonsProvider provider;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final track = provider.lessons
        .where((l) => LanguageTracks.normalize(l.language) == language)
        .toList();
    final completedCount = track
        .where((l) => provider.isCompleted(l.id))
        .length;
    final next = provider.currentLessonFor(language);
    final categories = LessonCategories.group<Lesson>(
      track,
      categoryOf: (l) => l.categoryLabel,
      subtopicOf: (l) => l.subtopicLabel,
    );
    // Open the category holding the lesson to study next; when the track is
    // finished, open the first one.
    final openCategoryLesson = next ?? (track.isEmpty ? null : track.first);

    return ListView(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('Change language'),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '$language Lessons',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 12),
        if (track.isNotEmpty) ...[
          _TrackOverview(
            language: language,
            completed: completedCount,
            total: track.length,
            categoryCount: categories.length,
            subtopicCount: categories.fold(
              0,
              (sum, c) => sum + c.subtopics.length,
            ),
          ),
          const SizedBox(height: 18),
        ],
        if (next != null) ...[
          _RecommendationPanel(
            lessons: [next],
            completedCount: completedCount,
            totalCount: track.length,
          ),
          const SizedBox(height: 18),
        ],
        if (track.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: Text('No lessons for this language yet.')),
          ),
        if (categories.isNotEmpty) ...[
          Text(
            'Categories',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 10),
        ],
        for (final (index, category) in categories.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _CategorySection(
              // Keyed by language too, so switching language resets which
              // sections are open.
              key: PageStorageKey('lesson-category-$language-${category.name}'),
              number: index + 1,
              category: category,
              provider: provider,
              initiallyExpanded: category.items.contains(openCategoryLesson),
              blockerTitle: next?.title,
            ),
          ),
      ],
    );
  }
}

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _blue = Color(0xFF1D4ED8);
const _green = Color(0xFF059669);
const _line = Color(0xFFE2E8F0);

/// The language's overall progress: the only full summary on the page, so
/// categories can show their own progress compactly.
class _TrackOverview extends StatelessWidget {
  const _TrackOverview({
    required this.language,
    required this.completed,
    required this.total,
    required this.categoryCount,
    required this.subtopicCount,
  });

  final String language;
  final int completed;
  final int total;
  final int categoryCount;
  final int subtopicCount;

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
          _ProgressRing(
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
                      ? 'All $language lessons completed'
                      : '$completed of $total lessons completed',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  done
                      ? 'Open any lesson to review it.'
                      : 'Lessons unlock one at a time, in order.',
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
                      icon: Icons.menu_book_rounded,
                      label: '$total ${total == 1 ? 'lesson' : 'lessons'}',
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
class _ProgressRing extends StatelessWidget {
  const _ProgressRing({
    required this.value,
    required this.child,
    this.size = 46,
    this.stroke = 4,
    this.color = _blue,
    this.trackColor = _line,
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

enum _CategoryStatus { completed, inProgress, locked }

/// One lesson category: a header with a progress ring and status, then its
/// subtopics on a numbered timeline with their lessons.
class _CategorySection extends StatelessWidget {
  const _CategorySection({
    super.key,
    required this.number,
    required this.category,
    required this.provider,
    required this.initiallyExpanded,
    this.blockerTitle,
  });

  final int number;
  final CategoryGroup<Lesson> category;
  final LessonsProvider provider;
  final bool initiallyExpanded;
  final String? blockerTitle;

  @override
  Widget build(BuildContext context) {
    final lessons = category.items;
    final done = lessons.where((l) => provider.isCompleted(l.id)).length;
    final status = lessons.isNotEmpty && done == lessons.length
        ? _CategoryStatus.completed
        : lessons.every((l) => !provider.isUnlocked(l.id))
        ? _CategoryStatus.locked
        : _CategoryStatus.inProgress;
    final ratio = lessons.isEmpty ? 0.0 : done / lessons.length;
    final subtopicCount = category.subtopics.length;
    final (statusLabel, statusColor, statusFill) = switch (status) {
      _CategoryStatus.completed => (
        'Completed',
        _green,
        const Color(0xFFD1FAE5),
      ),
      _CategoryStatus.inProgress => (
        'In progress',
        _blue,
        const Color(0xFFDBEAFE),
      ),
      _CategoryStatus.locked => ('Locked', _muted, const Color(0xFFF1F5F9)),
    };

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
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
          leading: _ProgressRing(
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
                  '  ·  $done of ${lessons.length} '
                  '${lessons.length == 1 ? 'lesson' : 'lessons'}',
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
            const Divider(height: 1, color: _line),
            const SizedBox(height: 14),
            for (final (index, subtopic) in category.subtopics.indexed)
              _SubtopicGroup(
                label: '$number.${index + 1}',
                subtopic: subtopic,
                provider: provider,
                isLast: index == category.subtopics.length - 1,
                blockerTitle: blockerTitle,
              ),
          ],
        ),
      ),
    );
  }
}

/// A subtopic on the category's timeline: a numbered node, its name and
/// progress, and its lessons, joined to the next subtopic by a rail.
class _SubtopicGroup extends StatelessWidget {
  const _SubtopicGroup({
    required this.label,
    required this.subtopic,
    required this.provider,
    required this.isLast,
    this.blockerTitle,
  });

  /// Outline number, e.g. "2.1" for the first subtopic of category 2.
  final String label;
  final SubtopicGroup<Lesson> subtopic;
  final LessonsProvider provider;
  final bool isLast;
  final String? blockerTitle;

  @override
  Widget build(BuildContext context) {
    final lessons = subtopic.items;
    final done = lessons.where((l) => provider.isCompleted(l.id)).length;
    final complete = lessons.isNotEmpty && done == lessons.length;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Timeline: the node, then a rail down to the next subtopic.
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Container(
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
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: _line,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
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
                          '$done/${lessons.length} done',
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
                  for (final (i, lesson) in lessons.indexed)
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: i == lessons.length - 1 ? 0 : 10,
                      ),
                      child: _LessonCard(
                        lesson: lesson,
                        completed: provider.isCompleted(lesson.id),
                        locked: !provider.isUnlocked(lesson.id),
                        blockerTitle: blockerTitle,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LessonsStateCard extends StatelessWidget {
  const _LessonsStateCard({
    required this.icon,
    required this.message,
    required this.actionLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String message;
  final String actionLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 42),
              const SizedBox(height: 14),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 18),
              FilledButton(onPressed: onPressed, child: Text(actionLabel)),
            ],
          ),
        ),
      ),
    );
  }
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({
    required this.lesson,
    required this.completed,
    required this.locked,
    this.blockerTitle,
  });

  final Lesson lesson;
  final bool completed;
  final bool locked;

  /// Title of the lesson that must be completed before this one unlocks.
  final String? blockerTitle;

  void _showLockedMessage(BuildContext context) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          blockerTitle == null
              ? 'Complete the current lesson to unlock this one.'
              : 'Complete "$blockerTitle" first to unlock this lesson.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = MediaQuery.sizeOf(context).width < 600;
    return Opacity(
      opacity: locked ? 0.55 : 1,
      child: Card(
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        margin: EdgeInsets.zero,
        color: completed ? const Color(0xFFF7FDF9) : const Color(0xFFF8FAFC),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: completed ? const Color(0xFFBBF7D0) : _line),
        ),
        child: InkWell(
          onTap: locked
              ? () => _showLockedMessage(context)
              : () => Navigator.pushNamed(
                  context,
                  AppRoutes.lessonDetail,
                  arguments: lesson,
                ),
          child: Padding(
            padding: EdgeInsets.all(isPhone ? 14 : 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: isPhone ? 44 : 54,
                  height: isPhone ? 44 : 54,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(isPhone ? 14 : 18),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF123D9B), Color(0xFF56C4FF)],
                    ),
                  ),
                  child: Icon(
                    locked ? Icons.lock_rounded : Icons.menu_book_rounded,
                    color: Colors.white,
                    semanticLabel: locked ? 'Locked lesson' : null,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (completed) ...[
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 18,
                              color: Color(0xFF059669),
                              semanticLabel: 'Completed lesson',
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              lesson.title,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          if (!isPhone)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                color: const Color(0xFFEAF3FF),
                              ),
                              child: Text(
                                '${lesson.language} • ${lesson.estimatedMinutes} min',
                                style: const TextStyle(
                                  color: Color(0xFF123D9B),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (isPhone) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: const Color(0xFFEAF3FF),
                            ),
                            child: Text(
                              '${lesson.language} • ${lesson.estimatedMinutes} min',
                              style: const TextStyle(
                                color: Color(0xFF123D9B),
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        lesson.description,
                        style: Theme.of(context).textTheme.bodyMedium,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              locked
                                  ? 'Locked · complete the previous ${lesson.language} lesson'
                                  : completed
                                  ? 'Review lesson'
                                  : 'Open lesson',
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    color: locked
                                        ? const Color(0xFF64748B)
                                        : const Color(0xFF123D9B),
                                  ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            locked
                                ? Icons.lock_outline_rounded
                                : Icons.arrow_forward_rounded,
                            size: 18,
                            color: locked
                                ? const Color(0xFF64748B)
                                : const Color(0xFF123D9B),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecommendationPanel extends StatelessWidget {
  const _RecommendationPanel({
    required this.lessons,
    required this.completedCount,
    required this.totalCount,
  });
  final List<Lesson> lessons;
  final int completedCount;
  final int totalCount;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Recommended next lessons',
    child: Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: Color(0xFF047857)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Recommended next',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF064E3B),
                  ),
                ),
              ),
              Text(
                '$completedCount/$totalCount completed',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF047857),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Lessons unlock one at a time. Finish this one to open the next.',
            style: TextStyle(fontSize: 13, color: Color(0xFF475569)),
          ),
          const SizedBox(height: 12),
          ...lessons.map(
            (lesson) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: Colors.white,
                child: Text(
                  '${lesson.sortOrder}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF047857),
                  ),
                ),
              ),
              title: Text(
                lesson.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '${lesson.categoryLabel} › ${lesson.subtopicLabel} • ${lesson.difficulty}',
              ),
              trailing: const Icon(Icons.arrow_forward_rounded),
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.lessonDetail,
                arguments: lesson,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
