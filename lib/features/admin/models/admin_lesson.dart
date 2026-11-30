import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pseudocode_apk/features/admin/models/content_review.dart';
import 'package:pseudocode_apk/models/lesson_checkpoint.dart';
import 'package:pseudocode_apk/services/lesson_categories.dart';

export 'package:pseudocode_apk/features/admin/models/content_review.dart';
export 'package:pseudocode_apk/models/lesson_checkpoint.dart';

class AdminLesson {
  const AdminLesson({
    required this.id,
    required this.title,
    required this.topic,
    required this.language,
    required this.difficulty,
    required this.description,
    required this.sortOrder,
    required this.isPublished,
    this.createdAt,
    this.updatedAt,
    this.category = '',
    this.unitTitle = '',
    this.audiencePrograms = const [],
    this.yearLevels = const [],
    this.estimatedMinutes = 15,
    this.learningObjective = '',
    this.keyConcepts = const [],
    this.prerequisites = const [],
    this.introduction = '',
    this.workedExample = '',
    this.commonMistakes = '',
    this.summary = '',
    this.errorFocus = 'Concept',
    this.sourceCode = '',
    this.standardInput = '',
    this.expectedOutput = '',
    this.algorithmSteps = const [],
    this.pseudocode = '',
    this.checkpoints = const [],
    this.compilerValidated = false,
    this.compilerValidatedAt,
    this.reviewStatus = ContentReviewStatus.draft,
    this.reviewNote = '',
    this.reviewedBy = '',
    this.reviewedAt,
    this.submittedForReviewAt,
  });

  final String id;
  final String title;
  final String topic;
  final String language;
  final String difficulty;
  final String description;
  final int sortOrder;
  final bool isPublished;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Category the admin set. Empty means it is derived; see
  /// [categoryLabel].
  final String category;

  /// Syllabus unit the lesson was generated from (read only here).
  final String unitTitle;
  final List<String> audiencePrograms;
  final List<String> yearLevels;
  final int estimatedMinutes;
  final String learningObjective;
  final List<String> keyConcepts;
  final List<String> prerequisites;
  final String introduction;
  final String workedExample;
  final String commonMistakes;
  final String summary;
  final String errorFocus;
  final String sourceCode;
  final String standardInput;
  final String expectedOutput;
  final List<String> algorithmSteps;
  final String pseudocode;

  /// Check-your-understanding questions shown between sections. They are
  /// part of the reviewed content, so instructors approve them too.
  final List<LessonCheckpoint> checkpoints;
  final bool compilerValidated;
  final DateTime? compilerValidatedAt;
  final String reviewStatus;
  final String reviewNote;
  final String reviewedBy;
  final DateTime? reviewedAt;
  final DateTime? submittedForReviewAt;

  /// Category students see this lesson under.
  String get categoryLabel => LessonCategories.categoryOf(
    category: category,
    unitTitle: unitTitle,
    topic: topic,
    title: title,
  );

  bool get isApproved => reviewStatus == ContentReviewStatus.approved;
  bool get isPendingReview => reviewStatus == ContentReviewStatus.pending;
  bool get canSubmitForReview =>
      isReadyToPublish &&
      (reviewStatus == ContentReviewStatus.draft ||
          reviewStatus == ContentReviewStatus.changesRequested);

  /// Content is complete *and* an instructor approved it.
  bool get canPublish => isReadyToPublish && isApproved;

  /// Fields an instructor reviews. Changing any of them after approval sends
  /// the lesson back for review.
  Map<String, dynamic> get reviewedContent {
    final map = toMap();
    for (final key in const [
      'isPublished',
      'sortOrder',
      // Grouping only; it does not change what the instructor approved.
      'category',
      'reviewStatus',
      'reviewNote',
      'reviewedBy',
      'reviewedAt',
      'submittedForReviewAt',
      'compilerValidatedAt',
    ]) {
      map.remove(key);
    }
    return map;
  }

  bool get hasAudience => audiencePrograms.isNotEmpty && yearLevels.isNotEmpty;
  bool get hasStructuredContent =>
      learningObjective.trim().isNotEmpty &&
      keyConcepts.isNotEmpty &&
      algorithmSteps.isNotEmpty;
  bool get hasValidPractice => sourceCode.trim().isEmpty || compilerValidated;
  bool get isReadyToPublish =>
      title.trim().isNotEmpty &&
      description.trim().isNotEmpty &&
      hasAudience &&
      hasStructuredContent &&
      hasValidPractice;
  int get readinessPercent {
    final checks = <bool>[
      title.trim().isNotEmpty && description.trim().isNotEmpty,
      hasAudience,
      learningObjective.trim().isNotEmpty,
      keyConcepts.isNotEmpty,
      algorithmSteps.isNotEmpty,
      hasValidPractice,
    ];
    return (checks.where((value) => value).length / checks.length * 100)
        .round();
  }

