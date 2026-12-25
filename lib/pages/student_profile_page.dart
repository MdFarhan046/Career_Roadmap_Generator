import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart';
import '../services/plan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_dropdown.dart';
import '../widgets/app_text_field.dart';
import '../widgets/gold_button.dart';
import '../widgets/hero_card.dart';
import 'career_quiz_page.dart';
import 'home_page.dart';
import 'skill_flow.dart';

class StudentProfilePage extends StatefulWidget {
  const StudentProfilePage({super.key});

  @override
  State<StudentProfilePage> createState() => _StudentProfilePageState();
}

class _StudentProfilePageState extends State<StudentProfilePage> {
  static const _departments = [
    'CSE',
    'EEE',
    'Civil',
    'Architecture',
    'Business',
    'Other',
  ];

  final _formKey = GlobalKey<FormState>();
  final _universityController = TextEditingController();
  final _otherDeptController = TextEditingController();
  final _cgpaController = TextEditingController();

  String? _department;
  int? _semester;
  String? _fieldId;
  String? _areaId;
  List<Map<String, dynamic>> _fields = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadFields();
  }

  @override
  void dispose() {
    _universityController.dispose();
    _otherDeptController.dispose();
    _cgpaController.dispose();
    super.dispose();
  }

  Future<void> _loadFields() async {
    try {
      final rows = await supabase
          .from('career_fields')
          .select('id, name, department, kind')
          .order('name');
      if (!mounted) return;
      setState(() => _fields = List<Map<String, dynamic>>.from(rows));
    } catch (_) {
      _showMessage('Could not load career fields.');
    }
  }

  // List<Map<String, dynamic>> get _visibleFields {
  //   if (_department == null) return [];
  //   if (_department == 'Other') return _fields;
  //   return _fields
  //       .where((f) =>
  //           f['department'] == _department || f['department'] == 'All')
  //       .toList();
  // }
    List<Map<String, dynamic>> get _visibleFields {
    if (_department == null) return [];
    final normal = _fields.where((f) => f['kind'] != 'research_area');
    if (_department == 'Other') return normal.toList();
    return normal
        .where((f) =>
            f['department'] == _department || f['department'] == 'All')
        .toList();
  }

  List<Map<String, dynamic>> get _visibleAreas {
    if (_department == null) return [];
    final areas = _fields.where((f) => f['kind'] == 'research_area');
    if (_department == 'Other') return areas.toList();
    return areas.where((f) => f['department'] == _department).toList();
  }

  bool get _needsArea =>
      _visibleAreas.isNotEmpty &&
      _fields.any((f) =>
          f['id'] == _fieldId && f['name'] == PlanService.researchFieldName);

  Future<void> _suggest() async {
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => CareerQuizPage(
          department: _department ?? '',
          semester: _semester,
          cgpa: _cgpaController.text.trim().isEmpty
              ? null
              : _cgpaController.text.trim(),
        ),
      ),
    );
    if (id == null || !mounted) return;
    // shudhu ei department-er visible field hole set koro
    if (_visibleFields.any((f) => f['id'] == id)) {
      setState(() {
        _fieldId = id;
        _areaId = null;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    // field select kora na thakle age AI suggestion proshno-gulo dekhao
    if (_fieldId == null) {
      await _suggest();
      if (_fieldId == null) return; // student kono field choose kore nai
      if (_needsArea) return; // research area baki: select kore abar tap korbe
    }
    setState(() => _loading = true);
    try {
      final uid = supabase.auth.currentUser!.id;
      final dept = _department == 'Other'
          ? _otherDeptController.text.trim()
          : _department;
      final cgpaText = _cgpaController.text.trim();
            final fieldId = _needsArea ? _areaId : _fieldId;
      final fieldName =
          _fields.firstWhere((f) => f['id'] == fieldId)['name'] as String;

      await supabase.from('student_profiles').upsert({
        'id': uid,
        'department': dept,
        'semester': _semester,
        'cgpa': cgpaText.isEmpty ? null : double.parse(cgpaText),
        'university': _universityController.text.trim(),
        'field_id': fieldId,
        'career_goal': fieldName,
        'updated_at': DateTime.now().toIso8601String(),
        'skill_checked': false,
      });
     // await PlanService.generatePlan(uid, resetAll: true);
           // 1) puro plan reset kore sob topic fresh banano
      // await PlanService.generatePlan(uid, resetAll: true);

      // // 2) student kon topic gulo jane, seta jiggesh kora
      // final topics = await PlanService.topicsFor(uid, 'basic');
      // if (topics.isNotEmpty) {
      //   if (!mounted) return;
      //   final known = await Navigator.of(context).push<Set<String>>(
      //     MaterialPageRoute(
      //       builder: (_) =>
      //           SkillCheckPage(fieldName: fieldName, topics: topics),
      //     ),
      //   );
      //   if (known != null && known.isNotEmpty) {
      //     // 3) known topic done hishebe save, tarpor baki gulo abar bhag
      //     await PlanService.saveKnown(uid, known);
      //     await PlanService.generatePlan(uid);
      //   }
      // }
            // 1) puro plan reset kore sob topic fresh banano
      await PlanService.generatePlan(uid, resetAll: true);

      // 2) kon topic gulo jane, seta jiggesh kora
      final topics = await PlanService.topicsFor(uid, 'basic');
      if (topics.isEmpty) {
        await PlanService.finishSkillCheck(uid, {});
      } else {
        if (!mounted) return;
        // final known = await Navigator.of(context).push<Set<String>>(
        //   MaterialPageRoute(
        //     builder: (_) =>
        //         SkillCheckPage(fieldName: fieldName, topics: topics),
        //   ),
        // );
        // await PlanService.finishSkillCheck(uid, known ?? {});
        final known = await runSkillFlow(
          context,
          fieldName: fieldName,
          topics: topics,
          allowBack: true,
        );
        if (known == null) return; // back chapa hoyeche: form-e thako, check shesh hoy ni
        await PlanService.finishSkillCheck(uid, known);
      }

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomePage()),
        (route) => false,
      );
    } on PostgrestException catch (e) {
      _showMessage(e.message);
    } catch (e) {
      _showMessage('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.redAccent),
    );
  }

  @override
  Widget build(BuildContext context) {
    // ignore: unused_local_variable
    final visible = _visibleFields;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const HeroCard(headline: 'Tell us about\nyour studies.'),
              const SizedBox(height: 28),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextField(
                        controller: _universityController,
                        label: 'University',
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Please enter your university'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      AppDropdown<String>(
                        label: 'Department',
                        value: _department,
                        items: [
                          for (final d in _departments)
                            DropdownMenuItem(value: d, child: Text(d)),
                        ],
                         onChanged: (v) => setState(() {
                          _department = v;
                          _areaId = null;
                          if (!_visibleFields
                              .any((f) => f['id'] == _fieldId)) {
                            _fieldId = null;
                          }
                        }),
                        validator: (v) =>
                            v == null ? 'Please select your department' : null,
                      ),
                      if (_department == 'Other') ...[
                        const SizedBox(height: 16),
                        AppTextField(
                          controller: _otherDeptController,
                          label: 'Your department',
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Please enter your department'
                              : null,
                        ),
                      ],
                      const SizedBox(height: 16),
                      AppDropdown<int>(
                        label: 'Current semester',
                        value: _semester,
                        items: [
                          for (var s = 1; s <= 8; s++)
                            DropdownMenuItem(
                                value: s, child: Text('Semester $s')),
                        ],
                        onChanged: (v) => setState(() => _semester = v),
                        validator: (v) =>
                            v == null ? 'Please select your semester' : null,
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        controller: _cgpaController,
                        label: 'CGPA (optional)',
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          final n = double.tryParse(v.trim());
                          if (n == null || n < 0 || n > 4) {
                            return 'CGPA must be between 0 and 4';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      // Career field manual select nai: AI student-er info theke suggest kore
                      if (_fieldId != null && _needsArea)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.accent),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.auto_awesome, size: 18),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Your field: ${_fields.firstWhere((f) => f['id'] == _fieldId, orElse: () => {'name': ''})['name']}',
                                ),
                              ),
                              TextButton(
                                onPressed: _suggest,
                                child: const Text('Change'),
                              ),
                            ],
                          ),
                        ),
                                            if (_needsArea) ...[
                        const SizedBox(height: 16),
                        AppDropdown<String>(
                          label: 'Research area',
                          value: _areaId,
                          items: [
                            for (final a in _visibleAreas)
                              DropdownMenuItem(
                                value: a['id'] as String,
                                child: Text(
                                    (a['name'] as String)
                                        .replaceFirst('Research: ', ''),
                                    overflow: TextOverflow.ellipsis),
                              ),
                          ],
                          onChanged: (v) => setState(() => _areaId = v),
                          validator: (v) => v == null
                              ? 'Please select a research area'
                              : null,
                        ),
                      ],
                      if (_department == null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6, left: 4),
                          child: Text('Select your department first.',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary)),
                        ),
                      const SizedBox(height: 28),
                      GoldButton(
                        label: _fieldId == null ? 'Find my career field' : 'Create my roadmap',
                        loading: _loading,
                        onPressed: _save,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}