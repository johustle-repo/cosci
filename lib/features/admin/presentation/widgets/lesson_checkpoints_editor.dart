import 'package:flutter/material.dart';
import 'package:pseudocode_apk/models/lesson_checkpoint.dart';

/// Editable checkpoint while the admin types; may be incomplete.
class CheckpointDraft {
  CheckpointDraft({
    String question = '',
    List<String> choices = const ['', '', '', ''],
    this.answerIndex = 0,
    String explanation = '',
    this.after = CheckpointPlacement.workedExample,
  }) : question = TextEditingController(text: question),
       explanation = TextEditingController(text: explanation),
       choices = [
         for (var i = 0; i < LessonCheckpoint.maxChoices; i++)
           TextEditingController(text: i < choices.length ? choices[i] : ''),
       ];

  factory CheckpointDraft.from(LessonCheckpoint c) => CheckpointDraft(
    question: c.question,
    choices: c.choices,
    answerIndex: c.answerIndex,
    explanation: c.explanation,
    after: c.after,
  );

  /// Stable identity for widget keys while drafts are added and removed.
  final Key key = UniqueKey();
  final TextEditingController question;
  final List<TextEditingController> choices;
  final TextEditingController explanation;
  int answerIndex;
  String after;

  bool get isBlank =>
      question.text.trim().isEmpty &&
      choices.every((c) => c.text.trim().isEmpty) &&
      explanation.text.trim().isEmpty;

  /// The checkpoint this draft describes. Empty choice boxes are dropped,
  /// and the answer index follows its choice.
  LessonCheckpoint toCheckpoint() {
    final kept = <String>[];
    var answer = -1;
    for (final (i, controller) in choices.indexed) {
      final text = controller.text.trim();
      if (text.isEmpty) continue;
      if (i == answerIndex) answer = kept.length;
      kept.add(text);
    }
    return LessonCheckpoint(
      question: question.text.trim(),
      choices: kept,
      answerIndex: answer,
      explanation: explanation.text.trim(),
      after: after,
    );
  }

  /// Why this draft cannot be saved, or null when it can.
  String? get problem {
    if (isBlank) return null;
    final c = toCheckpoint();
    if (c.question.isEmpty) return 'Write the question.';
    if (c.choices.length < LessonCheckpoint.minChoices) {
      return 'Give at least two answer choices.';
    }
    if (c.choices.toSet().length != c.choices.length) {
      return 'Answer choices must all be different.';
    }
    if (c.answerIndex < 0) return 'Mark a filled-in choice as the answer.';
    return null;
  }

  void dispose() {
    question.dispose();
    explanation.dispose();
    for (final c in choices) {
      c.dispose();
    }
  }
}

/// Lets the admin add, edit, and remove a lesson's checkpoints.
class LessonCheckpointsEditor extends StatelessWidget {
  const LessonCheckpointsEditor({
    super.key,
    required this.drafts,
    required this.onChanged,
  });

  final List<CheckpointDraft> drafts;

  /// Called after any structural change (add, remove, answer, placement) so
  /// the parent rebuilds.
  final VoidCallback onChanged;

  static const maxCheckpoints = 6;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (drafts.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: const Text(
              'No checkpoints yet. Students will still confirm the learning '
              'objectives at the end, but add 2-3 questions so they check '
              'their understanding between sections.',
              style: TextStyle(fontSize: 13, color: Color(0xFF92400E)),
            ),
          ),
        for (final (index, draft) in drafts.indexed)
          _CheckpointDraftCard(
            key: draft.key,
            number: index + 1,
            draft: draft,
            onChanged: onChanged,
            onRemove: () {
              drafts.removeAt(index).dispose();
              onChanged();
            },
          ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: drafts.length >= maxCheckpoints
                ? null
                : () {
                    drafts.add(
                      CheckpointDraft(
                        after: CheckpointPlacement.defaultFor(drafts.length),
                      ),
                    );
                    onChanged();
                  },
            icon: const Icon(Icons.add_task_rounded),
            label: Text(
              drafts.length >= maxCheckpoints
                  ? 'Up to $maxCheckpoints checkpoints'
                  : 'Add checkpoint',
            ),
          ),
        ),
      ],
    );
  }
}

class _CheckpointDraftCard extends StatelessWidget {
  const _CheckpointDraftCard({
    super.key,
    required this.number,
    required this.draft,
    required this.onChanged,
    required this.onRemove,
  });

  final int number;
  final CheckpointDraft draft;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  InputDecoration _dec(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    isDense: true,
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Checkpoint $number',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Remove checkpoint',
                onPressed: onRemove,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Color(0xFFB91C1C),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: draft.after,
            decoration: _dec('Show this checkpoint'),
            items: [
              for (final placement in CheckpointPlacement.all)
                DropdownMenuItem(
                  value: placement,
                  child: Text(CheckpointPlacement.label(placement)),
                ),
            ],
            onChanged: (value) {
              if (value == null) return;
              draft.after = value;
              onChanged();
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: draft.question,
            maxLines: 2,
            decoration: _dec(
              'Question',
              hint: 'e.g. What does the loop print on its third pass?',
            ),
            onChanged: (_) => onChanged(),
          ),
          const SizedBox(height: 10),
          const Text(
            'Answer choices: select the correct one. Leave extra boxes empty.',
            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 6),
          RadioGroup<int>(
            groupValue: draft.answerIndex,
            onChanged: (value) {
              if (value == null) return;
              draft.answerIndex = value;
              onChanged();
            },
            child: Column(
              children: [
                for (final (i, controller) in draft.choices.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Radio<int>(value: i),
                        Expanded(
                          child: TextFormField(
                            controller: controller,
                            decoration: _dec(
                              'Choice ${String.fromCharCode(65 + i)}'
                              '${i < LessonCheckpoint.minChoices ? '' : ' (optional)'}',
                            ),
                            onChanged: (_) => onChanged(),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          TextFormField(
            controller: draft.explanation,
            maxLines: 2,
            decoration: _dec(
              'Explanation',
              hint:
                  'Why the answer is correct; shown after the student answers.',
            ),
            onChanged: (_) => onChanged(),
          ),
          if (draft.problem != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 16,
                  color: Color(0xFFB91C1C),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    draft.problem!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFFB91C1C),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
