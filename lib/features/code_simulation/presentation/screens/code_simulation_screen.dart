import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:pseudocode_apk/features/gamification/presentation/widgets/activity_gamification_card.dart';
import 'package:pseudocode_apk/features/gamification/presentation/widgets/reward_popup_dialog.dart';
import 'package:pseudocode_apk/providers/gamification_provider.dart';
import 'package:pseudocode_apk/services/lesson_language_policy.dart';
import 'package:pseudocode_apk/providers/auth_provider.dart';
import 'package:pseudocode_apk/providers/simulation_provider.dart';
import 'package:pseudocode_apk/services/compiler_service.dart';
import 'package:pseudocode_apk/services/code_explainer.dart';
import 'package:pseudocode_apk/shared/widgets/category_outline.dart';
import 'package:pseudocode_apk/services/error_diagnosis.dart';
import 'package:pseudocode_apk/services/code_simulation_service.dart';
import 'package:pseudocode_apk/models/code_simulation_activity.dart';
import 'package:pseudocode_apk/shared/widgets/app_scaffold.dart';
import 'package:pseudocode_apk/shared/widgets/language_picker.dart';

String _taskDisplayTitle(CodeSimulationActivity activity) {
  final goal = activity.problemGoal.trim();
  if (goal.isNotEmpty && goal.length <= 90) return goal;

  final lessonTitle = activity.title
      .replaceFirst(RegExp(r'\s*[—-]\s*Interactive Simulation\s*$'), '')
      .trim();
  if (lessonTitle.toLowerCase().startsWith('practice task:')) {
    return lessonTitle;
  }
  return lessonTitle.isEmpty
      ? 'Coding Practice Task'
      : 'Practice: $lessonTitle';
}

class CodeSimulationScreen extends StatefulWidget {
  const CodeSimulationScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<CodeSimulationScreen> createState() => _CodeSimulationScreenState();
}

class _CodeSimulationScreenState extends State<CodeSimulationScreen> {
  late final TextEditingController _controller;
  String _taskLanguage = 'All';
  String _taskDifficulty = 'All';

  /// The language picked on the first step. Null shows the language picker
  /// before any simulation task (except when practising from a lesson).
  String? _pickedLanguage;

  String _languageGroup(CodeSimulationActivity activity) {
    final language = activity.language.trim().toLowerCase();
    if (language == 'java') return 'Java';
    if (language == 'javascript' || language == 'js') return 'JavaScript';
    return 'C++';
  }

  Future<void> _selectLanguageGroup(String language) async {
    final provider = context.read<SimulationProvider>();
    var effectiveLanguage = language;
    var matches = provider.activities.where((activity) {
      return (language == 'All' || _languageGroup(activity) == language) &&
          (_taskDifficulty == 'All' || activity.difficulty == _taskDifficulty);
    }).toList();

    // Once a language is picked, stay on it even when the difficulty filter
    // leaves no tasks.
    if (matches.isEmpty && language != 'All' && _pickedLanguage == null) {
      effectiveLanguage = 'All';
      matches = provider.activities.where((activity) {
        return _taskDifficulty == 'All' ||
            activity.difficulty == _taskDifficulty;
      }).toList();
    }

    setState(() => _taskLanguage = effectiveLanguage);
    if (matches.isEmpty ||
        matches.any((item) => item.id == provider.selectedActivity?.id)) {
      return;
    }

    provider.selectActivity(matches.first);
    await provider.restoreDraft();
    if (!mounted) return;
    _controller.text = provider.sampleCode;
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    final provider = context.read<SimulationProvider>();
    _controller = TextEditingController(text: provider.sampleCode);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // 1st Year students practise in C++ only.
      final user = context.read<AuthProvider>().currentUser;
      context.read<SimulationProvider>().restrictToCpp(
        LessonLanguagePolicy.restrictsToCpp(
          role: user?.normalizedRole,
          yearLevel: user?.yearLevel,
        ),
      );
      _controller.text = context.read<SimulationProvider>().sampleCode;
      await context.read<SimulationProvider>().loadActivities();
      if (mounted) {
        _controller.text = context.read<SimulationProvider>().sampleCode;
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _markSimulationComplete() async {
    final activity = context.read<SimulationProvider>().selectedActivity;
    final reward = await context
        .read<GamificationProvider>()
        .completeSimulationLesson(
          lessonId: activity?.id ?? 'simulation-intro',
          title: activity?.title ?? 'Introduction to Co-Sci simulation',
        );

    if (!mounted) {
      return;
    }

    if (reward != null) {
      await RewardPopupDialog.show(context, reward);
      if (!mounted) {
        return;
      }
      context.read<GamificationProvider>().clearLatestReward();
      return;
    }

    final gamification = context.read<GamificationProvider>();
    final message = gamification.errorMessage ?? gamification.statusMessage;
    if (message != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
      );
    }
  }

  Future<void> _runSimulation() async {
    await context.read<SimulationProvider>().runCode();
    if (!mounted) {
      return;
    }

    final provider = context.read<SimulationProvider>();
    final message = provider.lastRunSuccessful
        ? '${provider.selectedLanguage.label} compiled and ran. Submit to verify the solution logic.'
        : '${provider.selectedLanguage.label} simulation found an issue.';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
    );
  }

