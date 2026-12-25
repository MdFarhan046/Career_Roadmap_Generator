import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart';
import '../services/plan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_dropdown.dart';
import '../widgets/app_text_field.dart';
import '../widgets/gold_button.dart';
import 'login_page.dart';
import 'change_password_page.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final _formKey = GlobalKey<FormState>();
  final _universityController = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  String? _error;
  String _name = '';
  String _username = '';
  String _email = '';
  String? _photoUrl;
  int _semester = 1;
  int _originalSemester = 1;
  String _fieldName = '';
  List<Map<String, dynamic>> _completed = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _universityController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final user = supabase.auth.currentUser!;
      final p = await supabase
          .from('profiles')
          .select('name, username')
          .eq('id', user.id)
          .maybeSingle();
        final sp = await supabase
          .from('student_profiles')
          .select('university, semester, photo_url, career_goal, field_id')
          .eq('id', user.id)
          .single();
      final completed = await PlanService.completedFields(user.id);
      if (!mounted) return;
      setState(() {
        _name = (p?['name'] ?? '') as String;
        _username = (p?['username'] ?? '') as String;
        _email = user.email ?? '';
        _photoUrl = sp['photo_url'] as String?;
        _semester = (sp['semester'] as num?)?.toInt() ?? 1;
        _originalSemester = _semester;
        _fieldName = (sp['career_goal'] ?? '') as String;
        _completed = [
          for (final f in completed)
            if (f['id'] != sp['field_id']) f
        ];
        _universityController.text = (sp['university'] ?? '') as String;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load your profile.';
        _loading = false;
      });
    }
  }

  String _yearLabel(int s) {
    const names = ['1st', '2nd', '3rd', '4th'];
    return '${names[((s + 1) ~/ 2) - 1]} year';
  }

  String get _initials {
    final parts = _name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((w) => w[0].toUpperCase()).join();
  }

  void _show(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.redAccent : null,
      ),
    );
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final uid = supabase.auth.currentUser!.id;
      final path = '$uid/avatar';
      await supabase.storage
          .from('avatars')
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              upsert: true,
              contentType: picked.mimeType ?? 'image/jpeg',
            ),
          );
      final url =
          '${supabase.storage.from('avatars').getPublicUrl(path)}?v=${DateTime.now().millisecondsSinceEpoch}';
      await supabase
          .from('student_profiles')
          .update({'photo_url': url})
          .eq('id', uid);
      if (!mounted) return;
      setState(() => _photoUrl = url);
    } catch (e) {
      _show('Could not upload the photo.', error: true);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final uid = supabase.auth.currentUser!.id;
      await supabase
          .from('student_profiles')
          .update({
            'university': _universityController.text.trim(),
            'semester': _semester,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', uid);
        if (_semester != _originalSemester) {
        await PlanService.generatePlan(uid);
        _originalSemester = _semester;
      }
      _show('Profile updated');
    } catch (e) {
      _show('Something went wrong. Please try again.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
  Future<void> _logout() async {
    await supabase.auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }
  Widget _card(String title, List<Widget> children) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: GoogleFonts.playfairDisplay(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _readOnly(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 6),
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.heroBottom,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                Icon(
                  Icons.lock_outline,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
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
        child: Text(_error!, style: TextStyle(color: AppColors.textSecondary)),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 16),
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
              Stack(
                children: [
                  CircleAvatar(
                    radius: 48,
                    backgroundColor: AppColors.pillActive,
                    backgroundImage: _photoUrl != null
                        ? NetworkImage(_photoUrl!)
                        : null,
                    child: _photoUrl == null
                        ? Text(
                            _initials,
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 34,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          )
                        : null,
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: InkWell(
                      onTap: _pickPhoto,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.camera_alt,
                          size: 18,
                          color: Color(0xFF0A1420),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _name,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              Text(
                '@$_username',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        _card('Account', [
          _readOnly('Full name', _name),
          _readOnly('Username', _username),
          _readOnly('Email', _email),
        ]),
        Form(
          key: _formKey,
          child: _card('Education', [
            AppTextField(
              controller: _universityController,
              label: 'University',
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Please enter your university'
                  : null,
            ),
            const SizedBox(height: 16),
                         _readOnly('Career field', _fieldName),
            if (_completed.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  'Completed: ${_completed.map((f) => f['name']).join(', ')}',
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFF7FD1A5)),
                ),
              ),
           // const SizedBox(height: 16),
            AppDropdown<int>(
              label: 'Semester',
              value: _semester,
              items: [
                for (var s = 1; s <= 8; s++)
                  DropdownMenuItem(
                    value: s,
                    child: Text('Semester $s (${_yearLabel(s)})'),
                  ),
              ],
              onChanged: (v) => setState(() => _semester = v ?? _semester),
            ),
            const SizedBox(height: 8),
            Text(
                'Changing your semester refreshes your roadmap. Your career field stays fixed until you finish this roadmap. You can then choose another one from the Progress tab.',
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
                   GoldButton(
              label: 'Save changes',
              loading: _saving,
              onPressed: _save,
            ),
          ]),
        ),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ChangePasswordPage()),
          ),
          icon: const Icon(Icons.lock_outline, color: Colors.white),
          label: const Text('Change password',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600)),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            side: BorderSide(color: AppColors.border),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _logout,
          icon: const Icon(Icons.logout, color: Colors.white),
          label: const Text('Log out',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600)),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            side: BorderSide(color: AppColors.border),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
