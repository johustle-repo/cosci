import 'package:flutter/material.dart';
import 'package:pseudocode_apk/models/lesson_checkpoint.dart';

const _ink = Color(0xFF0F172A);
const _body = Color(0xFF1E293B);
const _muted = Color(0xFF475569);
const _amber = Color(0xFFB45309);
const _green = Color(0xFF047857);
const _red = Color(0xFFB91C1C);

/// A multiple-choice checkpoint between lesson sections. The student picks
/// an answer and checks it; a wrong answer shows the explanation and can be
/// tried again. [onPassed] fires once, on the first correct answer.
class LessonCheckpointCard extends StatefulWidget {
  const LessonCheckpointCard({
    super.key,
    required this.checkpoint,
    required this.number,
    required this.total,
    required this.passed,
    required this.onPassed,
  });

  final LessonCheckpoint checkpoint;

  /// 1-based position among the lesson's checkpoints.
  final int number;
  final int total;

  /// Already answered correctly (this visit, or the lesson is completed).
  final bool passed;
  final VoidCallback onPassed;

  @override
  State<LessonCheckpointCard> createState() => _LessonCheckpointCardState();
}

class _LessonCheckpointCardState extends State<LessonCheckpointCard> {
  int? _selected;

  /// The choice the student last checked, or null before the first check.
  int? _checked;

  bool get _checkedCorrect => _checked == widget.checkpoint.answerIndex;

  void _check() {
    final selected = _selected;
    if (selected == null) return;
    setState(() => _checked = selected);
    if (selected == widget.checkpoint.answerIndex && !widget.passed) {
      widget.onPassed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final checkpoint = widget.checkpoint;
    final passed = widget.passed;
    // A passed checkpoint (e.g. on a completed lesson) shows its answer.
    final revealed = passed && _checked == null
        ? checkpoint.answerIndex
        : _checked;
    final accent = passed ? _green : _amber;

    return Semantics(
      container: true,
      label: 'Checkpoint ${widget.number} of ${widget.total}',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: passed ? const Color(0xFFF0FDF4) : const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: passed ? const Color(0xFFBBF7D0) : const Color(0xFFFDE68A),
            width: 1.4,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  passed ? Icons.verified_rounded : Icons.flag_circle_rounded,
                  color: accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Checkpoint ${widget.number} of ${widget.total}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: accent,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                if (passed)
                  const Text(
                    'Passed',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: _green,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Check your understanding before you continue.',
              style: TextStyle(fontSize: 13, color: _muted),
            ),
            const SizedBox(height: 12),
            Text(
              checkpoint.question,
              style: const TextStyle(
                fontSize: 15.5,
                height: 1.5,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
            const SizedBox(height: 10),
            RadioGroup<int>(
              groupValue: passed && _checked == null
                  ? checkpoint.answerIndex
                  : _selected,
              onChanged: (value) {
                if (passed) return;
                setState(() {
                  _selected = value;
                  _checked = null;
                });
              },
              child: Column(
                children: [
                  for (final (index, choice) in checkpoint.choices.indexed)
                    _ChoiceTile(
                      index: index,
                      text: choice,
                      enabled: !passed,
                      state: revealed == null
                          ? _ChoiceState.neutral
                          : index == revealed
                          ? (index == checkpoint.answerIndex
                                ? _ChoiceState.correct
                                : _ChoiceState.wrong)
                          : _ChoiceState.neutral,
                    ),
                ],
              ),
            ),
            if (revealed != null) ...[
              const SizedBox(height: 6),
              _Feedback(
                correct: revealed == checkpoint.answerIndex,
                explanation: checkpoint.explanation,
              ),
            ],
            if (!passed) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _selected == null || _checked == _selected
                    ? null
                    : _check,
                icon: Icon(
                  _checked != null && !_checkedCorrect
                      ? Icons.refresh_rounded
                      : Icons.check_rounded,
                ),
                label: Text(
                  _checked != null && !_checkedCorrect
                      ? 'Pick another answer and check again'
                      : 'Check answer',
                ),
                style: FilledButton.styleFrom(backgroundColor: _amber),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _ChoiceState { neutral, correct, wrong }

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.index,
    required this.text,
    required this.enabled,
    required this.state,
  });

  final int index;
  final String text;
  final bool enabled;
  final _ChoiceState state;

  @override
  Widget build(BuildContext context) {
    final (border, fill, icon) = switch (state) {
      _ChoiceState.correct => (
        _green,
        const Color(0xFFDCFCE7),
        Icons.check_circle_rounded,
      ),
      _ChoiceState.wrong => (_red, const Color(0xFFFEE2E2), Icons.cancel),
      _ChoiceState.neutral => (const Color(0xFFE2E8F0), Colors.white, null),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: fill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: RadioListTile<int>(
          value: index,
          enabled: enabled,
          dense: true,
          title: Text(
            text,
            style: const TextStyle(fontSize: 14.5, height: 1.4, color: _body),
          ),
          secondary: icon == null
              ? null
              : Icon(
                  icon,
                  color: border,
                  semanticLabel: state == _ChoiceState.correct
                      ? 'Correct answer'
                      : 'Wrong answer',
                ),
        ),
      ),
    );
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback({required this.correct, required this.explanation});

  final bool correct;
  final String explanation;

  @override
  Widget build(BuildContext context) {
    final color = correct ? _green : _red;
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            correct ? Icons.lightbulb_rounded : Icons.info_rounded,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: correct ? 'Correct. ' : 'Not quite. ',
                    style: TextStyle(fontWeight: FontWeight.w800, color: color),
                  ),
                  TextSpan(
                    text: explanation.isNotEmpty
                        ? explanation
                        : correct
                        ? 'You can continue with the lesson.'
                        : 'Re-read the section above, then try another answer.',
                  ),
                ],
              ),
              style: const TextStyle(fontSize: 14, height: 1.5, color: _body),
            ),
          ),
        ],
      ),
    );
  }
}

