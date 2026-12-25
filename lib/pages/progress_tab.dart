import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../main.dart';
import '../services/plan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/gold_button.dart';
import '../services/quiz_service.dart';
import 'career_quiz_page.dart';
import 'quiz_page.dart';
import 'skill_flow.dart';

class ProgressTab extends StatefulWidget {
  const ProgressTab({super.key});

  @override
  State<ProgressTab> createState() => _ProgressTabState();
}

class _ProgressTabState extends State<ProgressTab> {
  bool _loading = true;
  String? _error;
  String _fieldName = '';
  String? _fieldId;
  List<Map<String, dynamic>> _basic = [];
  List<Map<String, dynamic>> _adv = [];
  bool _hasAdvancedTopics = false;
  List<Map<String, dynamic>> _completed = [];
  int? _pinned; // keeps a finished step on screen until "Continue"
  Map<String, Map<String, int>> _best = {}; // topic-wise best quiz score
  int? _viewGroup; // student pichoner step dekhte chaile (null = current step)
  bool _viewBasic = false; // advanced-er shomoy basic (age-r) step gulo dekhchhe

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final uid = supabase.auth.currentUser!.id;
      final prof = await supabase
          .from('student_profiles')
          .select('field_id, career_fields(name)')
          .eq('id', uid)
          .single();
            if (await PlanService.needsSkillCheck(uid)) {
        final name =
            ((prof['career_fields'] as Map?)?['name'] ?? '') as String;
        final topics = await PlanService.topicsFor(uid, 'basic');
        if (topics.isEmpty) {
          await PlanService.finishSkillCheck(uid, {});
        } else {
          if (!mounted) return;
          final known =
              await runSkillFlow(context, fieldName: name, topics: topics);
          await PlanService.finishSkillCheck(uid, known ?? {});
        }
      }
      final rows = await supabase
          .from('student_plan')
          //.select('topic_id, group_no, done, roadmap_topics(title, level, order_no, field_id)')
          .select('topic_id, group_no, done, known, roadmap_topics(title, level, order_no, field_id)')
          .eq('student_id', uid);

      final fieldId = prof['field_id'] as String?;
      final basic = <Map<String, dynamic>>[];
      final adv = <Map<String, dynamic>>[];
      for (final r in rows) {
        final t = r['roadmap_topics'] as Map<String, dynamic>?;
        if (t == null || t['field_id'] != fieldId) continue;
        final item = <String, dynamic>{
          'topic_id': r['topic_id'],
          'group_no': r['group_no'],
          'done': r['done'] == true,
          'known': r['known'] == true,
          'title': t['title'],
          'order_no': t['order_no'],
        };
        (t['level'] == 'advanced' ? adv : basic).add(item);
      }
      int byOrder(Map<String, dynamic> a, Map<String, dynamic> b) =>
          (a['order_no'] as int).compareTo(b['order_no'] as int);
      basic.sort(byOrder);
      adv.sort(byOrder);
            if (basic.isEmpty && adv.isEmpty && fieldId != null) {
        final created = await PlanService.generatePlan(uid);
        if (created) {
          await _load();
          return;
        }
      }
      final hasAdv = adv.isNotEmpty || await PlanService.hasAdvanced(uid);
      final completed = await PlanService.completedFields(uid);

