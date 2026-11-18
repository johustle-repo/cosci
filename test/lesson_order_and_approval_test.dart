import 'package:flutter_test/flutter_test.dart';
import 'package:pseudocode_apk/features/admin/models/admin_lesson.dart';
import 'package:pseudocode_apk/features/admin/models/admin_quiz.dart';
import 'package:pseudocode_apk/features/admin/providers/admin_lessons_provider.dart';
import 'package:pseudocode_apk/features/admin/providers/admin_quizzes_provider.dart';
import 'package:pseudocode_apk/models/quiz.dart';
import 'package:pseudocode_apk/services/curriculum_order.dart';
import 'package:pseudocode_apk/services/quiz_service.dart';

AdminLesson _lesson(
  String id, {
  String language = 'C++',
  int order = 1,
  String difficulty = 'Easy',
  DateTime? createdAt,
  bool published = false,
  String review = ContentReviewStatus.draft,
  String title = 'Lesson',
}) => AdminLesson(
  id: id,
  title: title,
  topic: 'Topic',
  language: language,
  difficulty: difficulty,
  description: 'Description',
  sortOrder: order,
  isPublished: published,
  createdAt: createdAt,
  reviewStatus: review,
  audiencePrograms: const ['BS Computer Science'],
  yearLevels: const ['1st Year'],
  learningObjective: 'Explain loops.',
  keyConcepts: const ['loop'],
  algorithmSteps: const ['step'],
);

Quiz _quiz(
  String id, {
  String language = 'C++',
  String topic = '',
  String? lessonId,
  int order = 0,
  String title = 'Quiz',
}) => Quiz(
  id: id,
  title: title,
  description: '',
  totalItems: 5,
  language: language,
  difficulty: 'Easy',
  passingScore: 80,
  sortOrder: order,
  topic: topic,
  xpReward: 20,
  lessonId: lessonId,
);

CurriculumKey _key(AdminLesson lesson) => CurriculumKey(
  language: lesson.language,
  sortOrder: lesson.sortOrder,
  difficulty: lesson.difficulty,
  createdAt: lesson.createdAt,
  title: lesson.title,
  id: lesson.id,
);

