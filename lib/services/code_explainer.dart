/// Explains in plain language what a student's program does (its semantics),
/// shown after the code compiles: a short summary of the whole program plus
/// one sentence per meaningful line.
///
/// It is rule based, so it works offline, gives the same answer every time,
/// and never invents behaviour: lines it does not recognise are described
/// generically rather than guessed at. It covers the constructs taught in
/// CoSci's C++, Java, and JavaScript lessons: libraries, variables, input,
/// output, assignments, decisions, loops, functions, classes, and returns.
library;

/// What the program did, for the "What your code did" panel.
class CodeExplanation {
  const CodeExplanation({
    required this.summary,
    required this.steps,
    required this.outputNote,
  });

  /// Two or three sentences describing the whole program.
  final String summary;

  /// One entry per meaningful line, in source order.
  final List<ExplainedLine> steps;

  /// How the output relates to the program, e.g. "It printed 3 lines...".
  final String outputNote;
}

class ExplainedLine {
  const ExplainedLine({
    required this.line,
    required this.code,
    required this.meaning,
  });

  /// 1-based line number in the student's code.
  final int line;
  final String code;
  final String meaning;
}

class CodeExplainer {
  const CodeExplainer._();

  /// Explains [source] written in [language] ('C++', 'Java', or
  /// 'JavaScript'). [output] is what the program printed, if it ran.
  static CodeExplanation explain({
    required String language,
    required String source,
    String output = '',
    String stdin = '',
  }) {
    final lang = _Lang.of(language);
    final facts = _Facts();
    final steps = <ExplainedLine>[];
    final lines = _stripBlockComments(source).split('\n');
    for (final (index, raw) in lines.indexed) {
      final code = _stripLineComment(raw).trim();
      if (code.isEmpty || RegExp(r'^[{}\s;]*$').hasMatch(code)) continue;
      final meaning = _explainLine(code, lang, facts);
      if (meaning == null) continue;
      steps.add(ExplainedLine(line: index + 1, code: code, meaning: meaning));
    }
    return CodeExplanation(
      summary: _summary(lang, facts),
      steps: steps,
      outputNote: _outputNote(output, stdin, facts),
    );
  }

  // ── Line rules ──────────────────────────────────────────────────────────

  static String? _explainLine(String code, _Lang lang, _Facts facts) {
    // Closing brace followed by else / else if, e.g. "} else {".
    var line = code.replaceFirst(RegExp(r'^\}\s*'), '');
    line = line.replaceFirst(RegExp(r'\s*\{$'), '').trim();
    if (line.isEmpty) return null;

    for (final rule in _rules) {
      final result = rule(line, lang, facts);
      if (result != null) return result;
    }
    return 'Runs the statement `${_short(line)}`.';
  }

  static final List<String? Function(String, _Lang, _Facts)> _rules = [
    _include,
    _usingNamespace,
    _importOrRequire,
    _mainFunction,
    _classDeclaration,
    _elseIf,
    _else,
    _ifStatement,
    _forEach,
    _forLoop,
    _whileLoop,
    _doLoop,
    _switch,
    _case,
    _breakContinue,
    _returnStatement,
    _functionDeclaration,
    _scannerSetup,
    _input,
    _output,
    _declaration,
    _increment,
    _compoundAssignment,
    _assignment,
    _call,
  ];

  static String? _include(String line, _Lang lang, _Facts facts) {
    final m = RegExp(r'^#include\s*[<"]([^>"]+)[>"]').firstMatch(line);
    if (m == null) return null;
    final lib = m.group(1)!;
    final purpose = _libraryPurpose[lib];
    return 'Loads the <$lib> library'
        '${purpose == null ? '' : ' so the program can use $purpose'}.';
  }

  static const _libraryPurpose = {
    'iostream': 'cin and cout for input and output',
    'string': 'the string type for text',
    'vector': 'vectors (resizable arrays)',
    'cmath': 'math functions such as sqrt and pow',
    'algorithm': 'ready-made algorithms such as sort and max',
    'iomanip': 'output formatting such as setprecision',
    'fstream': 'file input and output',
    'cstdlib': 'general utilities such as rand',
    'map': 'maps (key-value pairs)',
  };

  static String? _usingNamespace(String line, _Lang lang, _Facts facts) {
    if (!RegExp(r'^using\s+namespace\s+std\s*;').hasMatch(line)) return null;
    return 'Lets the code write cout, cin, and string without the std:: '
        'prefix.';
  }