/// The final checkpoint: the student confirms each learning objective
/// before finishing the lesson.
class ObjectivesCheckpointCard extends StatelessWidget {
  const ObjectivesCheckpointCard({
    super.key,
    required this.objectives,
    required this.ticked,
    required this.onChanged,
    required this.enabled,
  });

  final List<String> objectives;
  final Set<int> ticked;
  final void Function(int index, bool value) onChanged;

  /// False on a completed lesson, where every objective shows as ticked.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final done = enabled ? ticked.length : objectives.length;
    final complete = done == objectives.length;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: complete ? const Color(0xFFF0FDF4) : const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: complete ? const Color(0xFFBBF7D0) : const Color(0xFFBFDBFE),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                complete ? Icons.verified_rounded : Icons.fact_check_rounded,
                color: complete ? _green : const Color(0xFF1D4ED8),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Final checkpoint: learning objectives',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: complete ? _green : const Color(0xFF1D4ED8),
                  ),
                ),
              ),
              Text(
                '$done/${objectives.length}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: _muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Tick each objective you can now do. If you cannot do one yet, '
            'go back to its section first.',
            style: TextStyle(fontSize: 13, color: _muted),
          ),
          const SizedBox(height: 8),
          for (final (index, objective) in objectives.indexed)
            CheckboxListTile(
              value: !enabled || ticked.contains(index),
              onChanged: enabled
                  ? (value) => onChanged(index, value ?? false)
                  : null,
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                'I can ${_lowerFirst(objective)}',
                style: const TextStyle(
                  fontSize: 14.5,
                  height: 1.4,
                  color: _body,
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _lowerFirst(String text) {
    final trimmed = text.trim();
    if (trimmed.length < 2) return trimmed;
    // Keep acronyms such as "OOP" or "C++" as written.
    final second = trimmed[1];
    if (second.toUpperCase() == second && second.toLowerCase() != second) {
      return trimmed;
    }
    return trimmed[0].toLowerCase() + trimmed.substring(1);
  }
}