      if (!mounted) return;
      setState(() {
        _fieldName = ((prof['career_fields'] as Map?)?['name'] ?? '') as String;
        _fieldId = fieldId;
        _basic = basic;
        _adv = adv;
        _hasAdvancedTopics = hasAdv;
        _viewBasic = false;
        _completed = completed;
        _loading = false;
      });
      _loadBest();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load your progress.';
        _loading = false;
      });
    }
  }

  Future<void> _loadBest() async {
    final ids = [
      for (final r in [..._basic, ..._adv]) r['topic_id'] as String
    ];
    final b = await QuizService.bestScores(ids);
    if (!mounted) return;
    setState(() => _best = b);
  }

  String _bestText(Map<String, int> b) =>
      'Best: ${b['score']}/${b['total']} (${(b['score']! * 100 / b['total']!).round()}%)';

  /// Shesh kora topic-e click korle: best score + retake quiz
  Future<void> _openTopic(Map<String, dynamic> r) async {
    final id = r['topic_id'] as String;
    final best = (await QuizService.bestScores([id]))[id];
    if (!mounted) return;
    final retake = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r['title'] as String,
                  style: GoogleFonts.playfairDisplay(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.white)),
              const SizedBox(height: 10),
              if (best == null)
                _body('You have not taken a quiz on this topic yet.')
              else ...[
                Text(_bestText(best),
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: best['score']! * 100 >= 80 * best['total']!
                            ? const Color(0xFF7FD1A5)
                            : AppColors.accent)),
                const SizedBox(height: 4),
                _body(
                    'Only a higher score replaces your best. A lower score is not saved.'),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(best == null ? 'Take quiz' : 'Retake quiz'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text('Close',
                      style: TextStyle(color: AppColors.textSecondary)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (retake == true) await _practice(r);
  }

  /// Practice quiz: student je kono shomoy dite pare, "done" hishab-e kono porjay nai
  Future<void> _practice(Map<String, dynamic> r) async {
    final result = await QuizPage.run(
      context,
      title: r['title'] as String,
      topicIds: [r['topic_id'] as String],
      count: 10,
      kind: 'practice',
      continueLabel: 'Close',
    );
    if (!mounted) return;
    _loadBest();
    if (result != null && result.skipped) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Quiz for this topic is coming soon.')),
      );
    }
  }

  Future<void> _toggle(Map<String, dynamic> r) async {
    final newValue = r['done'] != true;
    // Tick dewar age 5 ta question. 80%-er niche holeo student "Mark as done" chapte pare.
    if (newValue) {
      final result = await QuizPage.run(
        context,
        title: r['title'] as String,
        topicIds: [r['topic_id'] as String],
        count: 5,
        kind: 'topic_verify',
        continueLabel: 'Mark as done',
      );
      _loadBest();
      if (result == null) return; // quiz bondho korle tick hobe na
      if (!mounted) return;
    }
    final isAdvanced = _adv.contains(r);
    setState(() {
      r['done'] = newValue;
      if (!isAdvanced) _pinned = r['group_no'] as int;
    });
    try {
      await supabase
          .from('student_plan')
          .update({
            'done': newValue,
            'done_at': newValue ? DateTime.now().toIso8601String() : null,
          })
          .eq('student_id', supabase.auth.currentUser!.id)
          .eq('topic_id', r['topic_id'] as String);
    } catch (e) {
      if (!mounted) return;
      setState(() => r['done'] = !newValue);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Could not save. Please try again.'),
            backgroundColor: Colors.redAccent),
      );
    }
  }

    Future<void> _startAdvanced() async {
    try {
      final uid = supabase.auth.currentUser!.id;
      final topics = await PlanService.topicsFor(uid, 'advanced');
      var knownIds = <String>{};
      if (topics.isNotEmpty) {
        if (!mounted) return;
        final picked = await runSkillFlow(
          context,
          fieldName: _fieldName,
          topics: topics,
          advanced: true,
          allowBack: true,
        );
        if (picked == null) return; // back chaple cancel
        knownIds = picked;
      }
      await PlanService.startAdvanced(uid, knownIds: knownIds);
      _pinned = null;
      _viewGroup = null;
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Something went wrong. Please try again.'),
            backgroundColor: Colors.redAccent),
      );
    }
  }

    //   Future<void> _switchField() async {
    // final uid = supabase.auth.currentUser!.id;
    // final fields = await PlanService.availableFields(uid);
    // final doneIds = {for (final f in _completed) f['id'] as String};
    // if (!mounted) return;
      Future<void> _switchField() async {
    final uid = supabase.auth.currentUser!.id;
    final fields = await PlanService.availableFields(uid);
    final doneIds = {for (final f in _completed) f['id'] as String};
    final prof = await supabase
        .from('student_profiles')
        .select('department, semester, cgpa')
        .eq('id', uid)
        .single();
    final areas =
        await PlanService.researchAreas(prof['department'] as String?);
    final allAreasDone =
        areas.isNotEmpty && areas.every((a) => doneIds.contains(a['id']));
    bool isDone(Map<String, dynamic> f) =>
        f['name'] == PlanService.researchFieldName
            ? (areas.isNotEmpty ? allAreasDone : doneIds.contains(f['id']))
            : doneIds.contains(f['id']);
    if (!mounted) return;
    // Notun field: age AI suggestion (student-er info/interest theke), na hole shob field list
    final mode = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Explore another field',
                  style: GoogleFonts.playfairDisplay(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white),
                ),
              ),
            ),
            ListTile(
              leading: Icon(Icons.auto_awesome, color: AppColors.accent),
              title: const Text('Suggest fields for me',
                  style: TextStyle(color: Colors.white)),
              subtitle: Text('Answer a few questions and get 5 matches',
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textSecondary)),
              onTap: () => Navigator.pop(ctx, 'ai'),
            ),
            ListTile(
              leading: Icon(Icons.list, color: AppColors.textSecondary),
              title: const Text('Browse all fields',
                  style: TextStyle(color: Colors.white)),
              subtitle: Text('Also open your completed fields',
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textSecondary)),
              onTap: () => Navigator.pop(ctx, 'all'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (mode == null) return;
    Map<String, dynamic>? aiPicked;
    if (mode == 'ai') {
      if (!mounted) return;
      const known = ['CSE', 'EEE', 'Civil', 'Architecture', 'Business'];
      final dep = prof['department'] as String?;
      final id = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => CareerQuizPage(
            department: known.contains(dep) ? dep! : 'Other',
            semester: prof['semester'] as int?,
            cgpa: prof['cgpa']?.toString(),
            excludeFieldId: _fieldId,
          ),
        ),
      );
      if (id == null) return; // student back chepe fire gese
      if (id == _fieldId) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This is already your current field.')),
        );
        return;
      }
      final row = await supabase
          .from('career_fields')
          .select('id, name')
          .eq('id', id)
          .maybeSingle();
      if (row == null) return;
      aiPicked = Map<String, dynamic>.from(row);
    }
    if (!mounted) return;
    final picked = aiPicked ?? await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.8),
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                  'Choose a new field',
                  style: GoogleFonts.playfairDisplay(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: _body(
                    'Tap a finished field to open it again, with all your ticks. Or start a new field.'),
              ),
              for (final f in fields)
                // ListTile(
                //   enabled: !doneIds.contains(f['id']), 
                //   title: Text(
                //     f['name'] as String,
                //     style: TextStyle(
                //         color: doneIds.contains(f['id'])
                //             ? AppColors.textSecondary
                //             : Colors.white),
                //   ),
                
                //   subtitle: f['name'] == PlanService.researchFieldName
                //       ? Text('Choose a research area',
                //           style: TextStyle(
                //               fontSize: 12, color: AppColors.textSecondary))
                //       : null,
                //   trailing: doneIds.contains(f['id'])
                //       ? const Text('Completed · Open',
                //           style: TextStyle(
                //               color: Color(0xFF7FD1A5),
                //               fontSize: 12,
                //               fontWeight: FontWeight.w600))
                //       : null,
                //   onTap: doneIds.contains(f['id'])
                //       ? null
                //       : () => Navigator.pop(ctx, f),
                // ),
                                ListTile(
                  enabled: true,
                  title: Text(
                    f['name'] as String,
                    style: TextStyle(
                        color: isDone(f)
                            ? AppColors.textSecondary
                            : Colors.white),
                  ),
                  subtitle: f['name'] == PlanService.researchFieldName
                      ? Text('Choose a research area',
                          style: TextStyle(
                              fontSize: 12, color: AppColors.textSecondary))
                      : null,
                  trailing: isDone(f)
                      ? const Text('Completed · Open',
                          style: TextStyle(
                              color: Color(0xFF7FD1A5),
                              fontSize: 12,
                              fontWeight: FontWeight.w600))
                      : null,
                  onTap: () => Navigator.pop(ctx, f),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null) return;
        var target = picked;
    if (picked['name'] == PlanService.researchFieldName) {
      // final p = await supabase
      //     .from('student_profiles')
      //     .select('department')
      //     .eq('id', uid)
      //     .single();
      // final areas =
      //     await PlanService.researchAreas(p['department'] as String?);
      
      if (areas.isNotEmpty) {
        if (!mounted) return;
        final area = await showModalBottomSheet<Map<String, dynamic>>(
          context: context,
          backgroundColor: AppColors.surface,
          isScrollControlled: true,
          builder: (ctx) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.8),
              child: ListView(
                shrinkWrap: true,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Choose your research area',
                      style: GoogleFonts.playfairDisplay(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.white),
                    ),
                  ),
                  for (final a in areas)
                    ListTile(
                      enabled: true,
                      title: Text(
                        (a['name'] as String).replaceFirst('Research: ', ''),
                        style: TextStyle(
                            color: doneIds.contains(a['id'])
                                ? AppColors.textSecondary
                                : Colors.white),
                      ),
                      trailing: doneIds.contains(a['id'])
                          ? const Text('Completed · Open',
                              style: TextStyle(
                                  color: Color(0xFF7FD1A5),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600))
                          : null,
                      onTap: () => Navigator.pop(ctx, a),
                    ),
                ],
              ),
            ),
          ),
        );
        if (area == null) return;
        target = area;
      }
    }
    // try {
    //   await PlanService.changeField(
    //       uid, target['id'] as String, target['name'] as String);
    //   _pinned = null;
    //   await _load();
    // } catch (e) {
    final oldId = _fieldId;
    final oldName = _fieldName;
    try {
      await PlanService.changeField(
          uid, target['id'] as String, target['name'] as String);

      if (await PlanService.needsSkillCheck(uid)) {
        final topics = await PlanService.topicsFor(uid, 'basic');
        if (topics.isNotEmpty) {
          if (!mounted) return;
          final known = await runSkillFlow(
            context,
            fieldName: target['name'] as String,
            topics: topics,
            allowBack: true,
          );
          if (known == null) {
            // Back chapa hoyeche: notun field-er plan muche ager field-e fire jao
            final ids = await supabase
                .from('roadmap_topics')
                .select('id')
                .eq('field_id', target['id'] as String);
            final topicIds = [for (final r in ids) r['id'] as String];
            if (topicIds.isNotEmpty) {
              await supabase
                  .from('student_plan')
                  .delete()
                  .eq('student_id', uid)
                  .inFilter('topic_id', topicIds);
            }
            if (oldId != null) {
              await PlanService.changeField(uid, oldId, oldName);
            }
            _pinned = null;
            await _load();
            return;
          }
          await PlanService.finishSkillCheck(uid, known);
        } else {
          await PlanService.finishSkillCheck(uid, {});
        }
      }
      _pinned = null;
      await _load();
    } catch (e) {
    
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Something went wrong. Please try again.'),
            backgroundColor: Colors.redAccent),
      );
    }
  }

  int? _currentGroup() {
    final groups = <int>{};
    for (final r in _basic) {
      final g = r['group_no'] as int;
      if (g >= 1 && r['done'] != true) groups.add(g);
    }
    if (groups.isEmpty) return null;
    return groups.reduce((a, b) => a < b ? a : b);
  }

  Widget _card({required Widget child, Color? borderColor}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor ?? AppColors.border),
      ),
      child: child,
    );
  }

  Widget _title(String text) => Text(
        text,
        style: GoogleFonts.playfairDisplay(
            fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white),
      );

  Widget _body(String text) => Text(
        text,
        style: TextStyle(
            fontSize: 13, height: 1.4, color: AppColors.textSecondary),
      );

  Widget _taskRow(Map<String, dynamic> r, {bool locked = false}) {
    final done = r['done'] == true;
    final best = _best[r['topic_id']];
    return InkWell(
      // done topic-e click korle best score + retake, na hole tick + verify quiz
      onTap: done ? () => _openTopic(r) : () => _toggle(r),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            GestureDetector(
              // pichoner step-e tick tola jabe na
              onTap: locked ? () => _openTopic(r) : () => _toggle(r),
              child: Icon(
                done ? Icons.check_box : Icons.check_box_outline_blank,
                color: done ? AppColors.accent : AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r['title'] as String,
                    style: TextStyle(
                      fontSize: 15,
                      color: done ? AppColors.textSecondary : Colors.white,
                      decoration: done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  if (best != null)
                    Text(_bestText(best),
                        style: TextStyle(
                            fontSize: 12,
                            color: best['score']! * 100 >= 80 * best['total']!
                                ? const Color(0xFF7FD1A5)
                                : AppColors.accent)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Practice quiz',
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.quiz_outlined,
                  size: 20, color: AppColors.textSecondary),
              onPressed: () => _practice(r),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ring(int percent) {
    return SizedBox(
      width: 148,
      height: 148,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: percent / 100,
              strokeWidth: 12,
              strokeCap: StrokeCap.round,
              backgroundColor: AppColors.pillActive,
              valueColor: AlwaysStoppedAnimation(AppColors.accent),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$percent%',
                style: GoogleFonts.playfairDisplay(
                    fontSize: 34,
                    fontWeight: FontWeight.w600,
                    color: Colors.white),
              ),
              Text('overall',
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: TextStyle(color: AppColors.textSecondary)),
            TextButton(onPressed: _load, child: const Text('Try again')),
          ],
        ),
      );
    }
    if (_basic.isEmpty && _adv.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _title(_fieldName.isEmpty ? 'No field selected' : _fieldName),
                const SizedBox(height: 8),
                _body(
                    'The roadmap for this field is coming soon. You can still open Resources and Profile.'),
              ],
            ),
          ),
        ],
      );
    }

    final advMode = _adv.isNotEmpty && !_viewBasic;
    // known topic gulo ring-er hishab theke baad, tai 0% theke shuru
    final overallList = (_adv.isNotEmpty ? _adv : _basic)
        .where((r) => r['known'] != true)
        .toList();
    final doneCount = overallList.where((r) => r['done'] == true).length;
    final overall = overallList.isEmpty
        ? 100
        : (doneCount * 100 / overallList.length).round();

    final curGroup = _currentGroup();
    final groupNos = <int>{
      for (final r in _basic)
        if ((r['group_no'] as int) >= 0) r['group_no'] as int
    }.toList()
      ..sort();
    // -1 = "Advanced · jegulo ager theke jantam" page (basic-er pore, advanced-er age)
    if (_adv.any((r) => r['known'] == true)) groupNos.add(-1);
    final fieldComplete = advMode
        ? _adv.every((r) => r['done'] == true)
        : (_basic.isNotEmpty && _basic.every((r) => r['done'] == true));
    final shown = advMode
        ? null
        : (_viewGroup ??
            _pinned ??
            curGroup ??
            (groupNos.isNotEmpty ? groupNos.last : null));
    final shownIdx = shown == null ? -1 : groupNos.indexOf(shown);
    // student shudhu current step porjonto jete pare (age-er gulo dekhte pare)
    final maxIdx = curGroup == null
        ? groupNos.length - 1
        : groupNos.indexOf(curGroup);
    final groupRows = advMode
        ? _adv.where((r) => r['known'] != true).toList()
        : (shown == null
            ? <Map<String, dynamic>>[]
            : (shown == -1
                ? _adv.where((r) => r['known'] == true).toList()
                : _basic.where((r) => r['group_no'] == shown).toList()));
    final groupDone = groupRows.isNotEmpty &&
        groupRows.every((r) => r['done'] == true);
    final groupDoneCount = groupRows.where((r) => r['done'] == true).length;

    final showContinue =
        !advMode && groupDone && curGroup != null && _viewGroup == null;
    final basicComplete = !advMode &&
        !_viewBasic &&
        _basic.isNotEmpty &&
        _basic.every((r) => r['done'] == true);
    final advComplete = advMode && _adv.every((r) => r['done'] == true);
    void openPrevious() => setState(() {
          _viewBasic = true;
          _viewGroup = groupNos.isNotEmpty ? groupNos.last : null;
          _pinned = null;
        });

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.heroTop, AppColors.heroBottom],
            ),
          ),
          child: Column(
            children: [
              Text('Your career goal',
                  style: TextStyle(
                      fontSize: 13, color: AppColors.textSecondary)),
              const SizedBox(height: 4),
              Text(
                _fieldName,
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: Colors.white),
              ),
              const SizedBox(height: 16),
              _ring(overall),
            ],
          ),
        ),
        if (groupRows.isNotEmpty) ...[
          const SizedBox(height: 16),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _title(advMode
                    ? 'Advanced topics'
                    : (shown == -1
                        ? 'Advanced · Topics you already knew'
                        : shown == 0
                        ? 'Basic · Topics you already knew'
                        : (curGroup == null || _viewGroup != null)
                            ? 'Basic · Step $shown (completed)'
                            : 'Basic · Step $shown (current)')),
                const SizedBox(height: 4),
                _body(advMode
                    ? 'Work through these at your own pace. No deadline. $groupDoneCount of ${groupRows.length} done.'
                    : _viewBasic
                        ? 'Your finished basic topics. Tap a topic to see your best score or retake its quiz.'
                        : 'Tick each topic when you finish it. Finish them all to unlock the next topics. $groupDoneCount of ${groupRows.length} done.'),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: groupDoneCount / groupRows.length,
                    minHeight: 8,
                    backgroundColor: AppColors.bg,
                    valueColor: AlwaysStoppedAnimation(AppColors.accent),
                  ),
                ),
                const SizedBox(height: 6),
                for (final r in groupRows)
                  _taskRow(r,
                      locked: _viewBasic || _viewGroup != null || fieldComplete),
              ],
            ),
          ),
        ],
        if (advMode && groupNos.isNotEmpty && !advComplete) ...[
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: openPrevious,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              side: BorderSide(color: AppColors.border),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text('Previous topics',
                style: TextStyle(color: Colors.white)),
          ),
        ],
        if (!advMode && groupNos.length > 1 && shownIdx >= 0) ...[
          const SizedBox(height: 16),
          Text('Jump to step',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i <= maxIdx; i++)
                ChoiceChip(
                  label: Text(groupNos[i] == -1
                      ? 'Adv. known'
                      : groupNos[i] == 0
                          ? 'Known'
                          : 'Step ${groupNos[i]}'),
                  selected: groupNos[i] == shown,
                  onSelected: (_) => setState(() {
                    final n = groupNos[i];
                    _viewGroup = n == curGroup ? null : n;
                    if (n == curGroup) _pinned = null;
                  }),
                ),
            ],
          ),
        ],
        if (!advMode &&
            !basicComplete &&
            !showContinue &&
            shownIdx >= 0 &&
            (shownIdx > 0 || shownIdx < maxIdx)) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              if (shownIdx > 0)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() {
                      _viewGroup = groupNos[shownIdx - 1];
                    }),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      side: BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Previous topics',
                        style: TextStyle(color: Colors.white)),
                  ),
                ),
              if (shownIdx > 0 && shownIdx < maxIdx) const SizedBox(width: 10),
              if (shownIdx < maxIdx)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() {
                      final n = groupNos[shownIdx + 1];
                      _viewGroup = n == curGroup ? null : n;
                      if (n == curGroup) _pinned = null;
                    }),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      side: BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(
                        groupNos[shownIdx + 1] == curGroup
                            ? 'Back to current topics'
                            : 'Next topics',
                        style: const TextStyle(color: Colors.white)),
                  ),
                ),
            ],
          ),
        ],
        if (_viewBasic) ...[
          const SizedBox(height: 12),
          GoldButton(
            label: 'Back to current page',
            loading: false,
            onPressed: () => setState(() {
              _viewBasic = false;
              _viewGroup = null;
              _pinned = null;
            }),
          ),
        ],
        if (showContinue) ...[
          const SizedBox(height: 16),
          _card(
            borderColor: AppColors.accent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _title('Step complete'),
                const SizedBox(height: 6),
                _body('Well done. Your next topics are ready.'),
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (shownIdx > 0) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setState(() {
                            _viewGroup = groupNos[shownIdx - 1];
                          }),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                            side: BorderSide(color: AppColors.border),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text('Previous topics',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: GoldButton(
                        label: 'Continue to next topics',
                        loading: false,
                        onPressed: () => setState(() {
                          _pinned = null;
                          _viewGroup = null;
                        }),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        if (basicComplete) ...[
          const SizedBox(height: 16),
          _card(
            borderColor: AppColors.accent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _title('Congratulations!'),
                const SizedBox(height: 6),
                _body(
                    'You finished your $_fieldName roadmap. What would you like to do next?'),
                const SizedBox(height: 14),
                if (_hasAdvancedTopics) ...[
                  GoldButton(
                    label: 'Go deeper',
                    loading: false,
                    onPressed: _startAdvanced,
                  ),
                  const SizedBox(height: 10),
                ],
                if (_basic.isNotEmpty) ...[
                  OutlinedButton(
                    onPressed: openPrevious,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      side: BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Previous topics',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(height: 10),
                ],
                 OutlinedButton(
                  onPressed: _switchField,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    side: BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Explore another field',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 8),
                _body('Your progress in this field stays saved.'),
              ],
            ),
          ),
        ],
        if (advComplete) ...[
          const SizedBox(height: 16),
          _card(
            borderColor: AppColors.accent,
            child: Column(
              children: [
                const Icon(Icons.emoji_events_outlined,
                    size: 32, color: Color(0xFFE0A458)),
                const SizedBox(height: 8),
                Text(
                  'Congratulations!',
                  style: GoogleFonts.playfairDisplay(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: Colors.white),
                ),
                const SizedBox(height: 6),
                Text(
                  'You completed the advanced roadmap. Great work, you are ready for the next chapter of your career.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                GoldButton(
                  label: 'Explore another field',
                  loading: false,
                  onPressed: _switchField,
                ),
                if (groupNos.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: openPrevious,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      side: BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Previous topics',
                        style: TextStyle(color: Colors.white)),
                  ),
                ],
              ],
            ),
          ),
        ],
    
      ],
    );
  }
}