  Future<void> _submitActivity() async {
    final provider = context.read<SimulationProvider>();
    final isCorrect = await provider.submitSelectedActivity();
    if (!mounted) {
      return;
    }

    _controller.text = provider.sampleCode;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isCorrect
            ? const Color(0xFF166534)
            : const Color(0xFFB45309),
        content: Text(provider.activityFeedback ?? 'Task submitted.'),
        duration: const Duration(seconds: 3),
      ),
    );

    if (isCorrect) {
      await _markSimulationComplete();
    }
  }

  /// Opens [activity] in the editor, restoring the student's saved draft.
  Future<void> _chooseTask(CodeSimulationActivity activity) async {
    final provider = context.read<SimulationProvider>();
    if (provider.selectedActivity?.id == activity.id) return;
    provider.selectActivity(activity);
    await provider.restoreDraft();
    if (!mounted) return;
    _controller.text = provider.sampleCode;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final simulationProvider = context.watch<SimulationProvider>();
    final gamificationProvider = context.watch<GamificationProvider>();
    final selectedActivity = simulationProvider.selectedActivity;
    final visibleActivities = simulationProvider.activities.where((activity) {
      return (_taskLanguage == 'All' ||
              _languageGroup(activity) == _taskLanguage) &&
          (_taskDifficulty == 'All' || activity.difficulty == _taskDifficulty);
    }).toList();
    final languageCounts = <String, int>{
      for (final language in const ['C++', 'Java', 'JavaScript'])
        language: simulationProvider.activities
            .where(
              (activity) =>
                  _languageGroup(activity) == language &&
                  (_taskDifficulty == 'All' ||
                      activity.difficulty == _taskDifficulty),
            )
            .length,
    };
    final lineCount = _controller.text.split('\n').length.clamp(1, 999);
    final passedTitles = {
      for (final attempt in simulationProvider.attemptHistory)
        if (attempt.passed) attempt.title,
    };
    final taskCategories = LessonCategories.group<CodeSimulationActivity>(
      visibleActivities,
      categoryOf: (a) => a.categoryLabel,
      subtopicOf: (a) => a.subtopicLabel,
    );

    final content = Padding(
      padding: AppScaffold.pagePadding(context),
      child: ListView(
        children: [
          Container(
            padding: EdgeInsets.all(
              MediaQuery.sizeOf(context).width < 600 ? 18 : 22,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF071A3B),
                  Color(0xFF0D285A),
                  Color(0xFF123C81),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF123D9B).withValues(alpha: 0.16),
                  blurRadius: 28,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: Colors.white.withValues(alpha: 0.10),
                  ),
                  child: const Text(
                    'Simulation IDE',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Co-Sci Studio',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: MediaQuery.sizeOf(context).width < 600 ? 25 : 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Practice algorithm thinking in an IDE-style workspace. Run your Co-Sci, inspect the console output, and mark the lesson complete after meaningful progress.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.76),
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _HeroPill(
                      icon: Icons.flash_on_rounded,
                      label: 'Rewarded learning task',
                    ),
                    _HeroPill(
                      icon: Icons.play_circle_fill_rounded,
                      label: simulationProvider.isRunning ? 'Running' : 'Ready',
                    ),
                    _HeroPill(
                      icon: Icons.rule_rounded,
                      label: '$lineCount lines',
                    ),
                    _HeroPill(
                      icon: Icons.memory_rounded,
                      label: simulationProvider.selectedLanguage.statusLabel,
                    ),
                    _HeroPill(
                      icon:
                          simulationProvider.compilerHealth ==
                              CompilerHealth.online
                          ? Icons.cloud_done_rounded
                          : Icons.cloud_off_rounded,
                      label: switch (simulationProvider.compilerHealth) {
                        CompilerHealth.online => 'Compiler online',
                        CompilerHealth.offline => 'Compiler unavailable',
                        CompilerHealth.notConfigured =>
                          'Compiler setup required',
                        CompilerHealth.checking => 'Checking compiler',
                      },
                    ),
                    if (simulationProvider.feedbackNotificationCount > 0)
                      _HeroPill(
                        icon: Icons.notifications_active_rounded,
                        label:
                            '${simulationProvider.feedbackNotificationCount} instructor feedback update${simulationProvider.feedbackNotificationCount == 1 ? '' : 's'}',
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (simulationProvider.fromLesson) ...[
            Card(
              color: const Color(0xFFEFF6FF),
              child: ListTile(
                leading: const Icon(
                  Icons.menu_book_rounded,
                  color: Color(0xFF1D4ED8),
                ),
                title: Text(
                  'Practicing from ${simulationProvider.lessonPracticeTitle ?? 'lesson'}',
                ),
                subtitle: const Text(
                  'Your lesson example is loaded in the editor.',
                ),
                trailing: TextButton.icon(
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('Back to lesson'),
                ),
              ),
            ),
            const SizedBox(height: 18),
          ],
          if (simulationProvider.compilerHealth != CompilerHealth.online) ...[
            Card(
              color: const Color(0xFFFFF7ED),
              child: ListTile(
                leading: const Icon(
                  Icons.cloud_off_rounded,
                  color: Color(0xFFB45309),
                ),
                title: Text(switch (simulationProvider.compilerHealth) {
                  CompilerHealth.notConfigured => 'Compiler setup required',
                  CompilerHealth.offline => 'Compiler service unavailable',
                  CompilerHealth.checking => 'Checking compiler service',
                  CompilerHealth.online => 'Compiler online',
                }),
                subtitle: const Text(
                  'You can still press Run Code to test the connection and see a specific recovery message. Submission becomes available after a successful compiler connection.',
                ),
                trailing: TextButton.icon(
                  onPressed:
                      simulationProvider.compilerHealth ==
                          CompilerHealth.checking
                      ? null
                      : () => context
                            .read<SimulationProvider>()
                            .refreshCompilerHealth(),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ),
            ),
            const SizedBox(height: 18),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF2FF),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.assignment_rounded,
                          color: Color(0xFF123D9B),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Simulation Activity',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      if (simulationProvider.isLoadingActivities)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (simulationProvider.activities.isEmpty)
                    Text(
                      simulationProvider.isLoadingActivities
                          ? 'Loading published simulation tasks...'
                          : 'No published simulation tasks with expected output are available yet.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    )
                  else ...[
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final Widget languages = _pickedLanguage != null
                            ? LanguageChangeBar(
                                language: _pickedLanguage!,
                                onChange: () =>
                                    setState(() => _pickedLanguage = null),
                              )
                            : _LanguageGroupSelector(
                                selected: _taskLanguage,
                                counts: languageCounts,
                                onSelected: _selectLanguageGroup,
                              );
                        final difficulty = _CompactFilter(
                          label: 'Difficulty',
                          value: _taskDifficulty,
                          values: const ['All', 'Easy', 'Medium', 'Hard'],
                          onChanged: (value) async {
                            setState(() => _taskDifficulty = value);
                            await _selectLanguageGroup(_taskLanguage);
                          },
                        );

                        if (constraints.maxWidth >= 760) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(child: languages),
                              const SizedBox(width: 20),
                              difficulty,
                            ],
                          );
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            languages,
                            const SizedBox(height: 14),
                            difficulty,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    if (_pickedLanguage != null) ...[
                      if (visibleActivities.isEmpty)
                        const Text('No tasks match this difficulty yet.')
                      else ...[
                        CategoryOverviewCard(
                          language: _pickedLanguage!,
                          noun: OutlineNoun.task,
                          sequential: false,
                          completed: visibleActivities
                              .where((a) => passedTitles.contains(a.title))
                              .length,
                          total: visibleActivities.length,
                          categoryCount: taskCategories.length,
                          subtopicCount: taskCategories.fold(
                            0,
                            (sum, c) => sum + c.subtopics.length,
                          ),
                        ),
                        const SizedBox(height: 18),
                        CategoryOutline<CodeSimulationActivity>(
                          categories: taskCategories,
                          noun: OutlineNoun.task,
                          storageKey: 'tasks-$_pickedLanguage-$_taskDifficulty',
                          isDone: (a) => passedTitles.contains(a.title),
                          isExpanded: (category) => selectedActivity == null
                              ? category == taskCategories.first
                              : category.items.any(
                                  (a) => a.id == selectedActivity.id,
                                ),
                          itemBuilder: (context, activity) => _TaskTile(
                            title: _taskDisplayTitle(activity),
                            activity: activity,
                            selected: activity.id == selectedActivity?.id,
                            passed: passedTitles.contains(activity.title),
                            onTap: () => _chooseTask(activity),
                          ),
                        ),
                      ],
                    ] else
                      DropdownButtonFormField<String>(
                        initialValue:
                            visibleActivities.any(
                              (activity) => activity.id == selectedActivity?.id,
                            )
                            ? selectedActivity?.id
                            : null,
                        isExpanded: true,
                        dropdownColor: Colors.white,
                        focusColor: Colors.transparent,
                        menuMaxHeight: 280,
                        itemHeight: null,
                        borderRadius: BorderRadius.circular(16),
                        selectedItemBuilder: (context) {
                          return visibleActivities.map((activity) {
                            return Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _taskDisplayTitle(activity),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF0F172A),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            );
                          }).toList();
                        },
                        decoration: const InputDecoration(
                          labelText: 'Choose a task',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(),
                        ),
                        items: visibleActivities.map((activity) {
                          final isSelected =
                              activity.id == selectedActivity?.id;
                          return DropdownMenuItem<String>(
                            value: activity.id,
                            child: Container(
                              width: double.infinity,
                              constraints: const BoxConstraints(minHeight: 62),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? const Color(0xFFEAF2FF)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.centerLeft,
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? const Color(0xFFD6E6FF)
                                          : const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      isSelected
                                          ? Icons.check_rounded
                                          : Icons.code_rounded,
                                      size: 18,
                                      color: const Color(0xFF1746A2),
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _taskDisplayTitle(activity),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(0xFF0F172A),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${activity.language} • ${activity.difficulty} • ${activity.xpReward} XP',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(0xFF64748B),
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                        onChanged: (id) async {
                          final matches = simulationProvider.activities.where(
                            (item) => item.id == id,
                          );
                          if (matches.isEmpty) return;
                          await _chooseTask(matches.first);
                        },
                      ),
                  ],
                ],
              ),
            ),
          ),
          if (selectedActivity != null) ...[
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.menu_book_rounded,
                          size: 18,
                          color: Color(0xFF123D9B),
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Your coding task',
                          style: TextStyle(
                            color: Color(0xFF123D9B),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _taskDisplayTitle(selectedActivity),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      selectedActivity.instructions,
                      style: Theme.of(context).textTheme.bodyMedium,
                      softWrap: true,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _TaskPill(selectedActivity.language),
                        _TaskPill(selectedActivity.difficulty),
                        if (selectedActivity.topic.isNotEmpty)
                          _TaskPill(selectedActivity.topic),
                        _TaskPill('+${selectedActivity.xpReward} XP'),
                        _TaskPill(
                          '${selectedActivity.effectiveTestCases.length + selectedActivity.hiddenTestCount} test case${selectedActivity.effectiveTestCases.length + selectedActivity.hiddenTestCount == 1 ? '' : 's'}',
                          wide: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ActivityGamificationCard(
                      rewardXp: selectedActivity.xpReward,
                      requirement:
                          'Pass every test case and submit the task to earn the reward.',
                      completed: simulationProvider.lastSubmissionCorrect,
                    ),
                    if (simulationProvider.activityFeedback != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: simulationProvider.lastSubmissionCorrect
                              ? const Color(0xFFE8F7EE)
                              : const Color(0xFFFFF7ED),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: simulationProvider.lastSubmissionCorrect
                                ? const Color(0xFF86EFAC)
                                : const Color(0xFFFED7AA),
                          ),
                        ),
                        child: Text(
                          simulationProvider.activityFeedback!,
                          style: TextStyle(
                            color: simulationProvider.lastSubmissionCorrect
                                ? const Color(0xFF166534)
                                : const Color(0xFF9A3412),
                            fontWeight: FontWeight.w700,
                          ),
                          softWrap: true,
                        ),
                      ),
                    ],
                    if (selectedActivity.problemGoal.isNotEmpty ||
                        selectedActivity.algorithmSteps.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _AlgorithmPanel(activity: selectedActivity),
                    ],
                    if (selectedActivity.hints.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _HintsPanel(provider: simulationProvider),
                    ],
                    if (selectedActivity.executionSteps.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _ExecutionTracePanel(
                        steps: selectedActivity.executionSteps,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFF9FBFF), Color(0xFFF2F7FF)],
                      ),
                      border: Border.all(color: const Color(0xFFD9E6F6)),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth > 720;

                        final languagePicker = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Programming Language',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Switch the editor template and runtime behavior.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: const Color(0xFFD5E4F8),
                                ),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<ProgrammingLanguage>(
                                  value: simulationProvider.selectedLanguage,
                                  isExpanded: true,
                                  borderRadius: BorderRadius.circular(18),
                                  icon: const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                  ),
                                  dropdownColor: Colors.white,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                  items: simulationProvider.allowedLanguages
                                      .map((language) {
                                        return DropdownMenuItem<
                                          ProgrammingLanguage
                                        >(
                                          value: language,
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 28,
                                                height: 28,
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                  color: const Color(
                                                    0xFFEAF2FF,
                                                  ),
                                                ),
                                                child: Center(
                                                  child: Text(
                                                    language.label.substring(
                                                      0,
                                                      1,
                                                    ),
                                                    style: const TextStyle(
                                                      color: Color(0xFF123D9B),
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Flexible(
                                                child: Text(
                                                  language.label,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      })
                                      .toList(),
                                  onChanged: (language) {
                                    if (language == null) {
                                      return;
                                    }

                                    context
                                        .read<SimulationProvider>()
                                        .selectLanguage(language);
                                    _controller.text = context
                                        .read<SimulationProvider>()
                                        .sampleCode;
                                    setState(() {});
                                  },
                                ),
                              ),
                            ),
                          ],
                        );

                        final actions = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Actions',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              simulationProvider.draftSaved
                                  ? 'Draft saved securely to your account.'
                                  : 'Run, reset, or submit your solution.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                FilledButton.icon(
                                  onPressed: simulationProvider.isRunning
                                      ? null
                                      : _runSimulation,
                                  icon: simulationProvider.isRunning
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.play_arrow_rounded),
                                  label: Text(
                                    simulationProvider.isRunning
                                        ? 'Running...'
                                        : 'Run Code',
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final confirmed = await showDialog<bool>(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        title: const Text('Reset workspace?'),
                                        content: const Text(
                                          'Your current editor changes will be replaced by the starter code.',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context, false),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () =>
                                                Navigator.pop(context, true),
                                            child: const Text('Reset'),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (confirmed != true || !context.mounted) {
                                      return;
                                    }
                                    context
                                        .read<SimulationProvider>()
                                        .resetWorkspace();
                                    _controller.text = context
                                        .read<SimulationProvider>()
                                        .sampleCode;
                                    setState(() {});
                                  },
                                  icon: const Icon(Icons.restart_alt_rounded),
                                  label: const Text('Reset'),
                                ),
                                OutlinedButton.icon(
                                  onPressed:
                                      simulationProvider.consoleOutput.isEmpty
                                      ? null
                                      : () async {
                                          await Clipboard.setData(
                                            ClipboardData(
                                              text: simulationProvider
                                                  .consoleOutput,
                                            ),
                                          );
                                          if (!context.mounted) return;
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Console output copied.',
                                              ),
                                              duration: Duration(seconds: 3),
                                            ),
                                          );
                                        },
                                  icon: const Icon(Icons.copy_rounded),
                                  label: const Text('Copy output'),
                                ),
                                FilledButton.tonalIcon(
                                  onPressed:
                                      gamificationProvider.isSubmitting ||
                                          simulationProvider.isRunning ||
                                          selectedActivity == null
                                      ? null
                                      : _submitActivity,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFFEAF2FF),
                                    foregroundColor: const Color(0xFF123D9B),
                                  ),
                                  icon: const Icon(Icons.fact_check_rounded),
                                  label: const Text('Submit Task'),
                                ),
                              ],
                            ),
                          ],
                        );

                        if (isWide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: languagePicker),
                              const SizedBox(width: 18),
                              Expanded(flex: 2, child: actions),
                            ],
                          );
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            languagePicker,
                            const SizedBox(height: 18),
                            actions,
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (selectedActivity != null) ...[
            _WorkspaceTaskBanner(
              activity: selectedActivity,
              completed: simulationProvider.lastSubmissionCorrect,
            ),
            const SizedBox(height: 18),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth > 980) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: _EditorPanel(
                        controller: _controller,
                        selectedLanguage: simulationProvider.selectedLanguage,
                        onChanged: (value) {
                          context.read<SimulationProvider>().updateSampleCode(
                            value,
                          );
                          setState(() {});
                        },
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      flex: 2,
                      child: _ConsolePanel(
                        output: simulationProvider.consoleOutput,
                        success: simulationProvider.lastRunSuccessful,
                      ),
                    ),
                  ],
                );
              }

              return Column(
                children: [
                  _EditorPanel(
                    controller: _controller,
                    selectedLanguage: simulationProvider.selectedLanguage,
                    onChanged: (value) {
                      context.read<SimulationProvider>().updateSampleCode(
                        value,
                      );
                      setState(() {});
                    },
                  ),
                  const SizedBox(height: 14),
                  _ConsolePanel(
                    output: simulationProvider.consoleOutput,
                    success: simulationProvider.lastRunSuccessful,
                  ),
                ],
              );
            },
          ),
          if (simulationProvider.lastExecutionResult != null &&
              !simulationProvider.lastExecutionResult!.succeeded) ...[
            const SizedBox(height: 14),
            _DiagnosticCard(result: simulationProvider.lastExecutionResult!),
          ],
          if (simulationProvider.lastExplanation != null) ...[
            const SizedBox(height: 14),
            _CodeExplanationCard(
              explanation: simulationProvider.lastExplanation!,
              succeeded:
                  simulationProvider.lastExecutionResult?.succeeded ?? false,
            ),
          ],
          if (simulationProvider.caseResults.isNotEmpty) ...[
            const SizedBox(height: 14),
            _TestResultsCard(results: simulationProvider.caseResults),
          ],
          if (simulationProvider.attemptHistory.isNotEmpty) ...[
            const SizedBox(height: 14),
            _MasteryPanel(mastery: simulationProvider.mastery),
            const SizedBox(height: 14),
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.psychology_alt_rounded,
                  color: Color(0xFF123D9B),
                ),
                title: const Text('Recommended next step'),
                subtitle: Text(
                  [
                    simulationProvider.masteryRecommendation,
                    if (simulationProvider.recommendedActivity != null)
                      'Recommended activity: ${simulationProvider.recommendedActivity!.title}',
                  ].join('\n'),
                ),
                trailing: simulationProvider.recommendedActivity == null
                    ? null
                    : TextButton(
                        onPressed: () {
                          final activity =
                              simulationProvider.recommendedActivity!;
                          context.read<SimulationProvider>().selectActivity(
                            activity,
                          );
                          _controller.text = activity.starterCode;
                          setState(() {});
                        },
                        child: const Text('Open'),
                      ),
              ),
            ),
            const SizedBox(height: 14),
            _AttemptHistoryCard(attempts: simulationProvider.attemptHistory),
          ],
        ],
      ),
    );

    final showPicker =
        _pickedLanguage == null &&
        !simulationProvider.fromLesson &&
        (simulationProvider.activities.isNotEmpty ||
            simulationProvider.isLoadingActivities);
    final Widget screen;
    if (!showPicker) {
      screen = LanguageBackScope(
        languageChosen: _pickedLanguage != null,
        onBack: () => setState(() => _pickedLanguage = null),
        child: content,
      );
    } else if (simulationProvider.activities.isEmpty) {
      screen = const Center(child: CircularProgressIndicator());
    } else {
      List<CodeSimulationActivity> trackOf(String language) =>
          simulationProvider.activities
              .where((activity) => _languageGroup(activity) == language)
              .toList();
      final passedTitles = {
        for (final attempt in simulationProvider.attemptHistory)
          if (attempt.passed) attempt.title,
      };
      screen = LanguagePickerView(
        padding: AppScaffold.pagePadding(context),
        title: 'Choose a programming language',
        subtitle:
            'Pick the language you want to code in. Its simulation tasks open next.',
        languages: pickerLanguagesFor(
          context,
          simulationProvider.activities.map(_languageGroup),
        ),
        totalFor: (language) => trackOf(language).length,
        doneFor: (language) => trackOf(
          language,
        ).where((activity) => passedTitles.contains(activity.title)).length,
        unitLabel: 'tasks passed',
        emptyLabel: 'No coding tasks yet',
        onSelected: (language) async {
          setState(() => _pickedLanguage = language);
          selectOnlyLanguage(context, language);
          await _selectLanguageGroup(language);
        },
      );
    }

    if (widget.embedded) {
      return screen;
    }

    return AppScaffold(
      title: 'Code Simulation',
      body: screen,
      maxContentWidth: 1440,
    );
  }
}

