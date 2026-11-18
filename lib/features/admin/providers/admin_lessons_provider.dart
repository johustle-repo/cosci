import 'dart:convert';

import 'package:flutter/scheduler.dart';
import 'package:pseudocode_apk/features/admin/utils/admin_error_message.dart';
import 'package:flutter/widgets.dart';
import 'package:pseudocode_apk/features/admin/models/admin_lesson.dart';
import 'package:pseudocode_apk/features/admin/services/admin_firestore_service.dart';
import 'package:pseudocode_apk/features/admin/services/admin_log_service.dart';
import 'package:pseudocode_apk/services/curriculum_order.dart';
import 'package:pseudocode_apk/services/language_tracks.dart';

class AdminLessonsProvider extends ChangeNotifier {
  AdminFirestoreService? _service;
  AdminLogService? _logger;

  List<AdminLesson> _lessons = [];
  bool _isLoading = false;
  bool _isSaving = false;
  String? _error;
  Map<String, int> _completionCounts = const {};
  bool _hasLoaded = false;

  List<AdminLesson> get lessons => _lessons;
  List<AdminLesson> get recentDrafts {
    final drafts = _lessons.where((lesson) => !lesson.isPublished).toList()
      ..sort((a, b) {
        final aDate = a.createdAt ?? a.updatedAt ?? DateTime(1970);
        final bDate = b.createdAt ?? b.updatedAt ?? DateTime(1970);
        return bDate.compareTo(aDate);
      });
    return drafts.take(4).toList(growable: false);
  }

  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get error => _error;
  Map<String, int> get completionCounts => _completionCounts;

  void attach(AdminFirestoreService service, AdminLogService logger) {
    if (identical(_service, service)) return;
    _service = service;
    _logger = logger;
  }