  static String? _importOrRequire(String line, _Lang lang, _Facts facts) {
    final javaImport = RegExp(r'^import\s+([\w.]+)\s*;').firstMatch(line);
    if (javaImport != null) {
      final name = javaImport.group(1)!;
      if (name == 'java.util.Scanner') {
        return 'Imports Scanner so the program can read keyboard input.';
      }
      return 'Imports $name so the program can use it.';
    }
    final require = RegExp(
      r'''require\(\s*['"](?:node:)?(\w+)['"]\s*\)''',
    ).firstMatch(line);
    final esImport = RegExp(
      r'''^import\s.+from\s+['"](?:node:)?(\w+)['"]''',
    ).firstMatch(line);
    final module = (require ?? esImport)?.group(1);
    if (module == null) return null;
    if (line.contains('readFileSync')) {
      facts.inputs++;
      return 'Reads all of the program input at once so it can be split into '
          'values.';
    }
    return switch (module) {
      'readline' => 'Loads the readline module to read input line by line.',
      'fs' => 'Loads the fs (file system) module to read input or files.',
      _ => 'Loads the $module module so the program can use it.',
    };
  }

  static String? _mainFunction(String line, _Lang lang, _Facts facts) {
    if (RegExp(r'^int\s+main\s*\(').hasMatch(line) ||
        RegExp(r'static\s+void\s+main\s*\(').hasMatch(line)) {
      facts.hasMain = true;
      return 'Starts main, the function where the program begins running.';
    }
    return null;
  }

  static String? _classDeclaration(String line, _Lang lang, _Facts facts) {
    final m = RegExp(
      r'^(?:public\s+|final\s+|abstract\s+)*class\s+(\w+)(?:\s+extends\s+(\w+))?',
    ).firstMatch(line);
    if (m == null) return null;
    final name = m.group(1)!;
    facts.classes.add(name);
    final parent = m.group(2);
    if (lang == _Lang.java && name == 'Main' && parent == null) {
      return 'Defines the Main class that holds the program.';
    }
    return 'Defines a class named $name'
        '${parent == null ? '' : ' that inherits from $parent'}'
        ', a blueprint for objects.';
  }

  static String? _elseIf(String line, _Lang lang, _Facts facts) {
    final m = RegExp(r'^else\s+').firstMatch(line);
    if (m == null) return null;
    final parts = _headerParts(line.substring(m.end), 'if');
    if (parts == null) return null;
    facts.decisions++;
    return 'Otherwise, checks whether ${_describeCondition(parts.$1)}.';
  }

  static String? _else(String line, _Lang lang, _Facts facts) {
    if (line != 'else') return null;
    return 'Otherwise (when none of the conditions above were true), runs the '
        'block below.';
  }

  static String? _ifStatement(String line, _Lang lang, _Facts facts) {
    final parts = _headerParts(line, 'if');
    if (parts == null) return null;
    facts.decisions++;
    final rest = parts.$2;
    final condition = _describeCondition(parts.$1);
    if (rest.isNotEmpty) {
      final inner = _explainLine(rest, lang, facts);
      return 'If $condition: ${_lowerFirst(inner ?? rest)}';
    }
    return 'Checks whether $condition; the block below runs only if it is '
        'true.';
  }

  static String? _forEach(String line, _Lang lang, _Facts facts) {
    final cpp = RegExp(
      r'^for\s*\(\s*(?:const\s+)?[\w<>:]+\s*&?\s*(\w+)\s*:\s*(\w+)\s*\)',
    ).firstMatch(line);
    final js = RegExp(
      r'^for\s*\(\s*(?:const|let|var)\s+(\w+)\s+of\s+(\w+)\s*\)',
    ).firstMatch(line);
    final m = cpp ?? js;
    if (m == null) return null;
    facts.loops++;
    return 'Goes through each element of ${m.group(2)} one at a time, calling '
        'the current element ${m.group(1)}.';
  }