class _WorkspaceTaskBanner extends StatelessWidget {
  const _WorkspaceTaskBanner({required this.activity, required this.completed});

  final CodeSimulationActivity activity;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final accent = completed
        ? const Color(0xFF087B61)
        : const Color(0xFF1746A2);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: completed
              ? const [Color(0xFFEAFBF5), Color(0xFFF4FFFB)]
              : const [Color(0xFFEAF2FF), Color(0xFFF7FAFF)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: completed ? const Color(0xFF9DE2CB) : const Color(0xFFBFD4F5),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final details = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    completed ? Icons.task_alt_rounded : Icons.flag_rounded,
                    color: accent,
                    size: 21,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    completed ? 'Task completed' : 'Your task',
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Text(
                _taskDisplayTitle(activity),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 5),
              Text(
                activity.instructions,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(height: 1.45),
              ),
            ],
          );

          final target = Container(
            constraints: const BoxConstraints(minWidth: 210),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xFFD5E4F8)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TARGET OUTPUT',
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 6),
                SelectableText(
                  activity.expectedOutput,
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '+${activity.xpReward} XP after passing',
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          );

          if (constraints.maxWidth >= 720) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: details),
                const SizedBox(width: 20),
                target,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [details, const SizedBox(height: 14), target],
          );
        },
      ),
    );
  }
}

