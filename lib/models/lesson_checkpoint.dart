/// A short "check your understanding" question placed between lesson
/// sections. Students answer it before moving on; a wrong answer shows the
/// explanation and can be retried. Checkpoints are formative: they gate the
/// lesson's "Done Reading" button but award no score.
class LessonCheckpoint {
  const LessonCheckpoint({
    required this.question,
    required this.choices,
    required this.answerIndex,
    this.explanation = '',
    this.after = CheckpointPlacement.workedExample,
  });

  final String question;
  final List<String> choices;

  /// Index into [choices] of the correct answer.
  final int answerIndex;

  /// Shown after the student answers, right or wrong.
  final String explanation;

  /// Lesson section this checkpoint follows; one of [CheckpointPlacement].
  final String after;

  static const minChoices = 2;
  static const maxChoices = 4;

  /// Usable by students: a question, 2 to 4 distinct non-empty choices, and
  /// an answer that points at one of them.
  bool get isValid {
    final cleaned = choices.map((c) => c.trim()).toList();
    return question.trim().isNotEmpty &&
        cleaned.length >= minChoices &&
        cleaned.length <= maxChoices &&
        cleaned.every((c) => c.isNotEmpty) &&
        cleaned.toSet().length == cleaned.length &&
        answerIndex >= 0 &&
        answerIndex < cleaned.length;
  }

  String get correctChoice => answerIndex >= 0 && answerIndex < choices.length
      ? choices[answerIndex]
      : '';

  LessonCheckpoint copyWith({
    String? question,
    List<String>? choices,
    int? answerIndex,
    String? explanation,
    String? after,
  }) => LessonCheckpoint(
    question: question ?? this.question,
    choices: choices ?? this.choices,
    answerIndex: answerIndex ?? this.answerIndex,
    explanation: explanation ?? this.explanation,
    after: after ?? this.after,
  );

  Map<String, dynamic> toMap() => {
    'question': question.trim(),
    'choices': choices.map((c) => c.trim()).toList(),
    'answerIndex': answerIndex,
    'explanation': explanation.trim(),
    'after': after,
  };

  /// Reads one checkpoint. [position] is its index in the list and picks a
  /// default placement when none is stored. Accepts `answer` as the correct
  /// choice's text when `answerIndex` is missing (AI output often does this).
  static LessonCheckpoint? fromMap(Object? raw, {int position = 0}) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final choices = (map['choices'] ?? map['options']) is List
        ? [
            for (final c in (map['choices'] ?? map['options']) as List)
              c.toString().trim(),
          ]
        : const <String>[];
    var answerIndex = switch (map['answerIndex'] ?? map['correctIndex']) {
      final num n => n.toInt(),
      final String s => int.tryParse(s) ?? -1,
      _ => -1,
    };
    if (answerIndex < 0 && map['answer'] is String) {
      answerIndex = choices.indexOf((map['answer'] as String).trim());
    }
    final after = map['after']?.toString() ?? '';
    final checkpoint = LessonCheckpoint(
      question: map['question']?.toString().trim() ?? '',
      choices: choices,
      answerIndex: answerIndex,
      explanation: map['explanation']?.toString().trim() ?? '',
      after: CheckpointPlacement.all.contains(after)
          ? after
          : CheckpointPlacement.defaultFor(position),
    );
    return checkpoint.isValid ? checkpoint : null;
  }

  /// Reads a stored list, dropping malformed entries.
  static List<LessonCheckpoint> listFrom(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final (i, entry) in raw.indexed)
        ?LessonCheckpoint.fromMap(entry, position: i),
    ];
  }
}

/// The lesson sections a checkpoint can follow, in reading order.
class CheckpointPlacement {
  const CheckpointPlacement._();

  static const introduction = 'introduction';
  static const algorithm = 'algorithm';
  static const workedExample = 'workedExample';
  static const code = 'code';
  static const commonMistakes = 'commonMistakes';
  static const summary = 'summary';

  static const all = [
    introduction,
    algorithm,
    workedExample,
    code,
    commonMistakes,
    summary,
  ];

  static String label(String placement) => switch (placement) {
    introduction => 'After the Introduction',
    algorithm => 'After How the Algorithm Works',
    workedExample => 'After the Worked Example',
    code => 'After the Code Example',
    commonMistakes => 'After the Error Focus',
    summary => 'After the Lesson Summary',
    _ => 'Before finishing the lesson',
  };

  /// Spreads checkpoints without a placement through the lesson: the first
  /// after the introduction, the second after the worked example, the rest
  /// after the summary.
  static String defaultFor(int position) => switch (position) {
    0 => introduction,
    1 => workedExample,
    _ => summary,
  };
}
