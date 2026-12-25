import '../main.dart';

class QuizQuestion {
  final String id;
  final String topicId;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final String topicTitle;

  const QuizQuestion({
    required this.id,
    required this.topicId,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    this.topicTitle = '',
  });

  factory QuizQuestion.fromMap(Map<String, dynamic> m) => QuizQuestion(
        id: m['id'] as String,
        topicId: m['topic_id'] as String,
        question: m['question'] as String,
        options: [for (final o in (m['options'] as List)) o.toString()],
        correctIndex: (m['correct_index'] as num).toInt(),
        explanation: (m['explanation'] ?? '') as String,
        topicTitle: ((m['roadmap_topics'] as Map?)?['title'] ?? '') as String,
      );
}

class QuizService {
  /// Er cheye kom question thakle quiz dekhano hoy na (topic-er quiz ekhono toiri hoyni).
  static const minQuestions = 5;

  /// Topic gulo theke [count] ta random question. Ek-er beshi topic hole shob
  /// topic theke shoman bhabe neya hoy.
  static Future<List<QuizQuestion>> questionsFor(
      List<String> topicIds, int count) async {
    if (topicIds.isEmpty) return [];
    // Topic-er naam anar jonno join; join fail korle (FK nai) naam chhara-i cholbe.
    List<dynamic> rows;
    try {
      rows = await supabase
          .from('quiz_questions')
          .select(
              'id, topic_id, question, options, correct_index, explanation, roadmap_topics(title)')
          .inFilter('topic_id', topicIds);
    } catch (_) {
      rows = await supabase
          .from('quiz_questions')
          .select('id, topic_id, question, options, correct_index, explanation')
          .inFilter('topic_id', topicIds);
      try {
        final t = await supabase
            .from('roadmap_topics')
            .select('id, title')
            .inFilter('id', topicIds);
        final titles = {for (final x in t) x['id'] as String: x['title']};
        rows = [
          for (final r in rows)
            {
              ...Map<String, dynamic>.from(r as Map),
              'roadmap_topics': {'title': titles[r['topic_id']] ?? ''},
            }
        ];
      } catch (_) {}
    }

    final byTopic = <String, List<QuizQuestion>>{};
    for (final r in rows) {
      final q = QuizQuestion.fromMap(r);
      (byTopic[q.topicId] ??= []).add(q);
    }
    final lists = byTopic.values.toList()..shuffle();
    for (final l in lists) {
      l.shuffle();
    }

    final picked = <QuizQuestion>[];
    var round = 0;
    while (picked.length < count) {
      var added = false;
      for (final l in lists) {
        if (round < l.length && picked.length < count) {
          picked.add(l[round]);
          added = true;
        }
      }
      if (!added) break;
      round++;
    }
    picked.shuffle();
    return picked;
  }

  /// Topic-wise sobcheye bhalo score (topic_verify + practice). {topicId: {score, total}}
  static Future<Map<String, Map<String, int>>> bestScores(
      List<String> topicIds) async {
    final out = <String, Map<String, int>>{};
    if (topicIds.isEmpty) return out;
    try {
      final rows = await supabase
          .from('quiz_attempts')
          .select('topic_id, score, total')
          .inFilter('topic_id', topicIds)
          .inFilter('kind', ['topic_verify', 'practice']);
      for (final r in rows) {
        final id = r['topic_id'] as String;
        final s = (r['score'] as num).toInt();
        final t = (r['total'] as num).toInt();
        if (t <= 0) continue;
        final cur = out[id];
        // s/t > cur.score/cur.total
        if (cur == null || s * cur['total']! > cur['score']! * t) {
          out[id] = {'score': s, 'total': t};
        }
      }
    } catch (_) {}
    return out;
  }

  /// Attempt save kora (fail korleo quiz atke na).
  /// Topic quiz-e (topic_verify / practice) ager best-er cheye beshi hole-i save hoy,
  /// kom ba shoman hole save hoy na.
  static Future<void> saveAttempt({
    required String topicId,
    required String kind, // 'topic_verify' | 'practice' | 'skill_check'
    required int score,
    required int total,
    required bool passed,
    required List<Map<String, dynamic>> answers,
  }) async {
    try {
      if (kind != 'skill_check') {
        final best = (await bestScores([topicId]))[topicId];
        if (best != null && score * best['total']! <= best['score']! * total) {
          return; // ager score-er cheye beshi na, save korbo na
        }
      }
      await supabase.from('quiz_attempts').insert({
        'topic_id': topicId,
        'kind': kind,
        'score': score,
        'total': total,
        'passed': passed,
        'answers': answers,
      });
    } catch (_) {}
  }
}
