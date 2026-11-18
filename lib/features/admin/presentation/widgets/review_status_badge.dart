import 'package:flutter/material.dart';
import 'package:pseudocode_apk/features/admin/models/content_review.dart';

/// Pill showing the instructor review state of a lesson or quiz. Hovering
/// shows who reviewed it and their notes.
class ReviewStatusBadge extends StatelessWidget {
  const ReviewStatusBadge({
    super.key,
    required this.status,
    this.reviewedBy = '',
    this.note = '',
  });

  final String status;
  final String reviewedBy;
  final String note;

  static ({Color bg, Color fg, IconData icon}) styleFor(String status) =>
      switch (status) {
        ContentReviewStatus.approved => (
          bg: const Color(0xFFDCFCE7),
          fg: const Color(0xFF166534),
          icon: Icons.verified_rounded,
        ),
        ContentReviewStatus.pending => (
          bg: const Color(0xFFE0F2FE),
          fg: const Color(0xFF075985),
          icon: Icons.hourglass_top_rounded,
        ),
        ContentReviewStatus.changesRequested => (
          bg: const Color(0xFFFEF3C7),
          fg: const Color(0xFF92400E),
          icon: Icons.assignment_return_rounded,
        ),
        _ => (
          bg: const Color(0xFFF1F5F9),
          fg: const Color(0xFF64748B),
          icon: Icons.edit_note_rounded,
        ),
      };

  @override
  Widget build(BuildContext context) {
    final style = styleFor(status);
    final details = [
      if (reviewedBy.isNotEmpty) 'Reviewed by $reviewedBy',
      if (note.trim().isNotEmpty) note.trim(),
    ].join('\n');
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: style.bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 12, color: style.fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              ContentReviewStatus.label(status),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: style.fg,
              ),
            ),
          ),
        ],
      ),
    );
    return details.isEmpty ? badge : Tooltip(message: details, child: badge);
  }
}
