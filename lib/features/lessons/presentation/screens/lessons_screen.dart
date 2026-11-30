import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:pseudocode_apk/app/routes/app_routes.dart';
import 'package:pseudocode_apk/models/lesson.dart';
import 'package:pseudocode_apk/providers/lessons_provider.dart';
import 'package:pseudocode_apk/services/language_tracks.dart';
import 'package:pseudocode_apk/shared/widgets/app_scaffold.dart';
import 'package:pseudocode_apk/shared/widgets/category_outline.dart';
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
          CategoryOverviewCard(
            language: language,
            noun: OutlineNoun.lesson,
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
        CategoryOutline<Lesson>(
          categories: categories,
          noun: OutlineNoun.lesson,
          storageKey: 'lessons-$language',
          isDone: (l) => provider.isCompleted(l.id),
          isLocked: (l) => !provider.isUnlocked(l.id),
          itemBuilder: (context, lesson) => _LessonCard(
            lesson: lesson,
            completed: provider.isCompleted(lesson.id),
            locked: !provider.isUnlocked(lesson.id),
            blockerTitle: next?.title,
          ),
        ),
      ],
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
        color: outlineItemColor(done: completed),
        shape: outlineItemShape(done: completed),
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
