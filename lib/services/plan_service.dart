import 'package:supabase_flutter/supabase_flutter.dart';

class PlanService {
  static final _db = Supabase.instance.client;

  
  static const int maxPerGroup = 5;

 
  static Future<bool> generatePlan(String uid, {bool resetAll = false}) async {
    final profile = await _db
        .from('student_profiles')
        .select('semester, field_id')
        .eq('id', uid)
        .single();
    final fieldId = profile['field_id'] as String?;
    final semester = (profile['semester'] as num?)?.toInt() ?? 1;
    if (fieldId == null) return false;

    if (resetAll) {
      await _db.from('student_plan').delete().eq('student_id', uid);
    }

    final topics = await _db
        .from('roadmap_topics')
        .select('id, order_no, is_core')
        .eq('field_id', fieldId)
        .eq('level', 'basic')
        .order('order_no');
    if (topics.isEmpty) return false;

    final basicIds = [for (final t in topics) t['id'] as String];

    final existing = await _db
        .from('student_plan')
        .select('topic_id, done')
        .eq('student_id', uid)
        .inFilter('topic_id', basicIds);
    final doneIds = <String>{
      for (final r in existing)
        if (r['done'] == true) r['topic_id'] as String
    };

    await _db
        .from('student_plan')
        .delete()
        .eq('student_id', uid)
        .eq('done', false)
        .inFilter('topic_id', basicIds);
    await _db
        .from('student_plan')
        .update({'group_no': 0})
        .eq('student_id', uid)
        .eq('done', true)
        .inFilter('topic_id', basicIds);

    var remaining = [
      for (final t in topics)
        if (!doneIds.contains(t['id'])) t
    ];
    if (remaining.isEmpty) return true;

    final left = (9 - semester).clamp(1, 8); // current semester counts
    if ((remaining.length / left).ceil() > maxPerGroup) {
      final core = remaining.where((t) => t['is_core'] == true).toList();
      if (core.isNotEmpty) remaining = core;
    }

    final base = remaining.length ~/ left;
    final extra = remaining.length % left;
    final rows = <Map<String, dynamic>>[];
    var index = 0;
    for (var g = 0; g < left && index < remaining.length; g++) {
      final size = base + (g < extra ? 1 : 0);
      for (var k = 0; k < size; k++) {
        rows.add({
          'student_id': uid,
          'topic_id': remaining[index]['id'],
          'group_no': g + 1,
          'done': false,
        });
        index++;
      }
    }
    if (rows.isNotEmpty) await _db.from('student_plan').insert(rows);
    return true;
  }

   
  static Future<List<Map<String, dynamic>>> availableFields(String uid) async {
    final p = await _db
        .from('student_profiles')
        .select('department')
        .eq('id', uid)
        .single();
    final dept = p['department'] as String?;
       final rows = await _db
        .from('career_fields')
        .select('id, name, department')
        .neq('kind', 'research_area')
        .order('name');
    final all = List<Map<String, dynamic>>.from(rows);
    const known = ['CSE', 'EEE', 'Civil', 'Architecture', 'Business'];
    if (dept == null || !known.contains(dept)) return all;
    return all
        .where((f) => f['department'] == dept || f['department'] == 'All')
        .toList();
  }


