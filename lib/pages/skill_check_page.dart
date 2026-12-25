import 'package:flutter/material.dart';

class SkillCheckPage extends StatefulWidget {
  final String fieldName;
  final List<Map<String, dynamic>> topics;
    final bool advanced;
  final bool allowBack;
  
  const SkillCheckPage({
    super.key,
    required this.fieldName,
    required this.topics,
    this.advanced = false,
    this.allowBack = false,
  });

  @override
  State<SkillCheckPage> createState() => _SkillCheckPageState();
}

class _SkillCheckPageState extends State<SkillCheckPage> {
  final Set<String> _known = {};
  bool _beginner = false; // student nije "I'm a beginner" chepeche

  // kom pokkhe ekta tick, ba "I'm a beginner" chaple tobei continue hobe
  bool get _canContinue => _known.isNotEmpty || _beginner;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final total = widget.topics.length;
    return PopScope(
    canPop: widget.allowBack, // allowBack false hole back diye skip kora jabe na
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: widget.allowBack,
          title: Text(widget.advanced ? 'Advanced check' : 'Skill check'),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.advanced ? 'GO DEEPER' : 'YOUR GOAL',
                        style: TextStyle(
                            color: accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1)),
                    const SizedBox(height: 6),
                    Text(widget.fieldName,
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Text(
                      widget.advanced
                          ? 'Tick the advanced topics you already know, then continue. If you know none, choose "I\'m a beginner".'
                          : 'Tick the topics you already know, then continue. If you know none, choose "I\'m a beginner".',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 10),
                    Text(
                        '${_known.length} already known · ${total - _known.length} to learn',
                        style: TextStyle(
                            color: accent, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: total,
                  itemBuilder: (_, i) {
                    final t = widget.topics[i];
                    final id = t['id'] as String;
                    return CheckboxListTile(
                      value: _known.contains(id),
                      title: Text(t['title'] as String),
                      onChanged: (v) => setState(() {
                        if (v == true) {
                          _known.add(id);
                          _beginner = false;
                        } else {
                          _known.remove(id);
                        }
                      }),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() {
                              _known.clear();
                              _beginner = true;
                            }),
                            child: const Text("I'm a beginner"),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() {
                              _beginner = false;
                              _known.addAll([
                                for (final t in widget.topics)
                                  t['id'] as String
                              ]);
                            }),
                            child: const Text('I know everything'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: _canContinue
                            ? () => Navigator.pop(
                                context, Set<String>.from(_known))
                            : null,
                        child: Text(widget.advanced
                            ? 'Start advanced roadmap'
                            : 'Create my plan'),
                      ),
                    ),
                    if (!_canContinue)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Select at least one topic or choose "I\'m a beginner" to continue.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: Colors.white54),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}