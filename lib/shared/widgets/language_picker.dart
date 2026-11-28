import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:pseudocode_apk/providers/auth_provider.dart';
import 'package:pseudocode_apk/providers/language_selection_provider.dart';
import 'package:pseudocode_apk/services/language_tracks.dart';
import 'package:pseudocode_apk/services/lesson_language_policy.dart';

/// Languages offered by the "choose a language first" step of Lessons,
/// Quizzes, Puzzles, and Code Simulation: C++, Java, and JavaScript plus any
/// other track that has content. 1st Year students only get C++ (see
/// [LessonLanguagePolicy]).
List<String> pickerLanguagesFor(
  BuildContext context,
  Iterable<String> available,
) {
  final user = context.read<AuthProvider>().currentUser;
  final cppOnly = LessonLanguagePolicy.restrictsToCpp(
    role: user?.normalizedRole,
    yearLevel: user?.yearLevel,
  );
  if (cppOnly) return const [LanguageTracks.cpp];
  return {
    ...LanguageTracks.ordered,
    ...LanguageTracks.available(available),
  }.toList();
}

/// Makes [language] the only selected track, so the screen shows just that
/// language and the other tabs open on it too.
void selectOnlyLanguage(BuildContext context, String language) {
  final selection = context.read<LanguageSelectionProvider>();
  if (selection.selected.length == 1 && selection.isSelected(language)) return;
  selection.selectAll();
  selection.toggle(language);
}

/// First step of a learning tab: the student picks a programming language
/// before any lesson, quiz, puzzle, or simulation is shown.
class LanguagePickerView extends StatelessWidget {
  const LanguagePickerView({
    super.key,
    required this.title,
    required this.subtitle,
    required this.languages,
    required this.totalFor,
    required this.doneFor,
    required this.unitLabel,
    required this.emptyLabel,
    required this.onSelected,
    this.padding = EdgeInsets.zero,
  });

  final String title;
  final String subtitle;
  final List<String> languages;
  final int Function(String language) totalFor;
  final int Function(String language) doneFor;

  /// Shown after the counts, e.g. "lessons completed".
  final String unitLabel;

  /// Shown when a language has no content, e.g. "No lessons yet".
  final String emptyLabel;
  final ValueChanged<String> onSelected;
  final EdgeInsetsGeometry padding;

  static const _icons = {
    LanguageTracks.cpp: Icons.memory_rounded,
    LanguageTracks.java: Icons.coffee_rounded,
    LanguageTracks.javascript: Icons.language_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: padding,
      physics: const AlwaysScrollableScrollPhysics(),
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
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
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
            total: totalFor(language),
            done: doneFor(language),
            unitLabel: unitLabel,
            emptyLabel: emptyLabel,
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
    required this.total,
    required this.done,
    required this.unitLabel,
    required this.emptyLabel,
    required this.onTap,
  });

  final String language;
  final IconData icon;
  final int total;
  final int done;
  final String unitLabel;
  final String emptyLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final empty = total == 0;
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
                          empty ? emptyLabel : '$done of $total $unitLabel',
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

/// Header of the second step: names the chosen language and offers a way
/// back to the language choice.
class LanguageChangeBar extends StatelessWidget {
  const LanguageChangeBar({
    super.key,
    required this.language,
    required this.onChange,
  });

  final String language;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF123D9B),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            language,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ),
        const Spacer(),
        TextButton.icon(
          onPressed: onChange,
          icon: const Icon(Icons.swap_horiz_rounded),
          label: const Text('Change language'),
        ),
      ],
    );
  }
}

/// While a language is chosen, the Back button returns to the language
/// choice instead of leaving the screen.
class LanguageBackScope extends StatelessWidget {
  const LanguageBackScope({
    super.key,
    required this.languageChosen,
    required this.onBack,
    required this.child,
  });

  final bool languageChosen;
  final VoidCallback onBack;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !languageChosen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && languageChosen) onBack();
      },
      child: child,
    );
  }
}
