import 'package:flutter_test/flutter_test.dart';
import 'package:pseudocode_apk/features/admin/models/admin_lesson.dart';
import 'package:pseudocode_apk/models/code_simulation_activity.dart';
import 'package:pseudocode_apk/models/lesson.dart';
import 'package:pseudocode_apk/models/puzzle.dart';
import 'package:pseudocode_apk/models/quiz.dart';
import 'package:pseudocode_apk/services/lesson_categories.dart';

Lesson lesson(
  String id, {
  String title = '',
  String topic = '',
  String category = '',
  String unitTitle = '',
}) => Lesson(
  id: id,
  title: title.isEmpty ? 'Lesson $id' : title,
  description: '',
  language: 'C++',
  estimatedMinutes: 10,
  sortOrder: 0,
  topic: topic,
  category: category,
  unitTitle: unitTitle,
);

void main() {
  group('category of a lesson', () {
    test('the admin-set category wins', () {
      final l = lesson(
        '1',
        topic: 'For loops',
        category: 'Repetition',
        unitTitle: 'Unit 3',
      );
      expect(l.categoryLabel, 'Repetition');
    });

    test('falls back to the syllabus unit title', () {
      final l = lesson('1', topic: 'For loops', unitTitle: 'Unit 3: Loops');
      expect(l.categoryLabel, 'Unit 3: Loops');
    });

    test('is matched from the topic, then the title', () {
      expect(lesson('1', topic: 'While Loop').categoryLabel, 'Loops');
      expect(
        lesson('2', topic: 'If-else statements').categoryLabel,
        'Control Structures',
      );
      expect(
        lesson('3', topic: 'Classes and Objects').categoryLabel,
        'Object-Oriented Programming',
      );
      expect(
        lesson('4', title: 'Introduction to Arrays in C++').categoryLabel,
        'Arrays and Strings',
      );
      expect(
        lesson('5', topic: 'Variables and Data Types').categoryLabel,
        'Variables, Data Types and Operators',
      );
    });

    test('a specific topic beats a generic "introduction" title', () {
      final l = lesson('1', title: 'Introduction to Loops', topic: '');
      expect(l.categoryLabel, 'Loops');
    });

    test('keywords match whole words only', () {
      // "Notification" contains "if" but is not about conditionals.
      expect(LessonCategories.inferCategory('Notification badges'), isNull);
      expect(
        lesson('1', topic: 'Notification badges').categoryLabel,
        LessonCategories.fallback,
      );
    });

    test('subtopic is the topic, or the title when no topic is set', () {
      expect(lesson('1', topic: 'For loops').subtopicLabel, 'For loops');
      expect(lesson('2', title: 'Hello World').subtopicLabel, 'Hello World');
    });

    test('reads category and unitTitle from Firestore data', () {
      final l = Lesson.fromMap('x', {
        'title': 'T',
        'category': 'Functions',
        'unitTitle': 'Unit 4',
      });
      expect(l.category, 'Functions');
      expect(l.unitTitle, 'Unit 4');
    });
  });

  group('grouping', () {
    test('keeps the learning-path order of categories and lessons', () {
      final track = [
        lesson('1', topic: 'Hello World', category: 'Basics'),
        lesson('2', topic: 'Variables', category: 'Basics'),
        lesson('3', topic: 'If statements', category: 'Decisions'),
        lesson('4', topic: 'Variables', category: 'Basics'),
        lesson('5', topic: 'Switch', category: 'Decisions'),
      ];
      final groups = LessonCategories.group<Lesson>(
        track,
        categoryOf: (l) => l.categoryLabel,
        subtopicOf: (l) => l.subtopicLabel,
      );

      expect(groups.map((g) => g.name), ['Basics', 'Decisions']);
      final basics = groups.first;
      expect(basics.subtopics.map((s) => s.name), ['Hello World', 'Variables']);
      expect(basics.subtopics[1].items.map((l) => l.id), ['2', '4']);
      expect(basics.items.map((l) => l.id), ['1', '2', '4']);
      expect(groups[1].items.map((l) => l.id), ['3', '5']);
    });

    test('names differing only in case or spacing share a group', () {
      final groups = LessonCategories.group<Lesson>(
        [
          lesson('1', topic: 'For Loops', category: 'Loops'),
          lesson('2', topic: 'for  loops', category: ' loops'),
        ],
        categoryOf: (l) => l.categoryLabel,
        subtopicOf: (l) => l.subtopicLabel,
      );
      expect(groups, hasLength(1));
      expect(groups.single.subtopics, hasLength(1));
      expect(groups.single.subtopics.single.items, hasLength(2));
    });
  });

  group('quizzes, puzzles, and tasks', () {
    test('read their category from Firestore like lessons do', () {
      final quiz = Quiz.fromMap('q', {
        'title': 'Loops Quiz',
        'topic': 'For loops',
        'unitTitle': 'Unit 3: Repetition',
      });
      expect(quiz.categoryLabel, 'Unit 3: Repetition');
      expect(quiz.subtopicLabel, 'For loops');

      final puzzle = Puzzle.fromMap('p', {
        'title': 'Fix the loop',
        'topic': 'While loops',
        'type': 'debugBug',
      });
      expect(puzzle.categoryLabel, 'Loops');
      expect(puzzle.subtopicLabel, 'While loops');

      final task = CodeSimulationActivity.fromMap('t', {
        'title': 'Sum an array',
        'topic': 'Arrays',
        'category': 'Data Handling',
      });
      expect(task.categoryLabel, 'Data Handling');
      expect(task.subtopicLabel, 'Arrays');
    });
  });

  group('admin lesson', () {
    AdminLesson admin({String category = ''}) => AdminLesson(
      id: 'a',
      title: 'For loops',
      topic: 'For loops',
      language: 'C++',
      difficulty: 'Easy',
      description: 'd',
      sortOrder: 1,
      isPublished: false,
      category: category,
    );

    test('saves the category', () {
      expect(admin(category: 'Loops').toMap()['category'], 'Loops');
    });

    test('changing the category does not send it back for review', () {
      expect(
        admin(category: 'Loops').reviewedContent,
        admin(category: 'Repetition').reviewedContent,
      );
    });

    test('shows the same category students see', () {
      expect(admin().categoryLabel, 'Loops');
    });
  });
}
