import 'package:flutter/material.dart';
import 'quiz_page.dart';
import 'skill_check_page.dart';

/// Skill check (tick) -> Quiz (minimum 10 ta question) -> final "known" set.
///
/// - Student je topic-e bhul koreche, segulo "known" theke bad jay (plan-e fire ashe).
/// - Quiz-e 80%-er niche holeo student continue korte pare ("Create my plan").
/// - Tick kora topic-er quiz ekhono toiri na thakle (5-er kom question) quiz skip hoy,
///   ager moto tick kora shob topic "known" thake.
/// - Return: final known set. null = student back chepe cancel korechhe (shudhu allowBack: true hole).
Future<Set<String>?> runSkillFlow(
  BuildContext context, {
  required String fieldName,
  required List<Map<String, dynamic>> topics,
  bool advanced = false,
  bool allowBack = false,
}) async {
  while (true) {
    final known = await Navigator.of(context).push<Set<String>>(
      MaterialPageRoute(
        builder: (_) => SkillCheckPage(
          fieldName: fieldName,
          topics: topics,
          advanced: advanced,
          allowBack: allowBack,
        ),
      ),
    );
    if (known == null) return null; // skill check theke back
    if (known.isEmpty) return known; // "I'm a beginner": quiz lage na
    if (!context.mounted) return null;

    final count = (known.length * 2).clamp(10, 20).toInt();
    final result = await QuizPage.run(
      context,
      title: advanced ? 'Advanced quiz' : 'Skill check quiz',
      topicIds: known.toList(),
      count: count,
      kind: 'skill_check',
      continueLabel: advanced ? 'Start advanced roadmap' : 'Create my plan',
      offerChoices: true,
    );
    if (result == null) continue; // quiz theke back: abar skill check dekhao
    if (result.skipped) return known; // quiz toiri nai
    if (result.choice == 'keep') return known; // "I don't need this": shob ticked topic known
    return known.difference(result.wrongTopicIds); // 'study' ba pass: bhul topic plan-e fire
  }
}
