import 'package:flutter/material.dart';
import 'package:pseudocode_apk/features/admin/models/admin_lesson.dart';
import 'package:pseudocode_apk/features/admin/models/admin_quiz.dart';
import 'package:pseudocode_apk/features/admin/presentation/widgets/review_status_badge.dart';
import 'package:pseudocode_apk/features/professor/services/content_review_service.dart';
import 'package:pseudocode_apk/services/language_tracks.dart';
import 'package:pseudocode_apk/shared/widgets/app_scaffold.dart';

/// Instructor queue for approving uploaded lessons and quizzes before the
/// admin can publish them.
class InstructorLessonApprovalScreen extends StatefulWidget {
  const InstructorLessonApprovalScreen({super.key, this.service});

  /// Injected in tests; defaults to the Firestore-backed service.
  final ContentReviewService? service;

  @override
  State<InstructorLessonApprovalScreen> createState() =>
      _InstructorLessonApprovalScreenState();
}

enum _Kind { lesson, quiz }

enum _Queue { pending, changes, approved, all }

/// What the queue and dialog need from a lesson or a quiz.
class _Item {
  const _Item({
    required this.kind,
    required this.id,
    required this.title,
    required this.language,
    required this.status,
    required this.details,
    required this.isPublished,
    this.position,
    this.reviewedBy = '',
    this.note = '',
    this.reviewedAt,
    this.submittedAt,
    required this.source,
  });

  final _Kind kind;
  final String id, title, language, status, reviewedBy, note;
  final List<String> details;
  final bool isPublished;

  /// Place in the learning path, e.g. "Lesson 3" or "After lesson 3".
  final String? position;
  final DateTime? reviewedAt, submittedAt;
  final Object source;

  bool get isPending => status == ContentReviewStatus.pending;

  factory _Item.lesson(AdminLesson x) => _Item(
    kind: _Kind.lesson,
    id: x.id,
    title: x.title,
    language: x.language,
    status: x.reviewStatus,
    details: [
      x.language,
      if (x.topic.isNotEmpty) x.topic,
      x.difficulty,
      '${x.estimatedMinutes} min',
      if (x.isPublished) 'Published',
    ],
    isPublished: x.isPublished,
    position: 'Lesson ${x.sortOrder}',
    reviewedBy: x.reviewedBy,
    note: x.reviewNote,
    reviewedAt: x.reviewedAt,
    submittedAt: x.submittedForReviewAt,
    source: x,
  );

  factory _Item.quiz(AdminQuiz x, AdminLesson? linked) => _Item(
    kind: _Kind.quiz,
    id: x.id,
    title: x.title,
    language: x.language,
    status: x.reviewStatus,
    details: [
      x.language,
      if (x.topic.isNotEmpty) x.topic,
      x.difficulty,
      'Pass ${x.passingScore}%',
      '${x.attemptLimit} attempt${x.attemptLimit == 1 ? '' : 's'}',
      if (x.isPublished) 'Published',
    ],
    isPublished: x.isPublished,
    position: linked == null ? null : 'After lesson ${linked.sortOrder}',
    reviewedBy: x.reviewedBy,
    note: x.reviewNote,
    reviewedAt: x.reviewedAt,
    submittedAt: x.submittedForReviewAt,
    source: x,
  );
}

