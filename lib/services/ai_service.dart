import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart';

class ScorePart {
  final String label;
  final int pts;
  final int max;
  const ScorePart(this.label, this.pts, this.max);
}

class FieldSuggestion {
  final String fieldId;
  final String name;
  final int match;
  final String reason;
  final List<ScorePart> breakdown;
  const FieldSuggestion(
      {required this.fieldId,
      required this.name,
      required this.match,
      required this.reason,
      this.breakdown = const []});
}

class AiService {
  static String _errorOf(FunctionException e) {
    final d = e.details;
    return (d is Map && d['message'] is String)
        ? d['message'] as String
        : 'Something went wrong. Please try again.';
  }

  /// Quiz-er bhul answer-er "Explain more". (text, error) -- ekta null thakbe.
  static Future<({String? text, String? error})> explain(
      String questionId, int? chosenIndex) async {
    try {
      final res = await supabase.functions.invoke('ai-help', body: {
        'mode': 'explain',
        'questionId': questionId,
        'chosenIndex': chosenIndex,
      });
      final data = res.data;
      if (data is Map && data['text'] is String) {
        return (text: data['text'] as String, error: null);
      }
      return (text: null, error: 'Could not get an explanation.');
    } on FunctionException catch (e) {
      return (text: null, error: _errorOf(e));
    } catch (_) {
      return (
        text: null,
        error: 'Could not get an explanation. Check your internet.'
      );
    }
  }

  /// Student-er answer dekhe career field suggest. (list, error) -- ekta null thakbe.
  static Future<({List<FieldSuggestion>? items, String? id, String? error})>
      suggestFields({
    required String department,
    int? semester,
    String? cgpa,
    String? excludeFieldId,
    required Map<String, dynamic> answers,
  }) async {
    try {
      final res = await supabase.functions.invoke('ai-help', body: {
        'mode': 'suggest',
        'department': department,
        'semester': semester,
        'cgpa': cgpa,
        'excludeFieldId': excludeFieldId,
        'answers': answers,
      });
      final data = res.data;
      if (data is Map && data['suggestions'] is List) {
        final items = [
          for (final s in data['suggestions'] as List)
            FieldSuggestion(
              fieldId: s['fieldId'] as String,
              name: s['name'] as String,
              match: (s['match'] as num).toInt(),
              reason: (s['reason'] ?? '') as String,
              breakdown: [
                for (final b in (s['breakdown'] as List? ?? const []))
                  ScorePart((b['label'] ?? '') as String,
                      (b['pts'] as num).toInt(), (b['max'] as num).toInt())
              ],
            )
        ];
        if (items.isNotEmpty) {
          return (items: items, id: data['suggestionId'] as String?, error: null);
        }
      }
      return (items: null, id: null, error: 'Could not get suggestions.');
    } on FunctionException catch (e) {
      return (items: null, id: null, error: _errorOf(e));
    } catch (_) {
      return (
        items: null,
        id: null,
        error: 'Could not get suggestions. Check your internet.'
      );
    }
  }

  /// Student kon field choose korlo (rank 1 = prothom suggestion). Fail holeo kono somossha nai.
  static Future<void> logChoice(
      String? suggestionId, String fieldId, int rank) async {
    if (suggestionId == null) return;
    try {
      await supabase.from('career_suggestions').update({
        'chosen_field_id': fieldId,
        'chosen_rank': rank,
        'chosen_at': DateTime.now().toIso8601String(),
      }).eq('id', suggestionId);
    } catch (_) {}
  }
}
