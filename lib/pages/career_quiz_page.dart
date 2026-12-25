import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/ai_service.dart';
import '../theme/app_theme.dart';

/// Student-er kache kichu proshno kore AI diye career field suggest kore.
/// Student kono field-e tap korle seta field-er id hishebe ferot dey (Navigator.pop).
class CareerQuizPage extends StatefulWidget {
  final String department;
  final int? semester;
  final String? cgpa;
  final String? excludeFieldId; // current field suggestion-e ashbe na
  const CareerQuizPage(
      {super.key,
      required this.department,
      this.semester,
      this.cgpa,
      this.excludeFieldId});

  @override
  State<CareerQuizPage> createState() => _CareerQuizPageState();
}

class _CareerQuizPageState extends State<CareerQuizPage> {
  static const _interests = [
    'Building apps & websites',
    'Data & numbers',
    'Design & creativity',
    'Hardware & electronics',
    'Solving logic puzzles',
    'Helping people & health',
    'Business & money',
    'Deep research & learning',
    'Planning buildings & cities',
    'Security & hacking',
  ];
  static const _subjects = [
    'Math',
    'Programming',
    'Physics',
    'Drawing & design',
    'Management & economics',
    'Biology & health',
    'Communication & languages',
  ];
  static const _teamwork = ['Mostly alone', 'In a team', 'A mix of both'];
  static const _practical = ['Hands-on, practical work', 'Theory & research'];
  static const _setting = ['Office / desk work', 'Field / site work', 'No preference'];
  static const _goals = [
    'A good job within a few years',
    'Start my own business',
    'Higher studies abroad',
    'A research career',
    'Freelance / remote work',
  ];

  final _interestSel = <String>{};
  final _subjectSel = <String>{};
  String? _team, _prac, _set, _goal;
  final _skills = TextEditingController();

  bool _loading = false;
  String? _error;
  List<FieldSuggestion>? _result;
  String? _suggestionId;

  @override
  void dispose() {
    _skills.dispose();
    super.dispose();
  }

  bool get _ready =>
      _interestSel.isNotEmpty && _goal != null;

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await AiService.suggestFields(
      department: widget.department,
      semester: widget.semester,
      cgpa: widget.cgpa,
      excludeFieldId: widget.excludeFieldId,
      answers: {
        'interests': _interestSel.toList(),
        'subjects': _subjectSel.toList(),
        'teamwork': _team,
        'practical': _prac,
        'setting': _set,
        'goal': _goal,
        'skills': _skills.text.trim(),
      },
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      _result = r.items;
      _suggestionId = r.id;
      _error = r.error;
    });
  }

  Widget _heading(String t) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 8),
        child: Text(t,
            style: GoogleFonts.playfairDisplay(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Colors.white)),
      );

  Widget _chips(List<String> options, Set<String> sel, {int? max}) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final o in options)
            FilterChip(
              label: Text(o),
              selected: sel.contains(o),
              onSelected: (v) => setState(() {
                if (v) {
                  if (max == null || sel.length < max) sel.add(o);
                } else {
                  sel.remove(o);
                }
              }),
            ),
        ],
      );

  Widget _single(List<String> options, String? value, void Function(String) on) =>
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final o in options)
            ChoiceChip(
              label: Text(o),
              selected: value == o,
              onSelected: (_) => setState(() => on(o)),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('Find my career field')),
      body: SafeArea(
        child: _loading
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    Text('Finding the best fields for you...',
                        style: TextStyle(color: AppColors.textSecondary)),
                  ],
                ),
              )
            : (_result != null ? _resultView() : _formView()),
      ),
    );
  }

  Widget _formView() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text(
            'Answer a few quick questions. We will suggest fields that fit you. You decide the final choice.',
            style: TextStyle(
                fontSize: 13, height: 1.4, color: AppColors.textSecondary)),
        _heading('What do you enjoy most? (pick up to 3)'),
        _chips(_interests, _interestSel, max: 3),
        _heading('Which subjects did you like? (optional)'),
        _chips(_subjects, _subjectSel),
        _heading('Do you prefer working...'),
        _single(_teamwork, _team, (v) => _team = v),
        const SizedBox(height: 10),
        _single(_practical, _prac, (v) => _prac = v),
        const SizedBox(height: 10),
        _single(_setting, _set, (v) => _set = v),
        _heading('What is your main goal?'),
        _single(_goals, _goal, (v) => _goal = v),
        _heading('Skills you already have (optional)'),
        TextField(
          controller: _skills,
          maxLength: 200,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'e.g. Python basics, Photoshop, public speaking',
            hintStyle: TextStyle(color: AppColors.textSecondary),
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.border)),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!,
                style: const TextStyle(fontSize: 13, color: Colors.redAccent)),
          ),
        const SizedBox(height: 16),
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: _ready ? _submit : null,
            child: const Text('Suggest fields for me'),
          ),
        ),
        if (!_ready)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
                'Pick at least one interest and your main goal.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ),
      ],
    );
  }

  Widget _card(int rank, FieldSuggestion s) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(s.name,
                    style: GoogleFonts.playfairDisplay(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.white)),
              ),
              Text('${s.match}% match',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accent)),
            ],
          ),
          const SizedBox(height: 8),
          Text(s.reason,
              style: TextStyle(
                  fontSize: 13, height: 1.45, color: AppColors.textSecondary)),
          if (s.breakdown.isNotEmpty)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 4),
                title: Text('Why this match?',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accent)),
                children: [
                  for (final b in s.breakdown)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 84,
                            child: Text(b.label,
                                style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary)),
                          ),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: b.max == 0 ? 0 : b.pts / b.max,
                                minHeight: 6,
                                backgroundColor: AppColors.bg,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 56,
                            child: Text('${b.pts}/${b.max}',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: FilledButton(
              onPressed: () async {
                await AiService.logChoice(_suggestionId, s.fieldId, rank + 1);
                if (!mounted) return;
                Navigator.of(context).pop(s.fieldId);
              },
              child: const Text('Choose this field'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultView() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text('Suggested for you',
            style: GoogleFonts.playfairDisplay(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: Colors.white)),
        const SizedBox(height: 6),
        Text('Tap a field to use it. You can still change it later.',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        const SizedBox(height: 14),
        for (final entry in _result!.asMap().entries)
          _card(entry.key, entry.value),
        Text('AI suggestions can be wrong. Treat them as ideas, not a final decision.',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => setState(() => _result = null),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            side: BorderSide(color: AppColors.border),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
          ),
          child: const Text('Change my answers',
              style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}