class _MasteryPanel extends StatelessWidget {
  const _MasteryPanel({required this.mastery});
  final SimulationMastery mastery;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Simulation mastery summary',
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your simulation mastery',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final metricWidth = constraints.maxWidth >= 260
                    ? (constraints.maxWidth - 10) / 2
                    : constraints.maxWidth;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _MasteryMetric(
                      width: metricWidth,
                      label: 'Syntax and runtime',
                      value: '${mastery.compilerRate}%',
                    ),
                    _MasteryMetric(
                      width: metricWidth,
                      label: 'Logic accuracy',
                      value: '${mastery.logicRate}%',
                    ),
                    _MasteryMetric(
                      width: metricWidth,
                      label: 'First-attempt success',
                      value: '${mastery.firstAttemptRate}%',
                    ),
                    _MasteryMetric(
                      width: metricWidth,
                      label: 'Attempts to pass',
                      value: mastery.averageAttemptsToPass.toStringAsFixed(1),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _MasteryMetric extends StatelessWidget {
  const _MasteryMetric({
    required this.label,
    required this.value,
    required this.width,
  });
  final String label;
  final String value;
  final double width;
  @override
  Widget build(BuildContext context) => Container(
    width: width,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFF1F5F9),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Color(0xFF123D9B),
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
        ),
      ],
    ),
  );
}

