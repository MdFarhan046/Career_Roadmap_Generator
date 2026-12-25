import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../main.dart';
import '../theme/app_theme.dart';

class ResourcesTab extends StatefulWidget {
  const ResourcesTab({super.key});

  @override
  State<ResourcesTab> createState() => _ResourcesTabState();
}

class _ResourcesTabState extends State<ResourcesTab> {
  bool _loading = true;
  String? _error;
  String _fieldName = '';
  List<Map<String, dynamic>> _sources = [];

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
      final fieldId = prof['field_id'];
      var rows = <Map<String, dynamic>>[];
      if (fieldId != null) {
        final res = await supabase
            .from('field_sources')
            .select('type, language, title, author, url')
            .eq('field_id', fieldId as Object)
            .order('title');
        rows = List<Map<String, dynamic>>.from(res);
      }
      if (!mounted) return;
      setState(() {
        _fieldName = ((prof['career_fields'] as Map?)?['name'] ?? '') as String;
        _sources = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load resources.';
        _loading = false;
      });
    }
  }

  Future<void> _open(String url) async {
    final ok = await launchUrl(Uri.parse(url),
        mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Could not open the link.'),
            backgroundColor: Colors.redAccent),
      );
    }
  }

  Widget _card(String title, IconData icon, List<Widget> children) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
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
              Icon(icon, size: 20, color: AppColors.accent),
              const SizedBox(width: 8),
              Text(
                title,
                style: GoogleFonts.playfairDisplay(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  Widget _linkRow(Map<String, dynamic> s) {
    final author = s['author'] as String?;
    return InkWell(
      onTap: () => _open(s['url'] as String),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s['title'] as String,
                      style:
                          const TextStyle(fontSize: 15, color: Colors.white)),
                  if (author != null && author.isNotEmpty)
                    Text(author,
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
            Icon(Icons.open_in_new, size: 18, color: AppColors.accent),
          ],
        ),
      ),
    );
  }

  Widget _langChip(String text) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 2),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.pillActive,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(text,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white)),
        ),
      );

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

    final books = _sources.where((s) => s['type'] == 'book').toList();
    final sites = _sources.where((s) => s['type'] == 'website').toList();
    final videos = _sources.where((s) => s['type'] == 'video').toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.heroTop, AppColors.heroBottom],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Best sources for',
                  style: TextStyle(
                      fontSize: 13, color: AppColors.textSecondary)),
              const SizedBox(height: 4),
              Text(
                _fieldName.isEmpty ? 'your field' : _fieldName,
                style: GoogleFonts.playfairDisplay(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: Colors.white),
              ),
            ],
          ),
        ),
        if (_sources.isEmpty)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text('No sources have been added for this field yet.',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
        if (books.isNotEmpty)
          _card('Best books', Icons.menu_book_outlined,
              [for (final s in books) _linkRow(s)]),
        if (videos.isNotEmpty)
          _card('Best videos', Icons.play_circle_outline, [
            for (final lang in ['Bangla', 'English', 'Hindi'])
              if (videos.any((v) => v['language'] == lang)) ...[
                _langChip(lang),
                for (final v in videos.where((v) => v['language'] == lang))
                  _linkRow(v),
              ],
          ]),
        if (sites.isNotEmpty)
          _card('Best websites', Icons.public,
              [for (final s in sites) _linkRow(s)]),
      ],
    );
  }
}