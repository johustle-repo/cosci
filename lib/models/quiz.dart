import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pseudocode_apk/services/lesson_categories.dart';

class Quiz {
  const Quiz({
    required this.id,
    required this.title,
    required this.description,
    required this.totalItems,
    required this.language,
    required this.difficulty,
    required this.passingScore,
    required this.sortOrder,
    required this.topic,
    required this.xpReward,
    this.isPublished = true,
    this.attemptLimit = 3,
    this.errorFocus = 'concept',
    this.simulationId,
    this.shuffleQuestions = true,
    this.lessonId,
    this.createdAt,
    this.category = '',
    this.unitTitle = '',
  });

  final String id;
  final String title;
  final String description;
  final int totalItems;
  final String language;
  final String difficulty;
  final int passingScore;
  final int sortOrder;
  final String topic;
  final int xpReward;
  final bool isPublished;
  final int attemptLimit;
  final String errorFocus;
  final String? simulationId;
  final bool shuffleQuestions;

  /// Lesson this quiz assesses, when the admin linked one. Used to place the
  /// quiz right after its lesson in the learning path.
  final String? lessonId;

  /// Category set by the admin; empty means derived (see [categoryLabel]).
  final String category;

  /// Title of the syllabus unit the item was generated from, if any.
  final String unitTitle;
  final DateTime? createdAt;

  /// Category this item is listed under (admin category, else syllabus
  /// unit, else matched from its topic or title).
  String get categoryLabel => LessonCategories.categoryOf(
    category: category,
    unitTitle: unitTitle,
    topic: topic,
    title: title,
  );

  /// Subtopic this item covers inside its category.
  String get subtopicLabel =>
      LessonCategories.subtopicOf(topic: topic, title: title);

  factory Quiz.fromMap(
    String id,
    Map<String, dynamic> map, {
    int? questionCount,
  }) {
    final topic = _readString(map['topic']);
    final description = _readString(map['description']);
    final questionText = _readString(map['questionText']);

    return Quiz(
      id: id,
      category: _readString(map['category']),
      unitTitle: _readString(map['unitTitle']),
      title: _readString(map['title'], fallback: 'Untitled quiz'),
      description: description.isNotEmpty
          ? description
          : topic.isNotEmpty
          ? 'Practice questions for $topic.'
          : 'Quiz description is not available.',
      totalItems:
          questionCount ??
          _readInt(map['totalItems']) ??
          _readInt(map['questionCount']) ??
          (questionText.isNotEmpty ? 1 : 0),
      language: _readString(map['language'], fallback: 'C++'),
      difficulty: _readString(map['difficulty'], fallback: 'Easy'),
      passingScore: _readInt(map['passingScore']) ?? 80,
      sortOrder: _readInt(map['sortOrder']) ?? 0,
      topic: topic,
      xpReward: _readInt(map['xpReward']) ?? 20,
      isPublished: map['isPublished'] as bool? ?? true,
      attemptLimit: _readInt(map['attemptLimit']) ?? 3,
      errorFocus: _readString(map['errorFocus'], fallback: 'concept'),
      simulationId: _readString(map['simulationId']).isEmpty
          ? null
          : _readString(map['simulationId']),
      shuffleQuestions: map['shuffleQuestions'] as bool? ?? true,
      lessonId: _readString(map['lessonId']).isEmpty
          ? null
          : _readString(map['lessonId']),
      createdAt: switch (map['createdAt']) {
        final Timestamp value => value.toDate(),
        final DateTime value => value,
        _ => null,
      },
    );
  }
}

String _readString(Object? value, {String fallback = ''}) {
  if (value is String && value.isNotEmpty) {
    return value;
  }

  return fallback;
}

int? _readInt(Object? value) {
  if (value is int) {
    return value;
  }

  if (value is num) {
    return value.toInt();
  }

  if (value is String) {
    return int.tryParse(value);
  }

  return null;
}
