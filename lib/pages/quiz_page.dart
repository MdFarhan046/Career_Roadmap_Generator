import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/quiz_service.dart';
import '../theme/app_theme.dart';

class QuizResult {
  final int score;
  final int total;
  final bool passed;
  final bool skipped; // topic-er quiz nai, tai quiz hoyni
  final Set<String> wrongTopicIds;
  // 80%-er niche hole student ki chaile: 'study' = bhul topic abar shikhbe,
  // 'keep' = kichu na kore continue korbe (ticked topic known thakbe).
  final String? choice;

  const QuizResult({
    this.choice,
    required this.score,
    required this.total,
    required this.passed,
    this.skipped = false,
    this.wrongTopicIds = const {},
  });

  static const none =
      QuizResult(score: 0, total: 0, passed: true, skipped: true);
}

class QuizPage extends StatefulWidget {
  final String title;
  final List<String> topicIds;
  final int count;
  final String kind;
  final String attemptTopicId;
  final int passPercent;
  final String continueLabel;
  final bool offerChoices; // 80%-er niche hole 3 ta option dekhao
  final List<QuizQuestion> first;

  const QuizPage({
    super.key,
    required this.title,
    required this.topicIds,
    required this.count,
    required this.kind,
    required this.attemptTopicId,
    required this.passPercent,
    required this.continueLabel,
    this.offerChoices = false,
    required this.first,
  });

  /// Quiz chalu kore. null = student bondho kore diyeche (cancel).
  /// QuizResult.none (skipped) = ei topic-er quiz ekhono nai.
  static Future<QuizResult?> run(
    BuildContext context, {
    required String title,
    required List<String> topicIds,
    int count = 5,
    String kind = 'topic_verify',
    String? attemptTopicId,
    int passPercent = 80,
    String continueLabel = 'Continue',
    bool offerChoices = false,
  }) async {
    final qs = await QuizService.questionsFor(topicIds, count);
    if (qs.length < QuizService.minQuestions) return QuizResult.none;
    if (!context.mounted) return null;
    return Navigator.of(context).push<QuizResult>(
      MaterialPageRoute(
        builder: (_) => QuizPage(
          title: title,
          topicIds: topicIds,
          count: count,
          kind: kind,
          attemptTopicId: attemptTopicId ?? topicIds.first,
          passPercent: passPercent,
          continueLabel: continueLabel,
          offerChoices: offerChoices,
          first: qs,
        ),
      ),
    );
  }

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  static const _green = Color(0xFF7FD1A5);
  static const _red = Color(0xFFE5645A);

  late List<QuizQuestion> _qs;
  List<int?> _answers = [];
  int _idx = 0;
  bool _finished = false;
  bool _loading = false;
  QuizResult? _result;

  @override
  void initState() {
    super.initState();
    _qs = widget.first;
    _answers = List<int?>.filled(_qs.length, null);
  }

  int get _score {
    var s = 0;
    for (var i = 0; i < _qs.length; i++) {
      if (_answers[i] == _qs[i].correctIndex) s++;
    }
    return s;
  }

  Future<void> _finish() async {
    final score = _score;
    final total = _qs.length;
    final passed = score * 100 >= widget.passPercent * total;
    final wrong = <String>{};
    for (var i = 0; i < total; i++) {
      if (_answers[i] != _qs[i].correctIndex) wrong.add(_qs[i].topicId);
    }
    setState(() {
      _finished = true;
      _result = QuizResult(
          score: score, total: total, passed: passed, wrongTopicIds: wrong);
    });
    await QuizService.saveAttempt(
      topicId: widget.attemptTopicId,
      kind: widget.kind,
      score: score,
      total: total,
      passed: passed,
      answers: [
        for (var i = 0; i < total; i++)
          {
            'question_id': _qs[i].id,
            'chosen': _answers[i],
            'correct': _qs[i].correctIndex,
          }
      ],
    );
  }

