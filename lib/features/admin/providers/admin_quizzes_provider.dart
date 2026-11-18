import 'dart:convert';

import 'package:flutter/scheduler.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pseudocode_apk/features/admin/utils/admin_error_message.dart';
import 'package:flutter/widgets.dart';
import 'package:pseudocode_apk/features/admin/models/admin_quiz.dart';
import 'package:pseudocode_apk/features/admin/services/admin_firestore_service.dart';
import 'package:pseudocode_apk/features/admin/services/admin_log_service.dart';

class AdminQuizzesProvider extends ChangeNotifier {
  AdminFirestoreService? _service;
  AdminLogService? _logger;

  List<AdminQuiz> _quizzes = [];
  AdminQuiz? _selectedQuiz;
  List<AdminQuizQuestion> _questions = [];
  bool _isLoading = false;
  bool _isSaving = false;
  bool _isQuestionsLoading = false;
  String? _error;
  bool _hasLoaded = false;

  List<AdminQuiz> get quizzes => _quizzes;
  AdminQuiz? get selectedQuiz => _selectedQuiz;
  List<AdminQuizQuestion> get questions => _questions;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get isQuestionsLoading => _isQuestionsLoading;
  String? get error => _error;

  void attach(AdminFirestoreService service, AdminLogService logger) {
    if (identical(_service, service)) return;
    _service = service;
    _logger = logger;
  }