  static String? _forLoop(String line, _Lang lang, _Facts facts) {
    final header = _headerParts(line, 'for');
    if (header == null) return null;
    final parts = _splitTopLevel(header.$1, ';');
    if (parts.length != 3) return null;
    facts.loops++;
    final init = parts[0].trim();
    final cond = parts[1].trim();
    final update = parts[2].trim();
    final initMatch = RegExp(
      r'^(?:(?:int|long|let|var|auto|size_t)\s+)?(\w+)\s*=\s*(.+)$',
    ).firstMatch(init);
    final buffer = StringBuffer('Repeats the block below');
    if (initMatch != null) {
      buffer.write(
        ': starts with ${initMatch.group(1)} = ${initMatch.group(2)!.trim()}',
      );
    }
    if (cond.isNotEmpty) {
      buffer.write(', keeps going while ${_describeCondition(cond)}');
    }
    if (update.isNotEmpty) {
      buffer.write(', and after each pass ${_describeUpdate(update)}');
    }
    final count = _iterationCount(initMatch, cond, update);
    if (count != null) {
      buffer.write(' (${count == 1 ? '1 time' : '$count times'} in total)');
    }
    buffer.write('.');
    return buffer.toString();
  }

  static String? _whileLoop(String line, _Lang lang, _Facts facts) {
    final parts = _headerParts(line, 'while');
    if (parts == null) return null;
    final condition = parts.$1.trim();
    if (parts.$2 == ';') {
      return 'Ends the do-while loop: goes back to the top while '
          '${_describeCondition(condition)}.';
    }
    facts.loops++;
    if (condition == 'true' || condition == '1') {
      return 'Repeats the block below forever, until a break or return '
          'stops it.';
    }
    return 'Repeats the block below as long as '
        '${_describeCondition(condition)}.';
  }

  static String? _doLoop(String line, _Lang lang, _Facts facts) {
    if (line != 'do') return null;
    facts.loops++;
    return 'Starts a do-while loop: the block below runs at least once, then '
        'repeats while the condition at its end is true.';
  }

  static String? _switch(String line, _Lang lang, _Facts facts) {
    final parts = _headerParts(line, 'switch');
    if (parts == null) return null;
    facts.decisions++;
    return 'Picks which case to run based on the value of ${parts.$1.trim()}.';
  }

  static String? _case(String line, _Lang lang, _Facts facts) {
    final m = RegExp(r'^case\s+(.+?)\s*:(.*)$').firstMatch(line);
    if (m != null) {
      return 'Runs from here when the value is ${m.group(1)}.';
    }
    if (RegExp(r'^default\s*:').hasMatch(line)) {
      return 'Runs from here when no case matched.';
    }
    return null;
  }

  static String? _breakContinue(String line, _Lang lang, _Facts facts) {
    if (line == 'break;') {
      return 'Leaves the current loop or switch immediately.';
    }
    if (line == 'continue;') {
      return 'Skips the rest of this pass and moves on to the next one.';
    }
    return null;
  }

  static String? _returnStatement(String line, _Lang lang, _Facts facts) {
    final m = RegExp(r'^return\b\s*(.*?);?$').firstMatch(line);
    if (m == null) return null;
    final value = m.group(1)!.trim();
    if (value.isEmpty) return 'Leaves the function here.';
    if (value == '0' && facts.hasMain) {
      return 'Ends main and reports that the program finished successfully.';
    }
    return 'Sends ${_describeExpression(value)} back to the code that called '
        'this function.';
  }

  static String? _functionDeclaration(String line, _Lang lang, _Facts facts) {
    final js = RegExp(
      r'^(?:async\s+)?function\s+(\w+)\s*\((.*)\)',
    ).firstMatch(line);
    final arrow = RegExp(
      r'^(?:const|let|var)\s+(\w+)\s*=\s*(?:async\s+)?\((.*)\)\s*=>',
    ).firstMatch(line);
    final typed = RegExp(
      r'^(?:(?:public|private|protected|static|final|inline)\s+)*'
      r'([\w<>\[\]:]+)\s+(\w+)\s*\(([^;]*)\)\s*$',
    ).firstMatch(line);
    String name;
    String params;
    String? returns;
    if (js != null || arrow != null) {
      final m = (js ?? arrow)!;
      name = m.group(1)!;
      params = m.group(2)!;
    } else if (typed != null) {
      final type = typed.group(1)!;
      if (_keywords.contains(type) || _keywords.contains(typed.group(2))) {
        return null;
      }
      name = typed.group(2)!;
      params = typed.group(3)!;
      final kind = _typeName(type);
      returns = type == 'void'
          ? null
          : kind.isEmpty
          ? 'a value'
          : '${RegExp('^[aeiou]').hasMatch(kind) ? 'an' : 'a'} $kind value';
    } else {
      return null;
    }
    facts.functions.add(name);
    final paramNames = [
      for (final p in _splitTopLevel(params, ','))
        if (p.trim().isNotEmpty)
          RegExp(r'(\w+)\s*(?:=.*)?$').firstMatch(p.trim())?.group(1) ??
              p.trim(),
    ];
    final takes = paramNames.isEmpty
        ? 'takes no inputs'
        : 'takes ${_joinAnd(paramNames)}';
    return 'Defines a function named $name that $takes'
        '${returns == null ? '' : ' and gives back $returns'}.';
  }