class _AttemptHistoryCard extends StatelessWidget {
  const _AttemptHistoryCard({required this.attempts});
  final List<SimulationAttemptSummary> attempts;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your recent attempts',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            ...attempts
                .take(5)
                .map(
                  (attempt) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      attempt.passed
                          ? Icons.check_circle_rounded
                          : Icons.lightbulb_outline_rounded,
                      color: attempt.passed
                          ? const Color(0xFF15803D)
                          : const Color(0xFFB45309),
                    ),
                    title: Text(attempt.title),
                    subtitle: Text(
                      attempt.feedback.isEmpty
                          ? '${attempt.language} • ${attempt.passed ? 'Passed' : 'Keep improving'}'
                          : 'Instructor feedback: ${attempt.feedback}',
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// A selectable coding task inside its subtopic.
class _TaskTile extends StatelessWidget {
  const _TaskTile({
    required this.title,
    required this.activity,
    required this.selected,
    required this.passed,
    required this.onTap,
  });

  final String title;
  final CodeSimulationActivity activity;
  final bool selected;
  final bool passed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFF1D4ED8);
    return Material(
      color: selected
          ? const Color(0xFFEFF6FF)
          : outlineItemColor(done: passed),
      shape: selected
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: blue, width: 1.5),
            )
          : outlineItemShape(done: passed),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF123D9B), Color(0xFF56C4FF)],
                  ),
                ),
                child: const Icon(
                  Icons.terminal_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (passed) ...[
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 16,
                            color: Color(0xFF059669),
                            semanticLabel: 'Passed task',
                          ),
                          const SizedBox(width: 5),
                        ],
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${activity.difficulty} • ${activity.xpReward} XP',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              selected
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: blue,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'In editor',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    )
                  : const Text(
                      'Open',
                      style: TextStyle(
                        color: blue,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactFilter extends StatelessWidget {
  const _CompactFilter({
    required this.label,
    required this.value,
    required this.values,
    required this.onChanged,
  });
  final String label;
  final String value;
  final List<String> values;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 170,
    child: DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
      items: values
          .map((item) => DropdownMenuItem(value: item, child: Text(item)))
          .toList(),
      onChanged: (item) {
        if (item != null) onChanged(item);
      },
    ),
  );
}