  Future<void> loadLessons({bool forceRefresh = false}) async {
    if (_service == null || _isLoading || (!forceRefresh && _hasLoaded)) return;
    _isLoading = true;
    _error = null;
    _notifySafely();
    try {
      _lessons = await _service!.fetchLessons();
      _hasLoaded = true;
    } catch (e) {
      _error = adminErrorMessage(e);
    }
    try {
      _completionCounts = await _service!.fetchLessonCompletionCounts();
    } catch (e) {
      _error ??= adminErrorMessage(e);
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  Future<List<Map<String, dynamic>>> loadRevisions(String lessonId) async {
    if (_service == null) return const [];
    return _service!.fetchLessonRevisions(lessonId);
  }

  Future<bool> createLesson(AdminLesson lesson) async {
    if (_service == null) return false;
    _isSaving = true;
    _notifySafely();
    try {
      if (lesson.isPublished) {
        throw StateError(
          'Save the lesson as a draft and send it for instructor review before publishing.',
        );
      }
      await _service!.createLesson(lesson);
      await _logger?.logCreate('lessons', 'Created lesson: ${lesson.title}');
      await loadLessons(forceRefresh: true);
      return true;
    } catch (e) {
      _error = adminErrorMessage(e);
      return false;
    } finally {
      _isSaving = false;
      _notifySafely();
    }
  }

  Future<bool> updateLesson(AdminLesson lesson) async {
    if (_service == null) return false;
    _isSaving = true;
    _notifySafely();
    try {
      final previous = _lessons
          .where((item) => item.id == lesson.id)
          .firstOrNull;
      final reviewed = reviewStateAfterEdit(previous, lesson);
      // A lesson that is already live stays live while a content edit is
      // re-reviewed; only a first publish needs the approval.
      if (reviewed.isPublished &&
          !reviewed.isApproved &&
          !(previous?.isPublished ?? false)) {
        throw StateError(
          'This lesson needs instructor approval before it can be published.',
        );
      }
      await _service!.updateLesson(reviewed);
      if (previous != null &&
          previous.reviewStatus != ContentReviewStatus.pending &&
          reviewed.reviewStatus == ContentReviewStatus.pending) {
        await _service!.submitLessonsForReview([reviewed.id]);
      }
      await _logger?.logUpdate(
        'lessons',
        'Updated lesson: ${lesson.title}',
        id: lesson.id,
      );
      await loadLessons(forceRefresh: true);
      return true;
    } catch (e) {
      _error = adminErrorMessage(e);
      return false;
    } finally {
      _isSaving = false;
      _notifySafely();
    }
  }

  Future<bool> deleteLesson(String lessonId, String title) async {
    if (_service == null) return false;
    try {
      await _service!.deleteLesson(lessonId);
      await _logger?.logDelete(
        'lessons',
        'Deleted lesson: $title',
        id: lessonId,
      );
      _lessons.removeWhere((l) => l.id == lessonId);
      _notifySafely();
      return true;
    } catch (e) {
      _error = adminErrorMessage(e);
      _notifySafely();
      return false;
    }
  }

  Future<void> togglePublished(String lessonId, bool isPublished) async {
    if (_service == null) return;
    try {
      final lesson = _lessons.where((item) => item.id == lessonId).firstOrNull;
      if (isPublished && (lesson == null || !lesson.isReadyToPublish)) {
        throw StateError(
          'Complete the audience, structured lesson content, algorithm, and compiler validation before publishing.',
        );
      }
      if (isPublished && !lesson!.isApproved) {
        throw StateError(
          'An instructor must approve "${lesson.title}" before it can be published.',
        );
      }
      await _service!.toggleLessonPublished(lessonId, isPublished);
      final action = isPublished ? 'Published' : 'Unpublished';
      await _logger?.logPublish(
        'lessons',
        '$action lesson: $lessonId',
        id: lessonId,
      );
      final idx = _lessons.indexWhere((l) => l.id == lessonId);
      if (idx != -1) {
        _lessons[idx] = _lessons[idx].copyWith(isPublished: isPublished);
        _notifySafely();
      }
    } catch (e) {
      _error = adminErrorMessage(e);
      _notifySafely();
    }
  }

  /// Sends lessons to the instructor review queue. Only lessons whose content
  /// is complete and that are not already pending or approved are sent.
  /// Returns how many were submitted.
  Future<int> submitForReview(Iterable<AdminLesson> lessons) async {
    if (_service == null) return 0;
    final ids = lessons
        .where((lesson) => lesson.canSubmitForReview)
        .map((lesson) => lesson.id)
        .toList();
    if (ids.isEmpty) return 0;
    try {
      await _service!.submitLessonsForReview(ids);
      await _logger?.logUpdate(
        'lessons',
        'Submitted ${ids.length} lesson(s) for instructor review',
      );
      _lessons = [
        for (final lesson in _lessons)
          ids.contains(lesson.id)
              ? lesson.copyWith(
                  reviewStatus: ContentReviewStatus.pending,
                  submittedForReviewAt: DateTime.now(),
                )
              : lesson,
      ];
      _notifySafely();
      return ids.length;
    } catch (e) {
      _error = adminErrorMessage(e);
      _notifySafely();
      return 0;
    }
  }

  /// Lessons of one language track, in learning-path order.
  List<AdminLesson> trackLessons(String language) {
    final track = LanguageTracks.normalize(language);
    return _lessons
        .where((lesson) => LanguageTracks.normalize(lesson.language) == track)
        .toList();
  }

  /// Renumbers every language track to 1, 2, 3, ... in its current order,
  /// removing duplicate and missing sort orders. Returns how many lessons
  /// changed.
  Future<int> arrangeLessons() => _applyOrder([..._lessons]);

  /// Moves [lesson] one place up (delta -1) or down (delta 1) inside its
  /// language track, then renumbers that track.
  Future<void> moveLesson(AdminLesson lesson, int delta) async {
    final track = trackLessons(lesson.language);
    final from = track.indexWhere((item) => item.id == lesson.id);
    final to = from + delta;
    if (from == -1 || to < 0 || to >= track.length) return;
    final moved = track.removeAt(from);
    track.insert(to, moved);
    await _applyOrder(track);
  }

  Future<int> _applyOrder(List<AdminLesson> ordered) async {
    if (_service == null) return 0;
    final changes = CurriculumKey.renumber(
      ordered,
      idOf: (lesson) => lesson.id,
      languageOf: (lesson) => lesson.language,
      sortOrderOf: (lesson) => lesson.sortOrder,
    );
    if (changes.isEmpty) return 0;
    try {
      await _service!.updateLessonOrder(changes);
      await _logger?.logUpdate(
        'lessons',
        'Rearranged lesson order (${changes.length} lesson(s))',
      );
      _lessons = [
        for (final lesson in _lessons)
          changes.containsKey(lesson.id)
              ? lesson.copyWith(sortOrder: changes[lesson.id])
              : lesson,
      ];
      CurriculumKey.sort(
        _lessons,
        AdminFirestoreService.adminLessonCurriculumKey,
      );
      _notifySafely();
      return changes.length;
    } catch (e) {
      _error = adminErrorMessage(e);
      _notifySafely();
      return 0;
    }
  }

  /// Review fields for an edited lesson. Unchanged content keeps its review
  /// decision; changing reviewed content after approval sends the lesson
  /// back to the instructor queue.
  static AdminLesson reviewStateAfterEdit(
    AdminLesson? previous,
    AdminLesson edited,
  ) {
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