void main() {
  group('CurriculumKey', () {
    test('groups by language track, then syllabus order', () {
      final lessons = [
        _lesson('js1', language: 'JavaScript', order: 1),
        _lesson('java2', language: 'java', order: 2),
        _lesson('cpp2', language: 'C++', order: 2),
        _lesson('java1', language: 'Java', order: 1),
        _lesson('cpp1', language: 'cpp', order: 1),
      ];
      CurriculumKey.sort(lessons, _key);
      expect(lessons.map((l) => l.id), [
        'cpp1',
        'cpp2',
        'java1',
        'java2',
        'js1',
      ]);
    });

    test('breaks sortOrder ties by difficulty, then upload date', () {
      final lessons = [
        _lesson('hard', difficulty: 'Hard'),
        _lesson('late', createdAt: DateTime(2026, 3)),
        _lesson('early', createdAt: DateTime(2026, 1)),
        _lesson('medium', difficulty: 'Medium'),
      ];
      CurriculumKey.sort(lessons, _key);
      expect(lessons.map((l) => l.id), ['early', 'late', 'medium', 'hard']);
    });

    test('renumber returns 1..n per track and only changed lessons', () {
      final lessons = [
        _lesson('a', order: 1),
        _lesson('b', order: 1),
        _lesson('c', order: 7),
        _lesson('j', language: 'Java', order: 1),
        _lesson('k', language: 'Java', order: 5),
      ];
      final changes = CurriculumKey.renumber(
        lessons,
        idOf: (l) => l.id,
        languageOf: (l) => l.language,
        sortOrderOf: (l) => l.sortOrder,
      );
      expect(changes, {'b': 2, 'c': 3, 'k': 2});
    });
  });

  group('QuizService.orderQuizzes', () {
    const lessons = [
      LessonPosition(
        id: 'L1',
        language: 'C++',
        sortOrder: 1,
        topic: 'Variables',
      ),
      LessonPosition(id: 'L2', language: 'C++', sortOrder: 2, topic: 'Loops'),
      LessonPosition(id: 'J1', language: 'Java', sortOrder: 1, topic: 'Loops'),
    ];

    test('places quizzes after their lesson instead of alphabetically', () {
      final ordered = QuizService.orderQuizzes([
        _quiz('loops', title: 'A loops quiz', lessonId: 'L2'),
        _quiz('vars', title: 'Z variables quiz', lessonId: 'L1'),
        _quiz('java', language: 'Java', title: 'B', lessonId: 'J1'),
      ], lessons);
      expect(ordered.map((q) => q.id), ['vars', 'loops', 'java']);
    });

    test('falls back to the topic, then puts unlinked quizzes last', () {
      final ordered = QuizService.orderQuizzes([
        _quiz('extra', title: 'Bonus'),
        _quiz('loops', topic: 'loops'),
        _quiz('vars', topic: 'Variables'),
      ], lessons);
      expect(ordered.map((q) => q.id), ['vars', 'loops', 'extra']);
    });
  });

  group('Lesson approval', () {
    test('legacy lessons without a status: published ones stay approved', () {
      expect(
        ContentReviewStatus.resolve(null, isPublished: true),
        ContentReviewStatus.approved,
      );
      expect(
        ContentReviewStatus.resolve(null, isPublished: false),
        ContentReviewStatus.draft,
      );
    });

    test('a complete lesson can be published only after approval', () {
      expect(_lesson('a').isReadyToPublish, isTrue);
      expect(_lesson('a').canPublish, isFalse);
      expect(_lesson('a').canSubmitForReview, isTrue);
      expect(
        _lesson('a', review: ContentReviewStatus.pending).canSubmitForReview,
        isFalse,
      );
      expect(
        _lesson('a', review: ContentReviewStatus.approved).canPublish,
        isTrue,
      );
    });

    test('editing approved content sends the lesson back for review', () {
      final approved = _lesson('a', review: ContentReviewStatus.approved);
      final edited = _lesson(
        'a',
        title: 'Changed title',
      ); // form output has no review fields
      expect(
        AdminLessonsProvider.reviewStateAfterEdit(
          approved,
          edited,
        ).reviewStatus,
        ContentReviewStatus.pending,
      );
    });

    test('reordering or toggling publish keeps the approval', () {
      final approved = _lesson('a', review: ContentReviewStatus.approved);
      final moved = _lesson('a', order: 9, published: true);
      expect(
        AdminLessonsProvider.reviewStateAfterEdit(approved, moved).reviewStatus,
        ContentReviewStatus.approved,
      );
    });
  });

  group('Quiz approval', () {
    AdminQuiz quiz({
      String review = ContentReviewStatus.draft,
      int passing = 80,
      bool published = false,
    }) => AdminQuiz(
      id: 'q',
      title: 'Loops quiz',
      topic: 'Loops',
      difficulty: 'Easy',
      xpReward: 30,
      isPublished: published,
      audiencePrograms: const ['BS Computer Science'],
      yearLevels: const ['1st Year'],
      passingScore: passing,
      reviewStatus: review,
    );

    test(
      'legacy published quizzes stay approved, new ones start as drafts',
      () {
        expect(
          AdminQuiz.fromMap('a', {'isPublished': true}).isApproved,
          isTrue,
        );
        expect(
          AdminQuiz.fromMap('b', const {}).reviewStatus,
          ContentReviewStatus.draft,
        );
      },
    );

    test('a complete quiz can be published only after approval', () {
      expect(quiz().isReadyToPublish, isTrue);
      expect(quiz().canPublish, isFalse);
      expect(quiz().canSubmitForReview, isTrue);
      expect(quiz(review: ContentReviewStatus.approved).canPublish, isTrue);
    });

    test('changing approved settings sends the quiz back for review', () {
      final approved = quiz(review: ContentReviewStatus.approved);
      expect(
        AdminQuizzesProvider.reviewStateAfterEdit(
          approved,
          quiz(passing: 60),
        ).reviewStatus,
        ContentReviewStatus.pending,
      );
      expect(
        AdminQuizzesProvider.reviewStateAfterEdit(
          approved,
          quiz(published: true),
        ).reviewStatus,
        ContentReviewStatus.approved,
      );
    });
  });
}
