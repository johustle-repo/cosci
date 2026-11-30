import 'package:flutter_test/flutter_test.dart';
import 'package:pseudocode_apk/services/code_explainer.dart';

const cppProgram = r'''
#include <iostream>
using namespace std;

// Sum the numbers 1..n and report even values.
int main() {
    int n;
    cin >> n;
    int sum = 0;
    for (int i = 1; i <= n; i++) {
        sum += i;
        if (i % 2 == 0) cout << i << " is even" << endl;
    }
    cout << "Sum: " << sum << endl;
    return 0;
}
''';

const javaProgram = r'''
import java.util.Scanner;

public class Main {
    static int square(int x) {
        return x * x;
    }

    public static void main(String[] args) {
        Scanner sc = new Scanner(System.in);
        String name = sc.nextLine();
        int[] scores = {90, 85, 77};
        int total = 0;
        for (int s : scores) {
            total += s;
        }
        if (total >= 250) {
            System.out.println("Great job, " + name);
        } else if (total > 200) {
            System.out.println("Good");
        } else {
            System.out.println("Keep practicing");
        }
        System.out.println(square(4));
    }
}
''';

const jsProgram = r'''
const input = require('fs').readFileSync(0, 'utf8').trim();
const words = input.split(' ');
let count = 0;
function shout(word) {
  return word.toUpperCase();
}
while (count < 3) {
  console.log(shout(words[0]), count);
  count++;
}
''';

String meaningOf(CodeExplanation e, String codeStart) =>
    e.steps.firstWhere((s) => s.code.startsWith(codeStart)).meaning;

void main() {
  group('C++', () {
    final e = CodeExplainer.explain(
      language: 'C++',
      source: cppProgram,
      output: '2 is even\n4 is even\nSum: 10',
      stdin: '4',
    );

    test('summarizes the program', () {
      expect(
        e.summary,
        'This C++ program creates 2 variables (n, sum), reads one value from '
        'the input, makes one decision with if/switch, repeats work with one '
        'loop and prints results in 2 places.',
      );
      expect(e.outputNote, contains('It printed 3 lines'));
      expect(e.outputNote, contains('"2 is even"'));
    });

    test('explains each line with its line number', () {
      expect(e.steps.first.line, 1);
      expect(meaningOf(e, '#include'), contains('cin and cout'));
      expect(meaningOf(e, 'int main'), contains('program begins running'));
      expect(meaningOf(e, 'cin'), 'Reads a value from the input into n.');
      expect(
        meaningOf(e, 'int sum'),
        'Creates a whole-number variable: sum set to 0.',
      );
      expect(
        meaningOf(e, 'for'),
        'Repeats the block below: starts with i = 1, keeps going while i is '
        'at most n, and after each pass i goes up by 1.',
      );
      expect(meaningOf(e, 'sum +='), 'Adds the value of i to sum.');
      expect(
        meaningOf(e, 'if'),
        startsWith(
          'If the remainder of i ÷ 2 is equal to 0: prints the value '
          'of i and the text " is even", then moves to a new line',
        ),
      );
      expect(meaningOf(e, 'return 0'), contains('finished successfully'));
    });

    test('ignores comments and braces', () {
      expect(e.steps.where((s) => s.code.startsWith('//')), isEmpty);
      expect(e.steps.where((s) => s.code == '}'), isEmpty);
    });

    test('counts simple loop passes', () {
      final loop = CodeExplainer.explain(
        language: 'C++',
        source: 'for (int i = 0; i < 5; i++) {}',
      );
      expect(loop.steps.single.meaning, endsWith('(5 times in total).'));
    });
  });

  group('Java', () {
    final e = CodeExplainer.explain(
      language: 'Java',
      source: javaProgram,
      output: 'Great job, Ana\n16',
      stdin: 'Ana',
    );

    test('explains input, arrays, loops, and branches', () {
      expect(meaningOf(e, 'import'), contains('keyboard input'));
      expect(meaningOf(e, 'public class Main'), contains('Main class'));
      expect(
        meaningOf(e, 'static int square'),
        'Defines a function named square that takes x and gives back a '
        'whole-number value.',
      );
      expect(meaningOf(e, 'return x * x'), contains('the result of x * x'));
      expect(meaningOf(e, 'Scanner'), contains('reads what the user types'));
      expect(
        meaningOf(e, 'String name'),
        'Reads a whole line of text from the input and stores it in name.',
      );
      expect(
        meaningOf(e, 'int[] scores'),
        'Creates a whole-number array variable: scores set to the values '
        '{90, 85, 77}.',
      );
      expect(meaningOf(e, 'for (int s'), contains('each element of scores'));
      expect(meaningOf(e, 'if'), contains('total is at least 250'));
      expect(
        meaningOf(e, '} else if'),
        contains(
          'Otherwise, checks whether '
          'total is greater than 200',
        ),
      );
      expect(meaningOf(e, '} else {'), startsWith('Otherwise (when none'));
      expect(
        meaningOf(e, 'System.out.println("Great'),
        'Prints the text "Great job, " and the value of name, then moves to '
        'a new line.',
      );
    });

    test('summary names the function', () {
      expect(e.summary, contains('defines the function square'));
      expect(e.summary, contains('reads one value from the input'));
    });
  });

  group('JavaScript', () {
    final e = CodeExplainer.explain(
      language: 'JavaScript',
      source: jsProgram,
      output: 'HI 0\nHI 1\nHI 2',
      stdin: 'hi there',
    );

    test('explains input, functions, while loops, and output', () {
      expect(meaningOf(e, 'const input'), contains('Reads all of the program'));
      expect(meaningOf(e, 'let count'), 'Creates a variable: count set to 0.');
      expect(
        meaningOf(e, 'function shout'),
        'Defines a function named shout that takes word.',
      );
      expect(
        meaningOf(e, 'while'),
        'Repeats the block below as long as '
        'count is less than 3.',
      );
      expect(
        meaningOf(e, 'console.log'),
        'Prints the result of shout(words[0]) and the value of count on its '
        'own line.',
      );
      expect(meaningOf(e, 'count++'), 'Increases count by 1.');
    });
  });

  group('output note', () {
    test('explains missing input and missing output', () {
      final e = CodeExplainer.explain(
        language: 'C++',
        source: 'int x;\ncin >> x;\nif (x > 0) cout << x;',
      );
      expect(e.outputNote, contains('expected input, but none was given'));
      expect(e.outputNote, contains('never reached'));
    });

    test('an empty program says so', () {
      final e = CodeExplainer.explain(language: 'Java', source: '');
      expect(e.steps, isEmpty);
      expect(e.summary, contains('no statements'));
    });

    test('unknown statements are described, not guessed', () {
      final e = CodeExplainer.explain(language: 'C++', source: 'goto end;');
      expect(e.steps.single.meaning, 'Runs the statement `goto end;`.');
    });
  });
}
