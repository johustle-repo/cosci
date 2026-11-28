import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:pseudocode_apk/app/routes/app_routes.dart';
import 'package:pseudocode_apk/models/lesson.dart';
import 'package:pseudocode_apk/providers/auth_provider.dart';
import 'package:pseudocode_apk/providers/language_selection_provider.dart';
import 'package:pseudocode_apk/services/lesson_language_policy.dart';
import 'package:pseudocode_apk/providers/lessons_provider.dart';
import 'package:pseudocode_apk/services/language_tracks.dart';
import 'package:pseudocode_apk/shared/widgets/app_scaffold.dart';
import 'package:pseudocode_apk/shared/widgets/language_filter_bar.dart'
    show LanguageTrackHeader;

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

  /// C++, Java, and JavaScript, plus any other track with lessons. 1st Year
  /// students only get C++ (see [LessonLanguagePolicy]).
  List<String> _pickerLanguages(BuildContext context, List<String> available) {
    final user = context.read<AuthProvider>().currentUser;
    final cppOnly = LessonLanguagePolicy.restrictsToCpp(
      role: user?.normalizedRole,
      yearLevel: user?.yearLevel,
    );
    if (cppOnly) return const [LanguageTracks.cpp];
    return {...LanguageTracks.ordered, ...available}.toList();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LessonsProvider>();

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
      body = _LanguagePicker(
        languages: _pickerLanguages(context, provider.languages),
        lessonsFor: (language) => provider.lessons
            .where((l) => LanguageTracks.normalize(l.language) == language)
            .toList(),
        isCompleted: provider.isCompleted,
        onSelected: (language) {
          setState(() => _language = language);
          // Keep Quizzes and Puzzles on the same language.
          final selection = context.read<LanguageSelectionProvider>();
          if (!(selection.selected.length == 1 &&
              selection.isSelected(language))) {
            selection.selectAll();
            selection.toggle(language);
          }
        },
      );
    } else {
      body = _LanguageLessons(
        language: _language!,
        provider: provider,
        onBack: () => setState(() => _language = null),
      );
    }

    // Back from a language's lessons returns to the language picker.
    final content = PopScope(
      canPop: _language == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _language != null) setState(() => _language = null);
      },
      child: Padding(padding: AppScaffold.pagePadding(context), child: body),
    );

    if (widget.embedded) {
      return content;
    }

    return AppScaffold(title: 'Lessons', body: content, maxContentWidth: 1280);
  }
}

/// First step of Lessons: choose a programming language. No lessons are
/// shown here.
class _LanguagePicker extends StatelessWidget {
  const _LanguagePicker({
    required this.languages,
    required this.lessonsFor,
    required this.isCompleted,
    required this.onSelected,
  });

  final List<String> languages;
  final List<Lesson> Function(String language) lessonsFor;
  final bool Function(String lessonId) isCompleted;
  final ValueChanged<String> onSelected;

  static const _icons = {
    LanguageTracks.cpp: Icons.memory_rounded,
    LanguageTracks.java: Icons.coffee_rounded,
    LanguageTracks.javascript: Icons.language_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF081B3D), Color(0xFF123C81)],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Choose a programming language',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Pick the language you want to study. Its lessons open next.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.76),
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        for (final language in languages)
          _LanguageCard(
            language: language,
            icon: _icons[language] ?? Icons.code_rounded,
            lessons: lessonsFor(language),
            isCompleted: isCompleted,
            onTap: () => onSelected(language),
          ),
      ],
    );
  }
}

class _LanguageCard extends StatelessWidget {
  const _LanguageCard({
    required this.language,
    required this.icon,
    required this.lessons,
    required this.isCompleted,
    required this.onTap,
  });

  final String language;
  final IconData icon;
  final List<Lesson> lessons;
  final bool Function(String lessonId) isCompleted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final empty = lessons.isEmpty;
    final done = lessons.where((l) => isCompleted(l.id)).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Opacity(
        opacity: empty ? 0.55 : 1,
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: empty ? null : onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF123D9B), Color(0xFF56C4FF)],
                      ),
                    ),
                    child: Icon(icon, color: Colors.white),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          language,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          empty
                              ? 'No lessons yet'
                              : '$done of ${lessons.length} lessons completed',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF475569),
                              ),
                        ),
                      ],
                    ),
                  ),
                  if (!empty)
                    const Icon(
                      Icons.arrow_forward_rounded,
                      color: Color(0xFF123D9B),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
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
        LanguageTrackHeader(
          language: language,
          completed: completedCount,
          total: track.length,
          unitLabel: 'lessons completed',
        ),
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
        for (final lesson in track)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _LessonCard(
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
                '${lesson.language} • ${lesson.difficulty} • ${lesson.errorFocus} focus',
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