class _InstructorLessonApprovalScreenState
    extends State<InstructorLessonApprovalScreen> {
  late final ContentReviewService _service =
      widget.service ?? ContentReviewService();
  List<AdminLesson> _lessons = const [];
  List<AdminQuiz> _quizzes = const [];
  bool _loading = true;
  String? _error;
  _Kind _kind = _Kind.lesson;
  _Queue _queue = _Queue.pending;
  String _language = 'All';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final lessons = await _service.fetchLessons();
      final quizzes = await _service.fetchQuizzes(lessons);
      if (!mounted) return;
      setState(() {
        _lessons = lessons;
        _quizzes = quizzes;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Unable to load content right now.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<_Item> _items(_Kind kind) {
    if (kind == _Kind.lesson) return _lessons.map(_Item.lesson).toList();
    final lessonById = {for (final lesson in _lessons) lesson.id: lesson};
    return _quizzes
        .map((quiz) => _Item.quiz(quiz, lessonById[quiz.lessonId]))
        .toList();
  }

  static bool _inQueue(_Item item, _Queue queue) => switch (queue) {
    _Queue.pending => item.isPending,
    _Queue.changes => item.status == ContentReviewStatus.changesRequested,
    _Queue.approved => item.status == ContentReviewStatus.approved,
    _Queue.all => true,
  };

  Future<void> _openReview(_Item item) async {
    final decided = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ReviewDialog(
        item: item,
        service: _service,
        linkedLesson: item.kind == _Kind.quiz
            ? _lessons
                  .where((l) => l.id == (item.source as AdminQuiz).lessonId)
                  .firstOrNull
            : null,
      ),
    );
    if (decided == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final all = _items(_kind);
    final pendingLessons = _items(_Kind.lesson).where((i) => i.isPending);
    final pendingQuizzes = _items(_Kind.quiz).where((i) => i.isPending);
    final languages = [
      'All',
      ...LanguageTracks.available(all.map((item) => item.language)),
    ];
    final visible = all
        .where((item) => _inQueue(item, _queue))
        .where(
          (item) =>
              _language == 'All' ||
              LanguageTracks.normalize(item.language) == _language,
        )
        .toList();
    final groups = <String, List<_Item>>{};
    for (final item in visible) {
      groups
          .putIfAbsent(LanguageTracks.normalize(item.language), () => [])
          .add(item);
    }
    final noun = _kind == _Kind.lesson ? 'lessons' : 'quizzes';

    return AppScaffold(
      title: 'Content Approvals',
      maxContentWidth: 1280,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: AppScaffold.pagePadding(context),
          children: [
            const _Header(),
            const SizedBox(height: 16),
            SegmentedButton<_Kind>(
              segments: [
                ButtonSegment(
                  value: _Kind.lesson,
                  icon: const Icon(Icons.auto_stories_outlined),
                  label: Text('Lessons (${pendingLessons.length} pending)'),
                ),
                ButtonSegment(
                  value: _Kind.quiz,
                  icon: const Icon(Icons.fact_check_outlined),
                  label: Text('Quizzes (${pendingQuizzes.length} pending)'),
                ),
              ],
              selected: {_kind},
              onSelectionChanged: (value) =>
                  setState(() => _kind = value.first),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final queue in _Queue.values)
                  ChoiceChip(
                    selected: _queue == queue,
                    onSelected: (_) => setState(() => _queue = queue),
                    label: Text(
                      '${_queueLabel(queue)} '
                      '(${all.where((i) => _inQueue(i, queue)).length})',
                    ),
                  ),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: languages.contains(_language) ? _language : 'All',
                  items: languages
                      .map(
                        (value) =>
                            DropdownMenuItem(value: value, child: Text(value)),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setState(() => _language = value ?? 'All'),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_loading && all.isEmpty)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _Message(icon: Icons.error_outline, text: _error!)
            else if (visible.isEmpty)
              _Message(
                icon: Icons.inbox_outlined,
                text: _queue == _Queue.pending
                    ? 'No $noun are waiting for approval.'
                    : 'No $noun in this list.',
              )
            else
              for (final entry in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, top: 4),
                  child: Text(
                    '${entry.key} learning path',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                for (final item in entry.value)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ItemCard(
                      item: item,
                      onReview: () => _openReview(item),
                    ),
                  ),
                const SizedBox(height: 8),
              ],
          ],
        ),
      ),
    );
  }

  static String _queueLabel(_Queue queue) => switch (queue) {
    _Queue.pending => 'Waiting for approval',
    _Queue.changes => 'Changes requested',
    _Queue.approved => 'Approved',
    _Queue.all => 'All',
  };
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: const LinearGradient(
        colors: [Color(0xFF071A3B), Color(0xFF123C81)],
      ),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.verified_outlined, color: Colors.white, size: 34),
        SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Content Approvals',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Lessons and quizzes uploaded by the admin wait here until an '
                'instructor checks them. Only approved content can be '
                'published to students. Approve an item, or send it back '
                'with notes on what to fix.',
                style: TextStyle(color: Colors.white70, height: 1.45),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(36),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      children: [
        Icon(icon, size: 40, color: const Color(0xFF64748B)),
        const SizedBox(height: 10),
        Text(text, textAlign: TextAlign.center),
      ],
    ),
  );
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item, required this.onReview});
  final _Item item;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final submitted = item.submittedAt;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD7E2F2)),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: const Color(0xFFE8EFFC),
                  child: Icon(
                    item.kind == _Kind.lesson
                        ? Icons.auto_stories_outlined
                        : Icons.fact_check_outlined,
                    size: 18,
                    color: const Color(0xFF164BA5),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [?item.position, ...item.details].join(' · '),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF53647E),
                        ),
                      ),
                      if (submitted != null && item.isPending)
                        Text(
                          'Submitted ${_date(submitted)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF53647E),
                          ),
                        ),
                      if (item.note.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'Notes: ${item.note.trim()}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ReviewStatusBadge(
                status: item.status,
                reviewedBy: item.reviewedBy,
                note: item.note,
              ),
              const SizedBox(width: 10),
              item.isPending
                  ? FilledButton.icon(
                      onPressed: onReview,
                      icon: const Icon(Icons.rate_review_outlined),
                      label: const Text('Review'),
                    )
                  : OutlinedButton.icon(
                      onPressed: onReview,
                      icon: const Icon(Icons.visibility_outlined),
                      label: const Text('View'),
                    ),
            ],
          ),
        ],
      ),
    );
  }
}