  factory AdminLesson.fromMap(String id, Map<String, dynamic> map) {
    return AdminLesson(
      id: id,
      title: map['title'] as String? ?? '',
      topic: map['topic'] as String? ?? '',
      language: map['language'] as String? ?? 'C++',
      difficulty: map['difficulty'] as String? ?? 'Easy',
      description: map['description'] as String? ?? '',
      sortOrder: (map['sortOrder'] as num?)?.toInt() ?? 0,
      isPublished: map['isPublished'] as bool? ?? false,
      createdAt: _toDateTime(map['createdAt']),
      updatedAt: _toDateTime(map['updatedAt']),
      category: (map['category'] as String? ?? '').trim(),
      unitTitle: (map['unitTitle'] as String? ?? '').trim(),
      audiencePrograms: List<String>.from(
        map['audiencePrograms'] as List? ?? const [],
      ),
      yearLevels: List<String>.from(map['yearLevels'] as List? ?? const []),
      estimatedMinutes: (map['estimatedMinutes'] as num?)?.toInt() ?? 15,
      learningObjective: map['learningObjective'] as String? ?? '',
      keyConcepts: List<String>.from(map['keyConcepts'] as List? ?? const []),
      prerequisites: List<String>.from(
        map['prerequisites'] as List? ?? const [],
      ),
      introduction: map['introduction'] as String? ?? '',
      workedExample: map['workedExample'] as String? ?? '',
      commonMistakes: map['commonMistakes'] as String? ?? '',
      summary: map['summary'] as String? ?? '',
      errorFocus: map['errorFocus'] as String? ?? 'Concept',
      sourceCode: map['sourceCode'] as String? ?? '',
      standardInput: map['standardInput'] as String? ?? '',
      expectedOutput: map['expectedOutput'] as String? ?? '',
      algorithmSteps: List<String>.from(
        map['algorithmSteps'] as List? ?? const [],
      ),
      pseudocode: map['pseudocode'] as String? ?? '',
      checkpoints: LessonCheckpoint.listFrom(map['checkpoints']),
      compilerValidated: map['compilerValidated'] as bool? ?? false,
      compilerValidatedAt: _toDateTime(map['compilerValidatedAt']),
      reviewStatus: ContentReviewStatus.resolve(
        map['reviewStatus'],
        isPublished: map['isPublished'] as bool? ?? false,
      ),
      reviewNote: map['reviewNote'] as String? ?? '',
      reviewedBy: map['reviewedBy'] as String? ?? '',
      reviewedAt: _toDateTime(map['reviewedAt']),
      submittedForReviewAt: _toDateTime(map['submittedForReviewAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'topic': topic,
      'category': category,
      'language': language,
      'difficulty': difficulty,
      'description': description,
      'sortOrder': sortOrder,
      'isPublished': isPublished,
      'audiencePrograms': audiencePrograms,
      'yearLevels': yearLevels,
      'estimatedMinutes': estimatedMinutes,
      'learningObjective': learningObjective,
      'keyConcepts': keyConcepts,
      'prerequisites': prerequisites,
      'introduction': introduction,
      'workedExample': workedExample,
      'commonMistakes': commonMistakes,
      'summary': summary,
      'errorFocus': errorFocus,
      'sourceCode': sourceCode,
      'standardInput': standardInput,
      'expectedOutput': expectedOutput,
      'algorithmSteps': algorithmSteps,
      'pseudocode': pseudocode,
      'checkpoints': [for (final c in checkpoints) c.toMap()],
      'compilerValidated': compilerValidated,
      if (compilerValidatedAt != null)
        'compilerValidatedAt': Timestamp.fromDate(compilerValidatedAt!),
      'reviewStatus': reviewStatus,
      'reviewNote': reviewNote,
      'reviewedBy': reviewedBy,
    };
  }

  AdminLesson copyWith({
    String? id,
    String? title,
    String? topic,
    String? language,
    String? difficulty,
    String? description,
    int? sortOrder,
    bool? isPublished,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? category,
    String? unitTitle,
    List<String>? audiencePrograms,
    List<String>? yearLevels,
    int? estimatedMinutes,
    String? learningObjective,
    List<String>? keyConcepts,
    List<String>? prerequisites,
    String? introduction,
    String? workedExample,
    String? commonMistakes,
    String? summary,
    String? errorFocus,
    String? sourceCode,
    String? standardInput,
    String? expectedOutput,
    List<String>? algorithmSteps,
    String? pseudocode,
    List<LessonCheckpoint>? checkpoints,
    bool? compilerValidated,
    DateTime? compilerValidatedAt,
    String? reviewStatus,
    String? reviewNote,
    String? reviewedBy,
    DateTime? reviewedAt,
    DateTime? submittedForReviewAt,
  }) {
    return AdminLesson(
      id: id ?? this.id,
      title: title ?? this.title,
      topic: topic ?? this.topic,
      language: language ?? this.language,
      difficulty: difficulty ?? this.difficulty,
      description: description ?? this.description,
      sortOrder: sortOrder ?? this.sortOrder,
      isPublished: isPublished ?? this.isPublished,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      category: category ?? this.category,
      unitTitle: unitTitle ?? this.unitTitle,
      audiencePrograms: audiencePrograms ?? this.audiencePrograms,
      yearLevels: yearLevels ?? this.yearLevels,
      estimatedMinutes: estimatedMinutes ?? this.estimatedMinutes,
      learningObjective: learningObjective ?? this.learningObjective,
      keyConcepts: keyConcepts ?? this.keyConcepts,
      prerequisites: prerequisites ?? this.prerequisites,
      introduction: introduction ?? this.introduction,
      workedExample: workedExample ?? this.workedExample,
      commonMistakes: commonMistakes ?? this.commonMistakes,
      summary: summary ?? this.summary,
      errorFocus: errorFocus ?? this.errorFocus,
      sourceCode: sourceCode ?? this.sourceCode,
      standardInput: standardInput ?? this.standardInput,
      expectedOutput: expectedOutput ?? this.expectedOutput,
      algorithmSteps: algorithmSteps ?? this.algorithmSteps,
      pseudocode: pseudocode ?? this.pseudocode,
      checkpoints: checkpoints ?? this.checkpoints,
      compilerValidated: compilerValidated ?? this.compilerValidated,
      compilerValidatedAt: compilerValidatedAt ?? this.compilerValidatedAt,
      reviewStatus: reviewStatus ?? this.reviewStatus,
      reviewNote: reviewNote ?? this.reviewNote,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      submittedForReviewAt: submittedForReviewAt ?? this.submittedForReviewAt,
    );
  }

  static DateTime? _toDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