  static String? _scannerSetup(String line, _Lang lang, _Facts facts) {
    if (!RegExp(r'new\s+Scanner\s*\(\s*System\.in\s*\)').hasMatch(line)) {
      return null;
    }
    return 'Creates a Scanner that reads what the user types (the program '
        'input).';
  }

  static String? _input(String line, _Lang lang, _Facts facts) {
    if (RegExp(r'^(?:std::)?cin\s*>>').hasMatch(line)) {
      final targets = _splitTopLevel(
        line
            .replaceFirst(RegExp(r'^(?:std::)?cin\s*>>'), '')
            .replaceAll(';', ''),
        '>>',
      ).map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
      facts.inputs += targets.length;
      facts.inputTargets.addAll(targets);
      return 'Reads ${targets.length == 1 ? 'a value' : '${targets.length} values'}'
          ' from the input into ${_joinAnd(targets)}.';
    }
    final getline = RegExp(
      r'getline\s*\(\s*(?:std::)?cin\s*,\s*(\w+)',
    ).firstMatch(line);
    if (getline != null) {
      facts.inputs++;
      facts.inputTargets.add(getline.group(1)!);
      return 'Reads a whole line of input into ${getline.group(1)}.';
    }
    final scanner = RegExp(
      r'^(?:[\w<>\[\]]+\s+)?(\w+)\s*=\s*\w+\.(nextInt|nextDouble|nextLine|next|nextLong|nextBoolean|nextFloat)\s*\(',
    ).firstMatch(line);
    if (scanner != null) {
      facts.inputs++;
      facts.inputTargets.add(scanner.group(1)!);
      final kind = switch (scanner.group(2)) {
        'nextInt' || 'nextLong' => 'a whole number',
        'nextDouble' || 'nextFloat' => 'a decimal number',
        'nextLine' => 'a whole line of text',
        'nextBoolean' => 'true or false',
        _ => 'a word',
      };
      return 'Reads $kind from the input and stores it in '
          '${scanner.group(1)}.';
    }
    return null;
  }

  static String? _output(String line, _Lang lang, _Facts facts) {
    if (RegExp(r'^(?:std::)?cout\s*<<').hasMatch(line)) {
      final parts = _splitTopLevel(
        line
            .replaceFirst(RegExp(r'^(?:std::)?cout\s*<<'), '')
            .replaceFirst(RegExp(r';\s*$'), ''),
        '<<',
      ).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
      final newline = parts.any(
        (p) => p == 'endl' || p == 'std::endl' || p.contains(r'\n'),
      );
      final shown = parts
          .where(
            (p) =>
                p != 'endl' && p != 'std::endl' && p != r'"\n"' && p != r"'\n'",
          )
          .toList();
      facts.prints++;
      return 'Prints ${_describeOutputParts(shown)}'
          '${newline ? ', then moves to a new line' : ''}.';
    }
    final java = RegExp(
      r'^System\.out\.(println|print|printf)\s*\((.*)\)\s*;$',
    ).firstMatch(line);
    if (java != null) {
      facts.prints++;
      final args = java.group(2)!.trim();
      if (args.isEmpty) return 'Prints an empty line.';
      final what = java.group(1) == 'printf'
          ? 'formatted text using ${_short(args)}'
          : _describeOutputParts(
              _splitTopLevel(args, '+').map((p) => p.trim()).toList(),
            );
      return 'Prints $what${java.group(1) == 'println' ? ', then moves to a new line' : ''}.';
    }
    final js = RegExp(
      r'^console\.(log|error|info)\s*\((.*)\)\s*;?$',
    ).firstMatch(line);
    if (js != null) {
      facts.prints++;
      final args = js.group(2)!.trim();
      if (args.isEmpty) return 'Prints an empty line.';
      final parts = _splitTopLevel(args, ',').map((p) => p.trim()).toList();
      final pieces = parts.length > 1
          ? parts
          : _splitTopLevel(args, '+').map((p) => p.trim()).toList();
      return 'Prints ${_describeOutputParts(pieces)} on its own line.';
    }
    final printf = RegExp(r'^printf\s*\((.*)\)\s*;$').firstMatch(line);
    if (printf != null) {
      facts.prints++;
      return 'Prints formatted text using ${_short(printf.group(1)!)}.';
    }
    return null;
  }