  Future<void> _retake() async {
    setState(() => _loading = true);
    try {
      final qs = await QuizService.questionsFor(widget.topicIds, widget.count);
      if (!mounted) return;
      if (qs.length >= QuizService.minQuestions) {
        setState(() {
          _qs = qs;
          _answers = List<int?>.filled(qs.length, null);
          _idx = 0;
          _finished = false;
          _result = null;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _body(String text, {Color? color, double size = 14}) => Text(
        text,
        style: TextStyle(
            fontSize: size,
            height: 1.45,
            color: color ?? AppColors.textSecondary),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: Text(widget.title, overflow: TextOverflow.ellipsis),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : (_finished ? _resultView() : _questionView()),
      ),
    );
  }

  Widget _questionView() {
    final q = _qs[_idx];
    final chosen = _answers[_idx];
    final last = _idx == _qs.length - 1;
    final topicNames = _qs
        .map((x) => x.topicTitle)
        .where((t) => t.isNotEmpty)
        .toSet()
        .join(', ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.kind == 'skill_check') ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.accent.withOpacity(0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.accent.withOpacity(0.4)),
              ),
              child: Text(
                'You said you already know these topics: '
                '$topicNames. '
                'Answer these questions to check how well you really know them.',
                style: TextStyle(
                    fontSize: 13, height: 1.45, color: AppColors.textSecondary),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _body('Question ${_idx + 1} of ${_qs.length}'),
              _body('${_answers.where((a) => a != null).length} answered'),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (_idx + (chosen != null ? 1 : 0)) / _qs.length,
              minHeight: 6,
              backgroundColor: AppColors.surface,
              valueColor: AlwaysStoppedAnimation(AppColors.accent),
            ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView(
              children: [
                if (q.topicTitle.isNotEmpty) ...[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('Topic: ${q.topicTitle}',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accent)),
                  ),
                  const SizedBox(height: 10),
                ],
                Text(q.question,
                    style: const TextStyle(
                        fontSize: 18,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                        color: Colors.white)),
                const SizedBox(height: 16),
                for (var i = 0; i < q.options.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _answers[_idx] = i),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: chosen == i
                              ? AppColors.accent.withOpacity(0.12)
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: chosen == i
                                  ? AppColors.accent
                                  : AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: chosen == i
                                        ? AppColors.accent
                                        : AppColors.border),
                              ),
                              child: Text(
                                String.fromCharCode(65 + i),
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: chosen == i
                                        ? AppColors.accent
                                        : AppColors.textSecondary),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(q.options[i],
                                  style: const TextStyle(
                                      fontSize: 14,
                                      height: 1.35,
                                      color: Colors.white)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (_idx > 0) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _idx--),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      side: BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Previous',
                        style: TextStyle(color: Colors.white)),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: chosen == null
                        ? null
                        : () {
                            if (last) {
                              _finish();
                            } else {
                              setState(() => _idx++);
                            }
                          },
                    child: Text(last ? 'Finish quiz' : 'Next question'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _resultView() {
    final r = _result!;
    final color = r.passed ? _green : (r.score * 100 >= 60 * r.total ? AppColors.accent : _red);
    final wrong = <int>[
      for (var i = 0; i < _qs.length; i++)
        if (_answers[i] != _qs[i].correctIndex) i
    ];
    String verdict;
    if (r.score == r.total) {
      verdict = 'Perfect score';
    } else if (r.passed) {
      verdict = 'Great work';
    } else {
      verdict = 'Keep practising';
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 96,
                height: 96,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: r.total == 0 ? 0 : r.score / r.total,
                        strokeWidth: 8,
                        backgroundColor: AppColors.bg,
                        valueColor: AlwaysStoppedAnimation(color),
                      ),
                    ),
                    Text('${r.score}/${r.total}',
                        style: GoogleFonts.playfairDisplay(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            color: Colors.white)),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(verdict,
                        style: GoogleFonts.playfairDisplay(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: Colors.white)),
                    const SizedBox(height: 4),
                    _body(r.passed
                        ? 'You passed (${widget.passPercent}% or more).'
                        : 'Below ${widget.passPercent}%. You can still continue, or retake the quiz to improve.',
                        size: 13),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (wrong.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Review your mistakes',
              style: GoogleFonts.playfairDisplay(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.white)),
          const SizedBox(height: 10),
          for (final i in wrong)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _body(
                      'Question ${i + 1}${_qs[i].topicTitle.isEmpty ? '' : ' · ${_qs[i].topicTitle}'}',
                      size: 12),
                  const SizedBox(height: 4),
                  Text(_qs[i].question,
                      style: const TextStyle(
                          fontSize: 15,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                          color: Colors.white)),
                  const SizedBox(height: 10),
                  _answerBox(
                      'Your answer',
                      _answers[i] == null
                          ? 'Not answered'
                          : _qs[i].options[_answers[i]!],
                      _red),
                  const SizedBox(height: 8),
                  _answerBox('Correct answer',
                      _qs[i].options[_qs[i].correctIndex], _green),
                  if (_qs[i].explanation.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    RichText(
                      text: TextSpan(
                        style: TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: AppColors.textSecondary),
                        children: [
                          TextSpan(
                              text: 'Why: ',
                              style: TextStyle(
                                  color: AppColors.accent,
                                  fontWeight: FontWeight.w600)),
                          TextSpan(text: _qs[i].explanation),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
        const SizedBox(height: 8),
        if (widget.offerChoices && !r.passed) ...[
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: _retake,
              child: const Text('Retake quiz'),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(QuizResult(
                score: r.score,
                total: r.total,
                passed: r.passed,
                wrongTopicIds: r.wrongTopicIds,
                choice: 'study')),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              side: BorderSide(color: AppColors.border),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text('Study the weak topics again',
                style: TextStyle(color: Colors.white)),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.of(context).pop(QuizResult(
                score: r.score,
                total: r.total,
                passed: r.passed,
                wrongTopicIds: r.wrongTopicIds,
                choice: 'keep')),
            child: Text('Skip, I don\'t need this',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
        ] else
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _retake,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    side: BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Retake quiz',
                      style: TextStyle(color: Colors.white)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 50,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(r),
                    child: Text(widget.continueLabel),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _answerBox(String label, String text, Color c) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: c.withOpacity(0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: c)),
            const SizedBox(height: 2),
            Text(text,
                style: const TextStyle(
                    fontSize: 13, height: 1.35, color: Colors.white)),
          ],
        ),
      );
}
