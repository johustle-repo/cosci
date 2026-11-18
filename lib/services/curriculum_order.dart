import 'package:pseudocode_apk/services/language_tracks.dart';

/// One deterministic ordering for learning content, shared by the student
/// app, the instructor panel, and the admin panel, so every screen shows the
/// same sequence that the unlock policy uses.
///
/// Order: language track (C++, Java, JavaScript, others), then `sortOrder`
/// (the syllabus position), then difficulty (Easy, Medium, Hard), then the
/// time the item was created, then title, then id. The trailing keys only
/// matter for ties, e.g. two syllabi that both produced a "unit 1" lesson,
/// which previously came back in an arbitrary order.
class CurriculumKey implements Comparable<CurriculumKey> {
  const CurriculumKey({
    required this.language,
    required this.sortOrder,
    this.difficulty = '',
    this.createdAt,
    this.title = '',
    this.id = '',
  });

  final String language;
  final int sortOrder;
  final String difficulty;
  final DateTime? createdAt;
  final String title;
  final String id;

  static int trackRank(String language) {
    final track = LanguageTracks.normalize(language);
    final index = LanguageTracks.ordered.indexOf(track);
    return index == -1 ? LanguageTracks.ordered.length : index;
  }

  static int difficultyRank(String difficulty) =>
      switch (difficulty.trim().toLowerCase()) {
        'easy' || 'beginner' => 0,
        'medium' || 'intermediate' => 1,
        'hard' || 'advanced' => 2,
        _ => 3,
      };

  @override
  int compareTo(CurriculumKey other) {
    var result = trackRank(language).compareTo(trackRank(other.language));
    if (result != 0) return result;
    result = LanguageTracks.normalize(
      language,
    ).compareTo(LanguageTracks.normalize(other.language));
    if (result != 0) return result;
    result = sortOrder.compareTo(other.sortOrder);
    if (result != 0) return result;
    result = difficultyRank(
      difficulty,
    ).compareTo(difficultyRank(other.difficulty));
    if (result != 0) return result;
    final a = createdAt, b = other.createdAt;
    if (a != null && b != null) {
      result = a.compareTo(b);
      if (result != 0) return result;
    } else if (a != null || b != null) {
      return a == null ? 1 : -1;
    }
    result = title.toLowerCase().compareTo(other.title.toLowerCase());
    if (result != 0) return result;
    return id.compareTo(other.id);
  }

  /// Sorts [items] in place by their curriculum key.
  static void sort<T>(List<T> items, CurriculumKey Function(T item) keyOf) {
    final keyed = [for (final item in items) (item: item, key: keyOf(item))]
      ..sort((a, b) => a.key.compareTo(b.key));
    items
      ..clear()
      ..addAll(keyed.map((entry) => entry.item));
  }

  /// New `sortOrder` values (1, 2, 3, ... per language track) for [items],
  /// which must already be in the desired order. Only entries whose value
  /// changes are returned, keyed by [idOf].
  static Map<String, int> renumber<T>(
    List<T> items, {
    required String Function(T item) idOf,
    required String Function(T item) languageOf,
    required int Function(T item) sortOrderOf,
  }) {
    final counters = <String, int>{};
    final changes = <String, int>{};
    for (final item in items) {
      final track = LanguageTracks.normalize(languageOf(item));
      final next = (counters[track] ?? 0) + 1;
      counters[track] = next;
      if (sortOrderOf(item) != next) changes[idOf(item)] = next;
    }
    return changes;
  }
}