String _date(DateTime value) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${months[value.month - 1]} ${value.day}, ${value.year}';
}

/// Full content of a lesson or quiz, plus the approval checklist and the
/// decision buttons.
class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({
    required this.item,
    required this.service,
    this.linkedLesson,
  });
  final _Item item;
  final ContentReviewService service;
  final AdminLesson? linkedLesson;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  static const _lessonChecks = [
    'The learning objectives are clear, measurable, and fit the target year level.',
    'The explanation, examples, and code match the programming language and topic.',
    'The worked example and expected output are correct.',
    'Each checkpoint has one correct answer, a clear explanation, and fits the section it follows.',
    'The lesson is in the right place in the learning path (order number).',
    'The content is accurate and ready for students.',
  ];
  static const _quizChecks = [
    'Every question matches the linked lesson and its learning objectives.',
    'Each question has exactly one correct answer, and the answer key is right.',
    'Wrong choices are plausible but clearly incorrect; nothing is ambiguous.',
    'Code snippets and expected outputs are correct for the language.',
    'Difficulty, passing score, and attempt limit fit the target year level.',
  ];

  late final List<String> _checks = widget.item.kind == _Kind.lesson
      ? _lessonChecks
      : _quizChecks;
  late final List<bool> _ticked = List.filled(_checks.length, false);
  final _note = TextEditingController();
  late final Future<List<AdminQuizQuestion>>? _questions =
      widget.item.kind == _Kind.quiz
      ? widget.service.fetchQuizQuestions(widget.item.id)
      : null;
  bool _saving = false;
  String? _error;

  _Item get item => widget.item;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _decide({required bool approve}) async {
    if (!approve && _note.text.trim().isEmpty) {
      setState(() => _error = 'Write what needs to be changed.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final service = widget.service;
      switch ((item.kind, approve)) {
        case (_Kind.lesson, true):
          await service.approveLesson(item.id, note: _note.text);
        case (_Kind.lesson, false):
          await service.requestLessonChanges(item.id, note: _note.text);
        case (_Kind.quiz, true):
          await service.approveQuiz(item.id, note: _note.text);
        case (_Kind.quiz, false):
          await service.requestQuizChanges(item.id, note: _note.text);
      }
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context, true);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            approve
                ? 'Approved "${item.title}". The admin can now publish it.'
                : 'Sent "${item.title}" back to the admin with your notes.',
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error =
            'Could not save your decision. It may have changed; refresh and try again.';
      });
    }
  }

  List<Widget> _lessonContent(AdminLesson lesson) {
    final sections = <(String, String, bool)>[
      ('Description', lesson.description, false),
      ('Learning objectives', lesson.learningObjective, false),
      ('Prerequisites', lesson.prerequisites.join('\n'), false),
      ('Introduction', lesson.introduction, false),
      ('Key concepts', lesson.keyConcepts.join('\n'), false),
      (
        'Algorithm steps',
        [
          for (var i = 0; i < lesson.algorithmSteps.length; i++)
            '${i + 1}. ${lesson.algorithmSteps[i]}',
        ].join('\n'),
        false,
      ),
      ('Pseudocode', lesson.pseudocode, true),
      ('Worked example', lesson.workedExample, false),
      ('Source code', lesson.sourceCode, true),
      ('Expected output', lesson.expectedOutput, true),
      ('Common mistakes', lesson.commonMistakes, false),
      ('Summary', lesson.summary, false),
      (
        'Checkpoints (${lesson.checkpoints.length})',
        [
          for (final (i, c) in lesson.checkpoints.indexed)
            [
              '${i + 1}. ${c.question}  [${CheckpointPlacement.label(c.after)}]',
              for (final (j, choice) in c.choices.indexed)
                '   ${String.fromCharCode(65 + j)}. $choice'
                    '${j == c.answerIndex ? '   <- correct answer' : ''}',
              if (c.explanation.isNotEmpty) '   Explanation: ${c.explanation}',
            ].join('\n'),
        ].join('\n\n'),
        false,
      ),
    ].where((section) => section.$2.trim().isNotEmpty);
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _Chip(
            lesson.compilerValidated || lesson.sourceCode.isEmpty
                ? 'Code example validated'
                : 'Code example not validated',
          ),
          _Chip('${lesson.readinessPercent}% complete'),
          if (lesson.audiencePrograms.isNotEmpty)
            _Chip(lesson.audiencePrograms.join(', ')),
          if (lesson.yearLevels.isNotEmpty) _Chip(lesson.yearLevels.join(', ')),
        ],
      ),
      const SizedBox(height: 16),
      for (final section in sections)
        _Section(title: section.$1, body: section.$2, code: section.$3),
    ];
  }

  List<Widget> _quizContent(AdminQuiz quiz) => [
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _Chip(
          widget.linkedLesson == null
              ? 'Not linked to a lesson'
              : 'Lesson: ${widget.linkedLesson!.title}',
        ),
        _Chip('Passing score ${quiz.passingScore}%'),
        _Chip('${quiz.attemptLimit} attempt(s)'),
        _Chip('${quiz.xpReward} XP'),
        _Chip(quiz.shuffleQuestions ? 'Randomized order' : 'Fixed order'),
        if (quiz.audiencePrograms.isNotEmpty)
          _Chip(quiz.audiencePrograms.join(', ')),
        if (quiz.yearLevels.isNotEmpty) _Chip(quiz.yearLevels.join(', ')),
      ],
    ),
    const SizedBox(height: 16),
    FutureBuilder<List<AdminQuizQuestion>>(
      future: _questions,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return const Text(
            'Could not load the questions and answer keys.',
            style: TextStyle(color: Color(0xFFB91C1C)),
          );
        }
        final questions = snapshot.data ?? const [];
        if (questions.isEmpty) {
          return const Text('This quiz has no questions yet.');
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${questions.length} question${questions.length == 1 ? '' : 's'}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < questions.length; i++)
              _QuestionCard(number: i + 1, question: questions[i]),
          ],
        );
      },
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final canDecide = item.isPending;
    final allTicked = _ticked.every((value) => value);
    final source = item.source;

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860, maxHeight: 820),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(22, 16, 10, 16),
              decoration: const BoxDecoration(
                color: Color(0xFF0F2857),
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          [
                            item.kind == _Kind.lesson ? 'Lesson' : 'Quiz',
                            ?item.position,
                            ...item.details.take(3),
                          ].join(' · '),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          item.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    color: Colors.white,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ReviewStatusBadge(
                      status: item.status,
                      reviewedBy: item.reviewedBy,
                      note: item.note,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (source is AdminLesson) ..._lessonContent(source),
                  if (source is AdminQuiz) ..._quizContent(source),
                  if (canDecide) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Approval checklist',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    for (var i = 0; i < _checks.length; i++)
                      CheckboxListTile(
                        value: _ticked[i],
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        onChanged: _saving
                            ? null
                            : (value) =>
                                  setState(() => _ticked[i] = value ?? false),
                        title: Text(_checks[i]),
                      ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _note,
                      enabled: !_saving,
                      minLines: 2,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Notes for the admin',
                        hintText:
                            'Required when requesting changes. Optional when approving.',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ] else if (item.reviewedBy.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        '${ContentReviewStatus.label(item.status)} by '
                        '${item.reviewedBy}'
                        '${item.reviewedAt == null ? '' : ' on ${_date(item.reviewedAt!)}'}.',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'This item is not waiting for approval. The admin '
                        'sends it here when it is ready.',
                      ),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Color(0xFFB91C1C)),
                      ),
                    ),
                ],
              ),
            ),
            if (canDecide)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _saving ? null : () => _decide(approve: false),
                      icon: const Icon(Icons.assignment_return_outlined),
                      label: const Text('Request changes'),
                    ),
                    Tooltip(
                      message: allTicked
                          ? 'Approve for publishing'
                          : 'Tick every checklist item to approve',
                      child: FilledButton.icon(
                        onPressed: _saving || !allTicked
                            ? null
                            : () => _decide(approve: true),
                        icon: _saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.verified_outlined),
                        label: const Text('Approve for publishing'),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.body, this.code = false});
  final String title, body;
  final bool code;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFF5F8FD),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFDCE6F3)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF164BA5),
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        SelectableText(
          body,
          style: code
              ? const TextStyle(fontFamily: 'monospace', fontSize: 13)
              : const TextStyle(height: 1.45),
        ),
      ],
    ),
  );
}

