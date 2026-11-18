import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pseudocode_apk/features/admin/models/admin_lesson.dart';
import 'package:pseudocode_apk/features/admin/models/admin_quiz.dart';
import 'package:pseudocode_apk/services/curriculum_order.dart';

/// Instructor side of the approval workflow for lessons and quizzes: reads
/// every item (including unpublished uploads) and records an approve /
/// request-changes decision. Firestore rules only let instructors change the
/// review fields, and only while an item is pending review.
class ContentReviewService {
  ContentReviewService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  Future<List<AdminLesson>> fetchLessons() async {
    final snapshot = await _db.collection('lessons').get();
    final lessons = snapshot.docs
        .map((doc) => AdminLesson.fromMap(doc.id, doc.data()))
        .toList();
    CurriculumKey.sort(
      lessons,
      (lesson) => CurriculumKey(
        language: lesson.language,
        sortOrder: lesson.sortOrder,
        difficulty: lesson.difficulty,
        createdAt: lesson.createdAt,
        title: lesson.title,
        id: lesson.id,
      ),
    );
    return lessons;
  }

  /// Quizzes in learning-path order: each quiz takes the position of the
  /// lesson it is linked to (see [lessons]), unlinked quizzes come last.
  Future<List<AdminQuiz>> fetchQuizzes(List<AdminLesson> lessons) async {
    final snapshot = await _db.collection('quizzes').get();
    final quizzes = snapshot.docs
        .map((doc) => AdminQuiz.fromMap(doc.id, doc.data()))
        .toList();
    final orderById = {for (final l in lessons) l.id: l.sortOrder};
    CurriculumKey.sort(
      quizzes,
      (quiz) => CurriculumKey(
        language: quiz.language,
        sortOrder: orderById[quiz.lessonId] ?? (1 << 20),
        difficulty: quiz.difficulty,
        createdAt: quiz.createdAt,
        title: quiz.title,
        id: quiz.id,
      ),
    );
    return quizzes;
  }

  /// Questions with their answer keys, so the instructor can check the
  /// correct answers. Instructors may read `quiz_answer_keys`; students may
  /// not.
  Future<List<AdminQuizQuestion>> fetchQuizQuestions(String quizId) async {
    final questions = await _db
        .collection('quizzes')
        .doc(quizId)
        .collection('questions')
        .get();
    final keys = await _db
        .collection('quiz_answer_keys')
        .doc(quizId)
        .collection('questions')
        .get();
    final keyById = {for (final doc in keys.docs) doc.id: doc.data()};
    final result = [
      for (final doc in questions.docs)
        AdminQuizQuestion.fromMap(doc.id, {...doc.data(), ...?keyById[doc.id]}),
    ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return result;
  }

  Future<void> approveLesson(String id, {String note = ''}) =>
      _decide('lessons', id, ContentReviewStatus.approved, note);

  Future<void> requestLessonChanges(String id, {required String note}) =>
      _decide('lessons', id, ContentReviewStatus.changesRequested, note);

  Future<void> approveQuiz(String id, {String note = ''}) =>
      _decide('quizzes', id, ContentReviewStatus.approved, note);

  Future<void> requestQuizChanges(String id, {required String note}) =>
      _decide('quizzes', id, ContentReviewStatus.changesRequested, note);

  Future<void> _decide(
    String collection,
    String id,
    String status,
    String note,
  ) async {
    final user = _auth.currentUser;
    final email = user?.email?.toLowerCase();
    if (user == null || email == null) {
      throw StateError('Sign in again to review content.');
    }
    final name = (user.displayName ?? '').trim();
    await _db.collection(collection).doc(id).update({
      'reviewStatus': status,
      'reviewNote': note.trim(),
      'reviewedBy': name.isEmpty ? email : '$name ($email)',
      'reviewedByUid': user.uid,
      'reviewedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
