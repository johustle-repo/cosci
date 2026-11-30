import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pseudocode_apk/features/admin/models/admin_lesson.dart';
import 'package:pseudocode_apk/features/admin/presentation/widgets/lesson_checkpoints_editor.dart';
import 'package:pseudocode_apk/features/lessons/presentation/widgets/lesson_checkpoint_card.dart';
import 'package:pseudocode_apk/models/lesson.dart';

const sample = LessonCheckpoint(
  question: 'How many times does for (i = 0; i < 3; i++) run?',
  choices: ['2', '3', '4'],
  answerIndex: 1,
  explanation: 'i takes the values 0, 1 and 2.',
  after: CheckpointPlacement.code,
);

void main() {
  group('LessonCheckpoint', () {
    test('round-trips through Firestore data', () {
      final read = LessonCheckpoint.fromMap(sample.toMap())!;
      expect(read.question, sample.question);
      expect(read.choices, sample.choices);
      expect(read.answerIndex, 1);
      expect(read.explanation, sample.explanation);
      expect(read.after, CheckpointPlacement.code);
    });

    test('drops malformed checkpoints', () {
      final list = LessonCheckpoint.listFrom([
        sample.toMap(),
        {
          'question': '',
          'choices': ['a', 'b'],
          'answerIndex': 0,
        },
        {
          'question': 'Q',
          'choices': ['only one'],
          'answerIndex': 0,
        },
        {
          'question': 'Q',
          'choices': ['a', 'b'],
          'answerIndex': 5,
        },
        {
          'question': 'Q',
          'choices': ['a', 'a'],
          'answerIndex': 0,
        },
        'not a map',
      ]);
      expect(list, hasLength(1));
    });

    test('accepts the answer as text and spreads missing placements', () {
      final list = LessonCheckpoint.listFrom([
        {
          'question': 'A',
          'choices': ['x', 'y'],
          'answer': 'y',
        },
        {
          'question': 'B',
          'options': ['x', 'y'],
          'answerIndex': '0',
        },
        {
          'question': 'C',
          'choices': ['x', 'y'],
          'answerIndex': 0,
        },
      ]);
      expect(list.map((c) => c.answerIndex), [1, 0, 0]);
      expect(list.map((c) => c.after), [
        CheckpointPlacement.introduction,
        CheckpointPlacement.workedExample,
        CheckpointPlacement.summary,
      ]);
    });

    test('lessons read their checkpoints', () {
      final lesson = Lesson.fromMap('l', {
        'title': 'Loops',
        'checkpoints': [sample.toMap()],
      });
      expect(lesson.checkpoints.single.correctChoice, '3');
    });

    test('admin lessons save checkpoints as reviewed content', () {
      AdminLesson admin(List<LessonCheckpoint> checkpoints) => AdminLesson(
        id: 'a',
        title: 'Loops',
        topic: 'Loops',
        language: 'C++',
        difficulty: 'Easy',
        description: 'd',
        sortOrder: 1,
        isPublished: false,
        checkpoints: checkpoints,
      );
      final map = admin([sample]).toMap();
      expect((map['checkpoints'] as List).single, sample.toMap());
      // Changing a checkpoint sends an approved lesson back for review.
      expect(
        admin([sample]).reviewedContent.toString(),
        isNot(
          admin([sample.copyWith(answerIndex: 0)]).reviewedContent.toString(),
        ),
      );
    });
  });

  group('CheckpointDraft', () {
    test('drops empty choice boxes and keeps the answer on its choice', () {
      final draft = CheckpointDraft(
        question: 'Q',
        choices: ['a', '', 'c', ''],
        answerIndex: 2,
      );
      final c = draft.toCheckpoint();
      expect(c.choices, ['a', 'c']);
      expect(c.correctChoice, 'c');
      expect(draft.problem, isNull);
    });

    test('explains what is missing', () {
      expect(CheckpointDraft().problem, isNull, reason: 'blank is ignored');
      expect(
        CheckpointDraft(choices: ['a', 'b']).problem,
        'Write the question.',
      );
      expect(
        CheckpointDraft(question: 'Q', choices: ['a']).problem,
        'Give at least two answer choices.',
      );
      expect(
        CheckpointDraft(
          question: 'Q',
          choices: ['a', 'b'],
          answerIndex: 3,
        ).problem,
        'Mark a filled-in choice as the answer.',
      );
    });
  });

  group('LessonCheckpointCard', () {
    Future<List<bool>> pump(WidgetTester tester, {bool passed = false}) async {
      final calls = <bool>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: LessonCheckpointCard(
                checkpoint: sample,
                number: 1,
                total: 2,
                passed: passed,
                onPassed: () => calls.add(true),
              ),
            ),
          ),
        ),
      );
      return calls;
    }

    testWidgets('a wrong answer explains and allows another try', (
      tester,
    ) async {
      final calls = await pump(tester);
      expect(find.text('Checkpoint 1 of 2'), findsOneWidget);

      await tester.tap(find.text('4'));
      await tester.pump();
      await tester.tap(find.text('Check answer'));
      await tester.pump();
      expect(find.textContaining('Not quite.'), findsOneWidget);
      expect(calls, isEmpty);

      await tester.tap(find.text('3'));
      await tester.pump();
      await tester.tap(find.text('Check answer'));
      await tester.pump();
      expect(find.textContaining('Correct.'), findsOneWidget);
      expect(find.textContaining('0, 1 and 2'), findsOneWidget);
      expect(calls, [true]);
    });

    testWidgets('a passed checkpoint shows its answer', (tester) async {
      await pump(tester, passed: true);
      expect(find.text('Passed'), findsOneWidget);
      expect(find.text('Check answer'), findsNothing);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    });
  });
}