    static Future<void> changeField(
      String uid, String fieldId, String fieldName) async {
    final has = await _db
        .from('student_plan')
        .select('topic_id, roadmap_topics!inner(field_id)')
        .eq('student_id', uid)
        .eq('roadmap_topics.field_id', fieldId)
        .limit(1);
    final isNew = has.isEmpty;
    await _db.from('student_profiles').update({
      'field_id': fieldId,
      'career_goal': fieldName,
      'skill_checked': !isNew,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', uid);
    await generatePlan(uid);
  }

  static Future<bool> hasAdvanced(String uid) async {
    final p = await _db
        .from('student_profiles')
        .select('field_id')
        .eq('id', uid)
        .single();
    final fieldId = p['field_id'];
    if (fieldId == null) return false;
    final r = await _db
        .from('roadmap_topics')
        .select('id')
        .eq('field_id', fieldId as Object)
        .eq('level', 'advanced')
        .limit(1);
    return r.isNotEmpty;
  }

  
  // static Future<void> startAdvanced(String uid) async {
  //   final p = await _db
  //       .from('student_profiles')
  //       .select('field_id')
  //       .eq('id', uid)
  //       .single();
  //   final fieldId = p['field_id'];
  //   if (fieldId == null) return;
  //   final topics = await _db
  //       .from('roadmap_topics')
  //       .select('id')
  //       .eq('field_id', fieldId as Object)
  //       .eq('level', 'advanced')
  //       .order('order_no');
  //   if (topics.isEmpty) return;
  //   await _db.from('student_plan').upsert([
  //     for (final t in topics)
  //       {
  //         'student_id': uid,
  //         'topic_id': t['id'],
  //         'group_no': 1,
  //         'done': false,
  //       }
  //   ], onConflict: 'student_id,topic_id');
  // }

    static Future<void> startAdvanced(String uid,
      {Set<String> knownIds = const {}}) async {
    final p = await _db
        .from('student_profiles')
        .select('field_id')
        .eq('id', uid)
        .single();
    final fieldId = p['field_id'];
    if (fieldId == null) return;
    final topics = await _db
        .from('roadmap_topics')
        .select('id')
        .eq('field_id', fieldId as Object)
        .eq('level', 'advanced')
        .order('order_no');
    if (topics.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    await _db.from('student_plan').upsert([
      for (final t in topics)
        if (knownIds.contains(t['id']))
          {
            'student_id': uid,
            'topic_id': t['id'],
            'group_no': 0,
            'done': true,
            'known': true,
            'done_at': now,
          }
        else
          {
            'student_id': uid,
            'topic_id': t['id'],
            'group_no': 1,
            'done': false,
          }
    ], onConflict: 'student_id,topic_id');
  }

  /// Skill check screen-er jonno topic list (level: 'basic' ba 'advanced')
  static Future<List<Map<String, dynamic>>> topicsFor(
      String uid, String level) async {
    final p = await _db
        .from('student_profiles')
        .select('field_id')
        .eq('id', uid)
        .single();
    final fieldId = p['field_id'];
    if (fieldId == null) return [];
    final rows = await _db
        .from('roadmap_topics')
        .select('id, title')
        .eq('field_id', fieldId as Object)
        .eq('level', level)
        .order('order_no');
    return List<Map<String, dynamic>>.from(rows);
  }

  /// Student je topic gulo jane, segulo done + known hishebe save hoy
  static Future<void> saveKnown(String uid, Iterable<String> topicIds) async {
    if (topicIds.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    await _db.from('student_plan').upsert([
      for (final id in topicIds)
        {
          'student_id': uid,
          'topic_id': id,
          'group_no': 0,
          'done': true,
          'known': true,
          'done_at': now,
        }
    ], onConflict: 'student_id,topic_id');
  }
    /// Skill check ekhono baki ache kina
  static Future<bool> needsSkillCheck(String uid) async {
    final p = await _db
        .from('student_profiles')
        .select('field_id, skill_checked')
        .eq('id', uid)
        .single();
    return p['field_id'] != null && p['skill_checked'] == false;
  }

  /// Known topic save + baki bhag + "skill check sesh" mark kora
  static Future<void> finishSkillCheck(
      String uid, Iterable<String> knownIds) async {
    await saveKnown(uid, knownIds);
    await generatePlan(uid);
    await _db
        .from('student_profiles')
        .update({'skill_checked': true}).eq('id', uid);
  }
    /// Je field gulo puro (basic + advanced) sesh, tar id
  // static Future<Set<String>> completedFieldIds(String uid) async {
  //   final rows = await _db
  //       .from('student_plan')
  //       .select('done, roadmap_topics(field_id, level)')
  //       .eq('student_id', uid);
  //   final advRows =
  //       await _db.from('roadmap_topics').select('field_id').eq('level', 'advanced');
  //   final hasAdv = {for (final r in advRows) r['field_id'] as String};

  //   final basic = <String, List<bool>>{};
  //   final adv = <String, List<bool>>{};
  //   for (final r in rows) {
  //     final t = r['roadmap_topics'] as Map<String, dynamic>?;
  //     if (t == null) continue;
  //     final fid = t['field_id'] as String;
  //     final target = t['level'] == 'advanced' ? adv : basic;
  //     (target[fid] ??= []).add(r['done'] == true);
  //   }
  //   final result = <String>{};
  //   for (final fid in basic.keys) {
  //     if (!basic[fid]!.every((d) => d)) continue;
  //     if (hasAdv.contains(fid)) {
  //       final a = adv[fid];
  //       if (a == null || !a.every((d) => d)) continue;
  //     }
  //     result.add(fid);
  //   }
  //   return result;
  // }
    /// Je field gulo sesh: basic sesh, ar advanced shuru korle seta-o sesh
  static Future<Set<String>> completedFieldIds(String uid) async {
    final rows = await _db
        .from('student_plan')
        .select('done, roadmap_topics(field_id, level)')
        .eq('student_id', uid);

    final basic = <String, List<bool>>{};
    final adv = <String, List<bool>>{};
    for (final r in rows) {
      final t = r['roadmap_topics'] as Map<String, dynamic>?;
      if (t == null) continue;
      final fid = t['field_id'] as String;
      final target = t['level'] == 'advanced' ? adv : basic;
      (target[fid] ??= []).add(r['done'] == true);
    }
    final result = <String>{};
    for (final fid in basic.keys) {
      if (!basic[fid]!.every((d) => d)) continue;
      final a = adv[fid];
      if (a != null && !a.every((d) => d)) continue; // advanced cholche
      result.add(fid);
    }
    return result;
  }

  static Future<List<Map<String, dynamic>>> completedFields(String uid) async {
    final ids = await completedFieldIds(uid);
    if (ids.isEmpty) return [];
    final rows = await _db
        .from('career_fields')
        .select('id, name')
        .inFilter('id', ids.toList())
        .order('name');
    return List<Map<String, dynamic>>.from(rows);
  }
    static const researchFieldName = 'Research & Higher Studies';

  /// Student-er department onujayi Research area gulo
  static Future<List<Map<String, dynamic>>> researchAreas(String? dept) async {
    final rows = await _db
        .from('career_fields')
        .select('id, name, department')
        .eq('kind', 'research_area')
        .order('name');
    final all = List<Map<String, dynamic>>.from(rows);
    const known = ['CSE', 'EEE', 'Civil', 'Architecture', 'Business'];
    if (dept == null || !known.contains(dept)) return all;
    return all.where((f) => f['department'] == dept).toList();
  }
}