  static String? _declaration(String line, _Lang lang, _Facts facts) {
    final m = RegExp(
      r'^(?:const\s+|final\s+|static\s+|public\s+|private\s+|protected\s+)*'
      r'(let|var|const|int|long|short|double|float|char|bool|boolean|string|String|auto|unsigned|'
      r'(?:std::)?vector<[^>]+>|(?:std::)?string|int\[\]|double\[\]|String\[\]|char\[\]|boolean\[\]|[A-Z]\w*(?:<[^>]*>)?)'
      r'\s+(.+?);?$',
    ).firstMatch(line);
    if (m == null) return null;
    var type = m.group(1)!;
    if (line.startsWith('const ') && type != 'const') type = 'const $type';
    final rest = m.group(2)!;
    if (rest.contains('(') && !rest.contains('=') && !type.contains('vector')) {
      return null; // A function prototype or call, not a variable.
    }
    final declarators = _splitTopLevel(rest, ',');
    final described = <String>[];
    for (final d in declarators) {
      final dm = RegExp(
        r'^(\w+)\s*(\[[^\]]*\])?\s*(?:=\s*(.+))?$',
      ).firstMatch(d.trim());
      if (dm == null) return null;
      final name = dm.group(1)!;
      final arraySize = dm.group(2);
      final value = dm.group(3)?.trim();
      facts.variables.add(name);
      if (arraySize != null) {
        final size = arraySize.substring(1, arraySize.length - 1).trim();
        described.add(
          'an array $name${size.isEmpty ? '' : ' that holds $size values'}'
          '${value == null ? '' : ' filled with ${_describeExpression(value)}'}',
        );
      } else if (value == null) {
        described.add(name);
      } else {
        described.add('$name set to ${_describeExpression(value)}');
      }
    }
    final kind = _typeName(type);
    final isConst =
        type.startsWith('const') || RegExp(r'\bfinal\s').hasMatch(line);
    final count = declarators.length;
    final words = [
      if (count == 1) 'a' else '$count',
      if (kind.isNotEmpty) kind,
      isConst
          ? (count == 1 ? 'constant' : 'constants')
          : (count == 1 ? 'variable' : 'variables'),
    ];
    final article = words.first == 'a' && RegExp('^[aeiou]').hasMatch(words[1])
        ? 'an'
        : words.first;
    return 'Creates $article ${words.skip(1).join(' ')}: '
        '${_joinAnd(described)}.';
  }

  static String? _increment(String line, _Lang lang, _Facts facts) {
    final m = RegExp(
      r'^(?:(\+\+|--)(\w+)|(\w+)(\+\+|--))\s*;?$',
    ).firstMatch(line);
    if (m == null) return null;
    final name = m.group(2) ?? m.group(3)!;
    final op = m.group(1) ?? m.group(4)!;
    return '${op == '++' ? 'Increases' : 'Decreases'} $name by 1.';
  }

  static String? _compoundAssignment(String line, _Lang lang, _Facts facts) {
    final m = RegExp(
      r'^([\w.\[\]]+)\s*([+\-*/%])=\s*(.+?);?$',
    ).firstMatch(line);
    if (m == null) return null;
    final target = m.group(1)!;
    final value = _describeExpression(m.group(3)!.trim());
    return switch (m.group(2)) {
      '+' => 'Adds $value to $target.',
      '-' => 'Subtracts $value from $target.',
      '*' => 'Multiplies $target by $value.',
      '/' => 'Divides $target by $value.',
      _ => 'Sets $target to the remainder of $target divided by $value.',
    };
  }

  static String? _assignment(String line, _Lang lang, _Facts facts) {
    final m = RegExp(r'^([\w.\[\]]+)\s*=(?!=)\s*(.+?);?$').firstMatch(line);
    if (m == null) return null;
    return 'Changes ${m.group(1)} to ${_describeExpression(m.group(2)!.trim())}.';
  }