  Future<void> loadQuizzes({bool forceRefresh = false}) async {
    if (_service == null || _isLoading || (!forceRefresh && _hasLoaded)) return;
    _isLoading = true;
    _error = null;
    _notifySafely();
    try {
      _quizzes = await _service!.fetchQuizzes();
      _hasLoaded = true;
    } catch (e) {
      _error = adminErrorMessage(e);
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  Future<void> loadQuestions(String quizId) async {
    if (_service == null) return;
    _isQuestionsLoading = true;
    _error = null;
    _notifySafely();
    try {
      _questions = await _service!.fetchQuizQuestions(quizId);
    } catch (e) {
      _error = adminErrorMessage(e);
    } finally {
      _isQuestionsLoading = false;
      _notifySafely();
    }
  }

  void selectQuiz(AdminQuiz quiz) {
    _selectedQuiz = quiz;
    _questions = [];
    _notifySafely();
    loadQuestions(quiz.id);
  }

  Future<bool> createQuiz(AdminQuiz quiz) async {
    if (_service == null) return false;
    _isSaving = true;
    _notifySafely();
    try {
      if (quiz.isPublished) {
        throw StateError(
          'Create the quiz as a draft, add questions, then publish it.',
        );
      }
      final ref = await _service!.createQuiz(quiz);
      await _logger?.logCreate(
        'quizzes',
        'Created quiz: ${quiz.title}',
        id: ref.id,
      );
      await loadQuizzes(forceRefresh: true);
      return true;
    } catch (e) {
      _error = adminErrorMessage(e);
      return false;
    } finally {
      _isSaving = false;
      _notifySafely();
    }
  }

  Future<bool> createQuizWithQuestions(
    AdminQuiz quiz,
    List<AdminQuizQuestion> questions,
  ) async {
    if (_service == null) return false;
    _isSaving = true;
    _error = null;
    _notifySafely();
    DocumentReference? quizRef;
    try {
      if (questions.isEmpty) {
        throw StateError('Generate at least one multiple-choice question.');
      }
      final stems = <String>{};
      for (final question in questions) {
        final stem = question.questionText
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
            .trim();
        final options = question.options
            .map((value) => value.trim().toLowerCase())
            .where((value) => value.isNotEmpty)
            .toList();
        final answer = question.correctAnswer.trim().toLowerCase();
        if (!stems.add(stem)) {
          throw StateError(
            'Quiz generation found a repeated question. Generate the quiz again.',
          );
        }
        if (question.questionText.trim().length < 12 ||
            question.questionText.trim().length > 240) {
          throw StateError(
            'Every quiz question must be a clear sentence between 12 and 240 characters.',
          );
        }
        if (options.length != 4 || options.toSet().length != 4) {
          throw StateError(
            'Every quiz question must have four different answer choices.',
          );
        }
        if (options.where((value) => value == answer).length != 1) {
          throw StateError(
            'Every quiz question must contain its correct answer exactly once.',
          );
        }
      }
      quizRef = await _service!.createQuiz(quiz.copyWith(isPublished: false));
      for (final question in questions) {
        await _service!.saveQuizQuestion(quizRef.id, question);
      }
      await _logger?.logCreate(
        'quizzes',
        'Generated quiz from lesson: ${quiz.title}',
        id: quizRef.id,
      );
      await loadQuizzes(forceRefresh: true);
      return true;
    } catch (e) {
      if (quizRef != null) {
        try {
          await _service!.deleteQuiz(quizRef.id);
        } catch (_) {}
      }
      _error = adminErrorMessage(e);
      return false;
    } finally {
      _isSaving = false;
      _notifySafely();
    }
  }

  Future<bool> updateQuiz(AdminQuiz quiz) async {
    if (_service == null) return false;
    _isSaving = true;
    _notifySafely();
    try {
      final previous = _quizzes.where((item) => item.id == quiz.id).firstOrNull;
      quiz = reviewStateAfterEdit(previous, quiz);
      // A quiz that is already live stays live while an edit is re-reviewed;
      // only a first publish needs the approval.
      if (quiz.isPublished &&
          !quiz.isApproved &&
          !(previous?.isPublished ?? false)) {
        throw StateError(
          'An instructor must approve this quiz before it can be published.',
        );
      }
      if (quiz.isPublished) {
        if (!quiz.isReadyToPublish) {
          throw StateError('Complete all quiz requirements before publishing.');
        }
        final questions = await _service!.fetchQuizQuestions(quiz.id);
        if (questions.isEmpty ||
            questions.any(
              (q) =>
                  q.options.length < 2 ||
                  q.correctAnswer.trim().isEmpty ||
                  !q.options.contains(q.correctAnswer),
            )) {
          throw StateError(
            'Add valid questions and secure answer keys before publishing.',
          );
        }
      }
      await _service!.updateQuiz(quiz);
      if (previous != null &&
          !previous.isPendingReview &&
          quiz.isPendingReview) {
        await _service!.submitQuizzesForReview([quiz.id]);
      }
      await _logger?.logUpdate(
        'quizzes',
        'Updated quiz: ${quiz.title}',
        id: quiz.id,
      );
      await loadQuizzes(forceRefresh: true);
      return true;
    } catch (e) {
      _error = adminErrorMessage(e);
      return false;
    } finally {
      _isSaving = false;
      _notifySafely();
    }
  }

  Future<bool> deleteQuiz(String id, String title) async {
    if (_service == null) return false;
    try {
      await _service!.deleteQuiz(id);
      await _logger?.logDelete('quizzes', 'Deleted quiz: $title', id: id);
      _quizzes.removeWhere((q) => q.id == id);
      _notifySafely();
      return true;
    } catch (e) {
      _error = adminErrorMessage(e);
      _notifySafely();
      return false;
    }
  }

  Future<void> togglePublished(String id, bool isPublished) async {
    if (_service == null) return;
    try {
      final quiz = _quizzes.where((item) => item.id == id).firstOrNull;
      if (isPublished && (quiz == null || !quiz.isReadyToPublish)) {
        throw StateError(
          'Complete the title, topic, language, focus, audience, year level, passing score, and attempt limit before publishing.',
        );
      }
      if (isPublished && !quiz!.isApproved) {
        throw StateError(
          'An instructor must approve "${quiz.title}" before it can be published.',
        );
      }
      if (isPublished && !await _hasValidQuestions(id)) {
        throw StateError(
          'Add valid questions and secure answer keys before publishing.',
        );
      }
      await _service!.toggleQuizPublished(id, isPublished);
      final idx = _quizzes.indexWhere((q) => q.id == id);
      if (idx != -1) {
        _quizzes[idx] = _quizzes[idx].copyWith(isPublished: isPublished);
        _notifySafely();
      }
    } catch (e) {
      _error = adminErrorMessage(e);
      _notifySafely();
    }
  }

  Future<bool> saveQuestion(String quizId, AdminQuizQuestion question) async {
    if (_service == null) return false;
    try {
      await _service!.saveQuizQuestion(quizId, question);
      await _reopenReviewAfterQuestionChange(quizId);
      await loadQuestions(quizId);
      return true;
    } catch (e) {
      _error = adminErrorMessage(e);
      _notifySafely();
      return false;
    }
  }

  Future<bool> deleteQuestion(String quizId, String questionId) async {
    if (_service == null) return false;
    try {
      await _service!.deleteQuizQuestion(quizId, questionId);
      await _reopenReviewAfterQuestionChange(quizId);
      _questions.removeWhere((q) => q.id == questionId);
      _notifySafely();
      return true;
    } catch (e) {
      _error = adminErrorMessage(e);
      _notifySafely();
      return false;
    }
  }

  /// Sends a quiz to the instructor review queue. The quiz settings must be
  /// complete and every question must have a valid answer key.
  Future<bool> submitForReview(AdminQuiz quiz) async {
    if (_service == null) return false;
    try {
      if (!quiz.canSubmitForReview) {
        throw StateError(
          quiz.isPendingReview
              ? 'This quiz is already waiting for instructor approval.'
              : quiz.isApproved
              ? 'This quiz is already approved.'
              : 'Complete ${quiz.readinessIssues.join(', ')} before sending for approval.',
        );
      }
      if (!await _hasValidQuestions(quiz.id)) {
        throw StateError(
          'Add valid questions with answer keys before sending for approval.',
        );
      }
      await _service!.submitQuizzesForReview([quiz.id]);
      await _logger?.logUpdate(
        'quizzes',
        'Submitted quiz for instructor review: ${quiz.title}',
        id: quiz.id,
      );
      _replace(
        quiz.id,
        (item) => item.copyWith(
          reviewStatus: ContentReviewStatus.pending,
          submittedForReviewAt: DateTime.now(),
        ),
      );
      return true;
    } catch (e) {
      _error = adminErrorMessage(e);
      _notifySafely();
      return false;
    }
  }

  Future<bool> _hasValidQuestions(String quizId) async {
    final questions = await _service!.fetchQuizQuestions(quizId);
    return questions.isNotEmpty &&
        !questions.any(
          (q) =>
              q.questionText.trim().isEmpty ||
              q.options.length < 2 ||
              q.correctAnswer.trim().isEmpty ||
              !q.options.contains(q.correctAnswer),
        );
  }

  /// Questions are part of what the instructor approved, so changing one
  /// sends an approved quiz back for review.
  Future<void> _reopenReviewAfterQuestionChange(String quizId) async {
    final quiz = _quizzes.where((item) => item.id == quizId).firstOrNull;
    if (quiz == null || !quiz.isApproved) return;
    await _service!.submitQuizzesForReview([quizId]);
    _replace(
      quizId,
      (item) => item.copyWith(
        reviewStatus: ContentReviewStatus.pending,
        submittedForReviewAt: DateTime.now(),
      ),
    );
  }

  void _replace(String id, AdminQuiz Function(AdminQuiz) update) {
    final index = _quizzes.indexWhere((item) => item.id == id);
    if (index == -1) return;
    _quizzes[index] = update(_quizzes[index]);
    if (_selectedQuiz?.id == id) _selectedQuiz = _quizzes[index];
    _notifySafely();
  }

  /// Review fields for an edited quiz. Unchanged settings keep the review
  /// decision; changing reviewed settings after approval sends the quiz back
  /// to the instructor queue.
  static AdminQuiz reviewStateAfterEdit(AdminQuiz? previous, AdminQuiz edited) {
    if (previous == null) return edited;
    final kept = edited.copyWith(
      reviewStatus: previous.reviewStatus,
      reviewNote: previous.reviewNote,
      reviewedBy: previous.reviewedBy,
      reviewedAt: previous.reviewedAt,
      submittedForReviewAt: previous.submittedForReviewAt,
    );
    final changed =
        jsonEncode(previous.reviewedContent) !=
        jsonEncode(kept.reviewedContent);
    if (changed && previous.isApproved) {
      return kept.copyWith(reviewStatus: ContentReviewStatus.pending);
    }
    return kept;
  }

  void clearError() {
    _error = null;
    _notifySafely();
  }

  void _notifySafely() {
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      if (hasListeners) notifyListeners();
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (hasListeners) notifyListeners();
    });
  }
}