/// One quiz question with every choice; the correct answer is marked so the
/// instructor can verify the answer key.
class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.number, required this.question});
  final int number;
  final AdminQuizQuestion question;

  @override
  Widget build(BuildContext context) {
    final snippet = question.codeSnippet?.trim() ?? '';
    final explanation = question.explanation?.trim() ?? '';
    final answerMissing = !question.options.contains(question.correctAnswer);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F8FD),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: answerMissing
              ? const Color(0xFFDC2626)
              : const Color(0xFFDCE6F3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Question $number · ${question.questionType.replaceAll('_', ' ')}',
            style: const TextStyle(
              color: Color(0xFF164BA5),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          SelectableText(
            question.questionText,
            style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4),
          ),
          if (snippet.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                snippet,
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'monospace',
                  fontSize: 13,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          for (final option in question.options)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    option == question.correctAnswer
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: option == question.correctAnswer
                        ? const Color(0xFF059669)
                        : const Color(0xFF94A3B8),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SelectableText(
                      option,
                      style: TextStyle(
                        fontWeight: option == question.correctAnswer
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (answerMissing)
            const Text(
              'The answer key does not match any choice.',
              style: TextStyle(
                color: Color(0xFFB91C1C),
                fontWeight: FontWeight.w700,
              ),
            ),
          if (explanation.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Explanation: $explanation',
              style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
            ),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFFF0F5FC),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(text, style: const TextStyle(fontSize: 11)),
  );
}