  static String? _call(String line, _Lang lang, _Facts facts) {
    final m = RegExp(r'^([\w.]+)\s*\((.*)\)\s*;?$').firstMatch(line);
    if (m == null) return null;
    final name = m.group(1)!;
    final args = m.group(2)!.trim();
    if (name.endsWith('.close')) return 'Closes ${name.split('.').first}.';
    if (name.endsWith('.push_back') ||
        name.endsWith('.push') ||
        name.endsWith('.add')) {
      return 'Adds ${_describeExpression(args)} to the end of ${name.split('.').first}.';
    }
    if (name == 'sort' || name == 'std::sort' || name.endsWith('.sort')) {
      return 'Sorts ${args.isEmpty ? name.split('.').first : _short(args)} into order.';
    }
    return 'Calls $name${args.isEmpty ? '' : ' with ${_short(args)}'}.';
  }

  // ── Describing expressions ─────────────────────────────────────────────

  static String _describeCondition(String condition) {
    var text = condition.trim();
    const replacements = [
      ('===', ' is equal to '),
      ('!==', ' is not equal to '),
      ('==', ' is equal to '),
      ('!=', ' is not equal to '),
      ('>=', ' is at least '),
      ('<=', ' is at most '),
      ('&&', ' and '),
      ('||', ' or '),
    ];
    for (final (from, to) in replacements) {
      text = text.replaceAll(from, to);
    }
    text = text
        .replaceAllMapped(
          RegExp(r'(?<![<>])\s*>\s*(?![>=])'),
          (_) => ' is greater than ',
        )
        .replaceAllMapped(
          RegExp(r'(?<![<>])\s*<\s*(?![<=])'),
          (_) => ' is less than ',
        )
        .replaceAllMapped(
          RegExp(r'(\w+)\s*%\s*(\w+)'),
          (m) => 'the remainder of ${m[1]} ÷ ${m[2]}',
        )
        .replaceAllMapped(RegExp(r'!\s*(\w+)'), (m) => 'not ${m[1]}');
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _describeUpdate(String update) {
    final m = RegExp(r'^(?:(\+\+|--)(\w+)|(\w+)(\+\+|--))$').firstMatch(update);
    if (m != null) {
      final name = m.group(2) ?? m.group(3)!;
      final op = m.group(1) ?? m.group(4)!;
      return '$name ${op == '++' ? 'goes up' : 'goes down'} by 1';
    }
    final c = RegExp(r'^(\w+)\s*([+\-*/])=\s*(.+)$').firstMatch(update);
    if (c != null) {
      return switch (c.group(2)) {
        '+' => '${c.group(1)} goes up by ${c.group(3)}',
        '-' => '${c.group(1)} goes down by ${c.group(3)}',
        '*' => '${c.group(1)} is multiplied by ${c.group(3)}',
        _ => '${c.group(1)} is divided by ${c.group(3)}',
      };
    }
    return 'runs `${_short(update)}`';
  }

  /// Number of passes for simple counting loops such as
  /// `for (int i = 0; i < 5; i++)`, or null when it cannot be known.
  static int? _iterationCount(RegExpMatch? init, String cond, String update) {
    if (init == null) return null;
    final start = int.tryParse(init.group(2)!.trim());
    final variable = init.group(1)!;
    final c = RegExp(
      '^$variable\\s*(<=|<|>=|>)\\s*(-?\\d+)\$',
    ).firstMatch(cond);
    if (start == null || c == null) return null;
    final end = int.parse(c.group(2)!);
    final up = RegExp('^(\\+\\+$variable|$variable\\+\\+)\$').hasMatch(update);
    final down = RegExp('^(--$variable|$variable--)\$').hasMatch(update);
    final count = switch (c.group(1)) {
      '<' when up => end - start,
      '<=' when up => end - start + 1,
      '>' when down => start - end,
      '>=' when down => start - end + 1,
      _ => null,
    };
    return count == null || count < 0 ? null : count;
  }

  static String _describeExpression(String expr) {
    final e = expr.trim();
    if (RegExp(r'^-?\d+(\.\d+)?[fFlL]?$').hasMatch(e)) return e;
    if (RegExp(r'^"(.*)"$').hasMatch(e) || RegExp(r"^'(.*)'$").hasMatch(e)) {
      return 'the text $e';
    }
    if (e == 'true' || e == 'false') return e;
    if (e.startsWith('{') || e.startsWith('[')) {
      return 'the values ${_short(e)}';
    }
    if (RegExp(r'^new\s+\w+\[').hasMatch(e)) {
      return 'a new array (${_short(e)})';
    }
    if (RegExp(r'^new\s+(\w+)').hasMatch(e)) {
      return 'a new ${RegExp(r'^new\s+(\w+)').firstMatch(e)!.group(1)} object';
    }
    if (RegExp(r'^\w+$').hasMatch(e)) return 'the value of $e';
    return 'the result of ${_short(e)}';
  }

  static String _describeOutputParts(List<String> parts) {
    if (parts.isEmpty) return 'nothing visible';
    final described = [
      for (final p in parts)
        if (RegExp(r'^"(.*)"$').hasMatch(p))
          'the text ${p.replaceAll(r'\n', '')}'
        else if (RegExp(r'^`.*`$').hasMatch(p))
          'the text ${_short(p)} with values filled in'
        else if (RegExp(r'^\w+$').hasMatch(p))
          'the value of $p'
        else
          'the result of ${_short(p)}',
    ];
    return _joinAnd(described);
  }

  static String _typeName(String type) {
    final t = type.replaceFirst(RegExp(r'^const\s+'), '');
    if (t.contains('vector')) return 'vector (list)';
    if (t.endsWith('[]')) {
      return '${_typeName(t.substring(0, t.length - 2))} array';
    }
    return switch (t) {
      'int' || 'long' || 'short' || 'unsigned' => 'whole-number',
      'double' || 'float' => 'decimal-number',
      'char' => 'single-character',
      'bool' || 'boolean' => 'true/false',
      'string' || 'String' || 'std::string' => 'text',
      'let' || 'var' || 'const' || 'auto' => '',
      _ => t,
    };
  }

  // ── Summary ─────────────────────────────────────────────────────────────

  static String _summary(_Lang lang, _Facts facts) {
    final parts = <String>[];
    if (facts.variables.isNotEmpty) {
      final names = facts.variables.take(5).toList();
      parts.add(
        'creates ${facts.variables.length} '
        '${facts.variables.length == 1 ? 'variable' : 'variables'} '
        '(${names.join(', ')}${facts.variables.length > 5 ? ', ...' : ''})',
      );
    }
    if (facts.inputs > 0) {
      parts.add(
        'reads ${facts.inputs == 1 ? 'one value' : '${facts.inputs} values'} '
        'from the input',
      );
    }
    if (facts.decisions > 0) {
      parts.add(
        'makes ${facts.decisions == 1 ? 'one decision' : '${facts.decisions} decisions'} '
        'with if/switch',
      );
    }
    if (facts.loops > 0) {
      parts.add(
        'repeats work with ${facts.loops == 1 ? 'one loop' : '${facts.loops} loops'}',
      );
    }
    if (facts.functions.isNotEmpty) {
      parts.add(
        'defines ${facts.functions.length == 1 ? 'the function' : 'the functions'} '
        '${_joinAnd(facts.functions.toList())}',
      );
    }
    final userClasses = facts.classes.where((c) => c != 'Main').toList();
    if (userClasses.isNotEmpty) {
      parts.add(
        'defines the class${userClasses.length == 1 ? '' : 'es'} ${_joinAnd(userClasses)}',
      );
    }
    if (facts.prints > 0) {
      parts.add(
        'prints results ${facts.prints == 1 ? 'once' : 'in ${facts.prints} places'}',
      );
    }
    if (parts.isEmpty) {
      return 'This ${lang.label} program has no statements that produce visible '
          'behaviour yet.';
    }
    return 'This ${lang.label} program ${_joinAnd(parts)}.';
  }

  static String _outputNote(String output, String stdin, _Facts facts) {
    final lines = output.trimRight().isEmpty
        ? const <String>[]
        : output.trimRight().split('\n');
    final buffer = StringBuffer();
    if (facts.inputs > 0) {
      buffer.write(
        stdin.trim().isEmpty
            ? 'The program expected input, but none was given, so the values '
                  'it read may be empty or zero. '
            : 'It read its values from the provided input. ',
      );
    }
    if (lines.isEmpty) {
      buffer.write(
        facts.prints == 0
            ? 'It printed nothing because it has no output statement.'
            : 'It printed nothing: its print statements were never reached '
                  '(check the conditions and loops above).',
      );
    } else {
      buffer.write(
        'It printed ${lines.length == 1 ? '1 line' : '${lines.length} lines'}'
        ', starting with "${_short(lines.first.trim(), 60)}".',
      );
    }
    return buffer.toString();
  }

  // ── Text helpers ────────────────────────────────────────────────────────

  static const _keywords = {
    'if',
    'for',
    'while',
    'switch',
    'return',
    'else',
    'do',
    'new',
    'catch',
    'case',
    'sizeof',
    'delete',
    'throw',
  };

  static String _stripBlockComments(String source) => source.replaceAllMapped(
    RegExp(r'/\*[\s\S]*?\*/'),
    // Keep line breaks so line numbers stay correct.
    (m) => '\n' * '\n'.allMatches(m[0]!).length,
  );

  static String _stripLineComment(String line) {
    var inString = '';
    for (var i = 0; i < line.length - 1; i++) {
      final c = line[i];
      if (inString.isNotEmpty) {
        if (c == r'\') {
          i++;
        } else if (c == inString) {
          inString = '';
        }
      } else if (c == '"' || c == "'" || c == '`') {
        inString = c;
      } else if (c == '/' && line[i + 1] == '/') {
        return line.substring(0, i);
      }
    }
    return line;
  }

  /// For lines such as `if (a > b) x = 1;`: when [line] starts with
  /// [keyword] followed by a parenthesised group, returns the text inside the
  /// group and the text after it. Handles nested parentheses and strings.
  static (String, String)? _headerParts(String line, String keyword) {
    final m = RegExp('^$keyword\\s*\\(').firstMatch(line);
    if (m == null) return null;
    var depth = 0;
    var inString = '';
    for (var i = m.end - 1; i < line.length; i++) {
      final c = line[i];
      if (inString.isNotEmpty) {
        if (c == r'\') {
          i++;
        } else if (c == inString) {
          inString = '';
        }
        continue;
      }
      if (c == '"' || c == "'" || c == '`') {
        inString = c;
      } else if (c == '(') {
        depth++;
      } else if (c == ')') {
        depth--;
        if (depth == 0) {
          return (line.substring(m.end, i), line.substring(i + 1).trim());
        }
      }
    }
    return null;
  }

  /// Splits [text] on [separator] outside quotes, brackets, and parentheses.
  static List<String> _splitTopLevel(String text, String separator) {
    final parts = <String>[];
    var depth = 0;
    var inString = '';
    var start = 0;
    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (inString.isNotEmpty) {
        if (c == r'\') {
          i++;
        } else if (c == inString) {
          inString = '';
        }
        continue;
      }
      if (c == '"' || c == "'" || c == '`') {
        inString = c;
      } else if ('([{'.contains(c)) {
        depth++;
      } else if (')]}'.contains(c)) {
        depth--;
      } else if (depth == 0 && text.startsWith(separator, i)) {
        parts.add(text.substring(start, i));
        start = i + separator.length;
        i += separator.length - 1;
      }
    }
    parts.add(text.substring(start));
    return parts;
  }

  static String _joinAnd(List<String> items) {
    if (items.isEmpty) return '';
    if (items.length == 1) return items.first;
    return '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}';
  }

  static String _short(String text, [int max = 48]) {
    final t = text.trim();
    return t.length <= max ? t : '${t.substring(0, max - 1)}…';
  }

  static String _lowerFirst(String text) =>
      text.isEmpty ? text : text[0].toLowerCase() + text.substring(1);
}

enum _Lang {
  cpp('C++'),
  java('Java'),
  javascript('JavaScript');

  const _Lang(this.label);
  final String label;

  static _Lang of(String language) {
    final l = language.toLowerCase();
    if (l.contains('java') && !l.contains('script')) return _Lang.java;
    if (l.contains('script') || l == 'js') return _Lang.javascript;
    return _Lang.cpp;
  }
}

/// What the explainer learned about the program while reading it.
class _Facts {
  final variables = <String>{};
  final functions = <String>{};
  final classes = <String>{};
  final inputTargets = <String>[];
  int inputs = 0;
  int prints = 0;
  int loops = 0;
  int decisions = 0;
  bool hasMain = false;
}