class _LanguageGroupSelector extends StatelessWidget {
  const _LanguageGroupSelector({
    required this.selected,
    required this.counts,
    required this.onSelected,
  });

  final String selected;
  final Map<String, int> counts;
  final Future<void> Function(String language) onSelected;

  @override
  Widget build(BuildContext context) {
    final groups = ['All', ...counts.keys];
    final total = counts.values.fold<int>(0, (sum, count) => sum + count);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Browse by programming language',
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: groups.map((language) {
            final count = language == 'All' ? total : counts[language] ?? 0;
            return ChoiceChip(
              selected: selected == language,
              onSelected: count == 0 ? null : (_) => onSelected(language),
              avatar: Icon(
                language == 'All' ? Icons.apps_rounded : Icons.code_rounded,
                size: 17,
              ),
              label: Text('$language  $count'),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _AlgorithmPanel extends StatelessWidget {
  const _AlgorithmPanel({required this.activity});
  final CodeSimulationActivity activity;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE2E8F0)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Understand the algorithm first',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        if (activity.problemGoal.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(activity.problemGoal),
        ],
        if (activity.inputsDescription.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Input: ${activity.inputsDescription}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
        if (activity.algorithmSteps.isNotEmpty) ...[
          const SizedBox(height: 10),
          ...activity.algorithmSteps.asMap().entries.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('${entry.key + 1}. ${entry.value}'),
            ),
          ),
        ],
        if (activity.keyConcepts.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: activity.keyConcepts
                .map(
                  (concept) => Chip(
                    label: Text(concept),
                    visualDensity: VisualDensity.compact,
                  ),
                )
                .toList(),
          ),
        ],
        if (activity.commonMistakes.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Watch out: ${activity.commonMistakes}',
            style: const TextStyle(color: Color(0xFFB45309)),
          ),
        ],
      ],
    ),
  );
}

