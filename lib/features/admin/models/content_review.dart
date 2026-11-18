/// Instructor review state of a lesson or quiz. Content can be published
/// only after an instructor approves it.
class ContentReviewStatus {
  const ContentReviewStatus._();

  /// Uploaded or edited by the admin, not yet sent for review.
  static const draft = 'draft';

  /// Waiting for an instructor decision.
  static const pending = 'pending_review';

  /// Approved by an instructor; the admin may publish it.
  static const approved = 'approved';

  /// Sent back by an instructor with notes; must be revised and resubmitted.
  static const changesRequested = 'changes_requested';

  static const all = [draft, pending, approved, changesRequested];

  static String label(String status) => switch (status) {
    pending => 'Pending review',
    approved => 'Approved',
    changesRequested => 'Changes requested',
    _ => 'Not submitted',
  };

  /// Content stored before the review step existed have no status. Those
  /// already published keep working (treated as approved); the rest are
  /// drafts.
  static String resolve(Object? stored, {required bool isPublished}) {
    if (stored is String && all.contains(stored)) return stored;
    return isPublished ? approved : draft;
  }
}
