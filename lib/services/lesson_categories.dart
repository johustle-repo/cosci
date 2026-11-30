/// Groups lessons into categories, each with its own subtopics, so the
/// lesson list reads like a course outline instead of one long list.
///
/// A lesson's category comes from, in order:
///   1. its `category` field, set by the admin in the lesson editor;
///   2. its `unitTitle`, saved when the lesson was generated from a syllabus
///      unit;
///   3. a standard programming category matched from its topic or title,
///      so lessons uploaded before categories existed are still grouped;
///   4. [LessonCategories.fallback].
///
/// Its subtopic is its `topic`, or its title when no topic is set.
///
/// Grouping never changes the learning-path order: categories appear in the
/// order of their first lesson, and lessons keep their order inside each
/// category and subtopic.
class LessonCategories {
  const LessonCategories._();

  static const fallback = 'General Topics';

  /// Standard categories, checked in this order. The first category with a
  /// keyword found in the lesson's topic (or, failing that, its title) wins.
  static const standard = <(String, List<String>)>[
    (
      'Object-Oriented Programming',
      [
        'object-oriented',
        'object oriented',
        'oop',
        'class',
        'classes',
        'object',
        'objects',
        'inheritance',
        'polymorphism',
        'encapsulation',
        'abstraction',
        'constructor',
        'constructors',
        'interface',
        'interfaces',
      ],
    ),
    (
      'Pointers and Memory',
      [
        'pointer',
        'pointers',
        'memory',
        'dynamic allocation',
        'new and delete',
        'references',
      ],
    ),
    (
      'Error Handling and Debugging',
      [
        'exception',
        'exceptions',
        'error handling',
        'try',
        'catch',
        'debugging',
        'debug',
        'errors',
      ],
    ),
    (
      'Data Structures and Algorithms',
      [
        'sorting',
        'sort',
        'searching',
        'search',
        'stack',
        'stacks',
        'queue',
        'queues',
        'linked list',
        'linked lists',
        'tree',
        'trees',
        'algorithm',
        'algorithms',
        'recursion',
        'recursive',
      ],
    ),
    (
      'Arrays and Strings',
      [
        'array',
        'arrays',
        'string',
        'strings',
        'vector',
        'vectors',
        'list',
        'lists',
        'matrix',
        '2d array',
        'collections',
      ],
    ),
    (
      'Functions',
      [
        'function',
        'functions',
        'method',
        'methods',
        'parameter',
        'parameters',
        'argument',
        'arguments',
        'return value',
        'scope',
        'arrow function',
        'callback',
        'callbacks',
      ],
    ),
    (
      'Loops',
      [
        'loop',
        'loops',
        'looping',
        'iteration',
        'iterations',
        'repetition',
        'for loop',
        'while loop',
        'do-while',
        'do while',
        'nested loops',
      ],
    ),
    (
      'Control Structures',
      [
        'if',
        'if-else',
        'else',
        'switch',
        'conditional',
        'conditionals',
        'condition',
        'conditions',
        'decision',
        'decisions',
        'selection',
        'control structure',
        'control structures',
        'control flow',
        'boolean',
        'logical operators',
        'relational operators',
      ],
    ),
    (
      'Variables, Data Types and Operators',
      [
        'variable',
        'variables',
        'data type',
        'data types',
        'constant',
        'constants',
        'operator',
        'operators',
        'expression',
        'expressions',
        'arithmetic',
        'type casting',
        'type conversion',
        'input',
        'output',
        'input and output',
        'cin',
        'cout',
        'scanner',
        'console',
      ],
    ),
    (
      'Introduction to Programming',
      [
        'introduction',
        'intro',
        'basics',
        'fundamentals',
        'hello world',
        'getting started',
        'program structure',
        'syntax',
        'overview',
        'history',
        'pseudocode',
        'flowchart',
        'flowcharts',
        'comments',
      ],
    ),
  ];

  /// The category a lesson belongs to. See the class comment for the order.
  static String categoryOf({
    String category = '',
    String unitTitle = '',
    String topic = '',
    String title = '',
  }) {
    final explicit = category.trim();
    if (explicit.isNotEmpty) return explicit;
    final unit = unitTitle.trim();
    if (unit.isNotEmpty) return unit;
    return inferCategory(topic) ?? inferCategory(title) ?? fallback;
  }

  /// The subtopic a lesson covers inside its category.
  static String subtopicOf({String topic = '', String title = ''}) {
    final value = topic.trim();
    if (value.isNotEmpty) return value;
    final name = title.trim();
    return name.isEmpty ? 'Lesson' : name;
  }

  /// The standard category whose keywords appear in [text], or null.
  static String? inferCategory(String text) {
    final normalized = ' ${_normalize(text)} ';
    if (normalized.trim().isEmpty) return null;
    for (final (name, keywords) in standard) {
      for (final keyword in keywords) {
        if (normalized.contains(' ${_normalize(keyword)} ')) return name;
      }
    }
    return null;
  }

  /// Splits [items] (already in learning-path order) into categories and
  /// subtopics, keeping that order.
  static List<CategoryGroup<T>> group<T>(
    List<T> items, {
    required String Function(T item) categoryOf,
    required String Function(T item) subtopicOf,
  }) {
    final groups = <String, _GroupBuilder<T>>{};
    for (final item in items) {
      final category = categoryOf(item);
      final key = _normalize(category);
      final builder = groups.putIfAbsent(key, () => _GroupBuilder(category));
      final subtopic = subtopicOf(item);
      builder.subtopics
          .putIfAbsent(_normalize(subtopic), () => _SubtopicBuilder(subtopic))
          .items
          .add(item);
    }
    return [
      for (final builder in groups.values)
        CategoryGroup(
          name: builder.name,
          subtopics: [
            for (final sub in builder.subtopics.values)
              SubtopicGroup(
                name: sub.name,
                items: List.unmodifiable(sub.items),
              ),
          ],
        ),
    ];
  }

  /// Lower case, with punctuation (other than '-' inside words) turned into
  /// single spaces, for case- and spacing-insensitive matching.
  static String _normalize(String text) => text
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9+#\-]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// One category and its subtopics.
class CategoryGroup<T> {
  const CategoryGroup({required this.name, required this.subtopics});

  final String name;
  final List<SubtopicGroup<T>> subtopics;

  /// Every item in the category, in order.
  List<T> get items => [for (final sub in subtopics) ...sub.items];
}

/// One subtopic and the items that cover it.
class SubtopicGroup<T> {
  const SubtopicGroup({required this.name, required this.items});

  final String name;
  final List<T> items;
}

class _GroupBuilder<T> {
  _GroupBuilder(this.name);

  final String name;
  final subtopics = <String, _SubtopicBuilder<T>>{};
}

class _SubtopicBuilder<T> {
  _SubtopicBuilder(this.name);

  final String name;
  final items = <T>[];
}