class _HintsPanel extends StatelessWidget {
  const _HintsPanel({required this.provider});
  final SimulationProvider provider;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Progressive hints',
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Need a hint?',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              OutlinedButton.icon(
                onPressed: provider.canRevealHint
                    ? provider.revealNextHint
                    : null,
                icon: const Icon(Icons.lightbulb_outline_rounded),
                label: Text(
                  provider.revealedHintCount == 0 ? 'Reveal hint' : 'Next hint',
                ),
              ),
            ],
          ),
          ...provider.revealedHints.asMap().entries.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Hint ${entry.key + 1}: ${entry.value}'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ExecutionTracePanel extends StatefulWidget {
  const _ExecutionTracePanel({required this.steps});
  final List<ActivityExecutionStep> steps;
  @override
  State<_ExecutionTracePanel> createState() => _ExecutionTracePanelState();
}

class _ExecutionTracePanelState extends State<_ExecutionTracePanel> {
  int index = 0;
  @override
  Widget build(BuildContext context) {
    final step = widget.steps[index.clamp(0, widget.steps.length - 1)];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Execution trace • Step ${index + 1}/${widget.steps.length}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(step.description),
          if (step.variableStates.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: step.variableStates.entries
                  .map(
                    (entry) =>
                        Chip(label: Text('${entry.key} = ${entry.value}')),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              OutlinedButton(
                onPressed: index == 0 ? null : () => setState(() => index--),
                child: const Text('Previous'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: index >= widget.steps.length - 1
                    ? null
                    : () => setState(() => index++),
                child: const Text('Next step'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DiagnosticCard extends StatelessWidget {
  const _DiagnosticCard({required this.result});

  final ExecutionResult result;

  @override
  Widget build(BuildContext context) {
    final diagnosis = result.diagnosis;
    if (diagnosis == null) {
      return Card(
        color: const Color(0xFFFFF7ED),
        child: ListTile(
          leading: const Icon(
            Icons.my_location_rounded,
            color: Color(0xFFB45309),
          ),
          title: Text(result.categoryLabel),
          subtitle: Text(
            [
              result.message,
              result.learnerExplanation,
              'Next step: ${result.nextStep}',
            ].join('\n'),
          ),
        ),
      );
    }

    final accent = switch (diagnosis.kind) {
      ErrorKind.syntax || ErrorKind.compilation => const Color(0xFFB91C1C),
      ErrorKind.runtime => const Color(0xFFC2410C),
      ErrorKind.timeout => const Color(0xFF7C3AED),
    };
    final theme = Theme.of(context);
    final rawMessage = result.output.trim().isEmpty
        ? diagnosis.compilerMessage
        : result.output.trim();
    return Card(
      color: const Color(0xFFFFFBF7),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: accent.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.bug_report_rounded, color: accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          diagnosis.kind.label.toUpperCase(),
                          style: TextStyle(
                            color: accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        diagnosis.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (diagnosis.line != null) ...[
              const SizedBox(height: 14),
              Text(
                'Your code: line ${diagnosis.line}'
                '${diagnosis.column == null ? '' : ', column ${diagnosis.column}'}',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (diagnosis.codeLine != null) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(10),
                    border: Border(left: BorderSide(color: accent, width: 4)),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Text(
                      '${diagnosis.line} | ${diagnosis.codeLine}',
                      style: const TextStyle(
                        color: Color(0xFFF8FAFC),
                        fontFamily: 'monospace',
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 14),
            _DiagnosisSection(
              icon: Icons.help_outline_rounded,
              title: 'What went wrong',
              text: diagnosis.explanation,
            ),
            const SizedBox(height: 10),
            _DiagnosisSection(
              icon: Icons.build_circle_outlined,
              title: 'How to fix it',
              text: diagnosis.fix,
            ),
            if (rawMessage != null && rawMessage.isNotEmpty) ...[
              const SizedBox(height: 6),
              Theme(
                data: theme.copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(bottom: 4),
                  title: Text(
                    diagnosis.kind == ErrorKind.runtime
                        ? 'Show full runtime message'
                        : 'Show full compiler message',
                    style: theme.textTheme.labelLarge,
                  ),
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: SelectableText(
                        rawMessage,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "What your code did": the semantics of the student's compiled program in
/// plain language, as a summary plus a line-by-line walkthrough.
class _CodeExplanationCard extends StatelessWidget {
  const _CodeExplanationCard({
    required this.explanation,
    required this.succeeded,
  });

  final CodeExplanation explanation;

  /// The run finished normally, so the output note applies.
  final bool succeeded;

  @override
  Widget build(BuildContext context) {
    final steps = explanation.steps;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFC7D2FE)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.auto_stories_rounded, color: Color(0xFF4338CA)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'What your code did',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1E1B4B),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'A plain-language description of the program you compiled.',
              style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 12),
            Text(
              explanation.summary,
              style: const TextStyle(
                fontSize: 14.5,
                height: 1.5,
                color: Color(0xFF1E293B),
              ),
            ),
            if (succeeded) ...[
              const SizedBox(height: 10),
              _DiagnosisSection(
                icon: Icons.output_rounded,
                title: 'Result',
                text: explanation.outputNote,
              ),
            ],
            if (steps.isNotEmpty) ...[
              const SizedBox(height: 6),
              Theme(
                data: Theme.of(
                  context,
                ).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: EdgeInsets.zero,
                  initiallyExpanded: steps.length <= 12,
                  title: Text(
                    'Line by line (${steps.length} '
                    '${steps.length == 1 ? 'step' : 'steps'})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: Color(0xFF4338CA),
                    ),
                  ),
                  children: [
                    for (final step in steps) _ExplainedLineTile(step),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExplainedLineTile extends StatelessWidget {
  const _ExplainedLineTile(this.step);

  final ExplainedLine step;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            padding: const EdgeInsets.symmetric(vertical: 3),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '${step.line}',
              semanticsLabel: 'Line ${step.line}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF4338CA),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.code,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12.5,
                    color: Color(0xFF334155),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  step.meaning,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DiagnosisSection extends StatelessWidget {
  const _DiagnosisSection({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: const Color(0xFF475569)),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$title: ',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                TextSpan(text: text),
              ],
            ),
            style: const TextStyle(height: 1.45),
          ),
        ),
      ],
    );
  }
}

class _TestResultsCard extends StatelessWidget {
  const _TestResultsCard({required this.results});

  final List<SimulationCaseResult> results;

  @override
  Widget build(BuildContext context) {
    final passed = results.where((result) => result.passed).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Test results: $passed/${results.length} passed',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            ...results.asMap().entries.map((entry) {
              final result = entry.value;
              final hidden = result.testCase.isHidden;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  result.passed
                      ? Icons.check_circle_rounded
                      : Icons.cancel_rounded,
                  color: result.passed
                      ? const Color(0xFF15803D)
                      : const Color(0xFFB91C1C),
                ),
                title: Text(
                  hidden
                      ? 'Hidden test ${entry.key + 1}'
                      : result.testCase.name,
                ),
                subtitle: hidden
                    ? Text(
                        result.passed
                            ? 'Passed'
                            : 'Failed — review your algorithm for other inputs.',
                      )
                    : Text(
                        'Expected: ${result.testCase.expectedOutput}\nActual: ${result.execution.output.isEmpty ? '(no output)' : result.execution.output}',
                      ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _EditorPanel extends StatelessWidget {
  const _EditorPanel({
    required this.controller,
    required this.selectedLanguage,
    required this.onChanged,
  });

  final TextEditingController controller;
  final ProgrammingLanguage selectedLanguage;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final lines = controller.text.split('\n');
    final compact = MediaQuery.sizeOf(context).width < 700;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0A1833),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFF16386C)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: const BoxDecoration(
              color: Color(0xFF081324),
              borderRadius: BorderRadius.vertical(top: Radius.circular(27)),
            ),
            child: Row(
              children: [
                const _WindowDot(color: Color(0xFFF87171)),
                const SizedBox(width: 8),
                const _WindowDot(color: Color(0xFFFBBF24)),
                const SizedBox(width: 8),
                const _WindowDot(color: Color(0xFF34D399)),
                const SizedBox(width: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: const Color(0xFF11284E),
                  ),
                  child: Text(
                    selectedLanguage.fileName,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Spacer(),
                const Icon(
                  Icons.code_rounded,
                  color: Color(0xFF78A8FF),
                  size: 18,
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.all(compact ? 12 : 16),
            child: SizedBox(
              height: compact ? 330 : 440,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 42,
                    child: ListView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: lines.length,
                      itemBuilder: (context, index) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.8),
                          child: Text(
                            '${index + 1}',
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              color: Color(0xFF5E7BAE),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      onChanged: onChanged,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      style: const TextStyle(
                        color: Color(0xFFEAF2FF),
                        fontSize: 14,
                        height: 1.6,
                        fontFamily: 'monospace',
                      ),
                      cursorColor: const Color(0xFF56C4FF),
                      decoration: const InputDecoration(
                        hintText: 'Write code here...',
                        hintStyle: TextStyle(
                          color: Color(0xFF6F8BB8),
                          fontFamily: 'monospace',
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        filled: false,
                        isCollapsed: true,
                        contentPadding: EdgeInsets.zero,
                      ),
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

class _ConsolePanel extends StatelessWidget {
  const _ConsolePanel({required this.output, required this.success});

  final String output;
  final bool success;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 700;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0A1730), Color(0xFF102245)],
        ),
        border: Border.all(color: const Color(0xFF193A74)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(27),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  success ? Icons.verified_rounded : Icons.terminal_rounded,
                  color: success
                      ? const Color(0xFF34D399)
                      : const Color(0xFF78A8FF),
                  size: 18,
                ),
                const SizedBox(width: 10),
                const Text(
                  'Console Output',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(minHeight: compact ? 260 : 440),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: const Color(0xFF07101F),
                border: Border.all(color: const Color(0xFF17305A)),
              ),
              child: SelectableText(
                output,
                style: TextStyle(
                  color: success
                      ? const Color(0xFFDDFDEA)
                      : const Color(0xFFD9E6FF),
                  fontSize: 13.5,
                  height: 1.55,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: Colors.white.withValues(alpha: 0.08),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskPill extends StatelessWidget {
  const _TaskPill(this.label, {this.wide = false});

  final String label;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxWidth = wide
        ? (screenWidth < 520 ? screenWidth - 92 : 420.0)
        : (screenWidth < 360 ? screenWidth - 92 : 220.0);

    return Container(
      constraints: BoxConstraints(maxWidth: maxWidth < 120 ? 120 : maxWidth),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF2FF),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFD5E4FF)),
      ),
      child: Text(
        label,
        maxLines: wide ? 2 : 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Color(0xFF123D9B),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _WindowDot extends StatelessWidget {
  const _WindowDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}
