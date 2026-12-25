import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/app_text_field.dart';
import '../widgets/gold_button.dart';

// ====== EKHANE tomar main.dart theke Supabase URL ar anon key copy kore boshao ======
// main.dart-e Supabase.initialize(url: '...', anonKey: '...') e ja ache, hubohu ta.
const _supabaseUrl = 'https://sjtczvkmdwcxtziqigyh.supabase.co';
const _supabaseAnonKey = 'sb_publishable_qzwKTTbGUoQZmodnNyxDKQ_gUgdT_dw';

/// Profile theke password change: age-r password check kore notun password set kore.
/// Student logged in-i thake (sign out hoy na).
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _hideCurrent = true;
  bool _hideNew = true;
  bool _hideConfirm = true;
  bool _loading = false;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _msg(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(text),
          backgroundColor: error ? Colors.redAccent : null),
    );
  }

  Widget _eye(bool hidden, VoidCallback onTap) => IconButton(
        icon: Icon(hidden ? Icons.visibility_off : Icons.visibility,
            color: AppColors.textSecondary),
        onPressed: onTap,
      );

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final email = supabase.auth.currentUser?.email;
    if (email == null) {
      _msg('Please log in again.', error: true);
      return;
    }
    setState(() => _loading = true);
    try {
      // 1) Age-r password thik ache kina check.
      //    Supabase client use kori na (web-e login storage share hoy, main session-e nara pore).
      //    Shorashori auth API-te password grant call kori, kono session save hoy na.
      final res = await http.post(
        Uri.parse('$_supabaseUrl/auth/v1/token?grant_type=password'),
        headers: {
          'apikey': _supabaseAnonKey,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'email': email, 'password': _currentController.text}),
      );
      if (res.statusCode != 200) {
        _msg(
            res.statusCode == 400
                ? 'Your old password is wrong.'
                : 'Could not check your password. Please try again.',
            error: true);
        return;
      }
      // 2) Notun password set
      await supabase.auth
          .updateUser(UserAttributes(password: _newController.text));
      if (!mounted) return;
      _msg('Password changed successfully!');
      Navigator.of(context).pop(true); // Profile page-e fire jay
    } on AuthException catch (e) {
      _msg(e.message, error: true);
    } catch (_) {
      _msg('Something went wrong. Please try again.', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: const Text('Change password'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Update your password', style: AppText.sectionTitle),
                const SizedBox(height: 6),
                Text('Enter your old password first, then your new password and confirm it.',
                    style: AppText.body),
                const SizedBox(height: 24),
                AppTextField(
                  controller: _currentController,
                  label: 'Old password',
                  obscureText: _hideCurrent,
                  suffixIcon: _eye(_hideCurrent,
                      () => setState(() => _hideCurrent = !_hideCurrent)),
                  validator: (v) => (v == null || v.isEmpty)
                      ? 'Please enter your old password'
                      : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _newController,
                  label: 'New password',
                  obscureText: _hideNew,
                  suffixIcon: _eye(
                      _hideNew, () => setState(() => _hideNew = !_hideNew)),
                  // Registration-er moto-i same condition
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Please enter a password';
                    if (v.length < 6) {
                      return 'Password must have at least 6 characters';
                    }
                    if (!RegExp(
                            r'^(?=.*[A-Z])(?=.*[a-z])(?=.*\d)(?=.*[!@#$%^&*]).{6,}$')
                        .hasMatch(v)) {
                      return 'Please enter a strong password (at least 6 characters, with uppercase, lowercase, digit, and a special character (!@#\$%^&*))';
                    }
                    if (v == _currentController.text) {
                      return 'New password must be different from the current one';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _confirmController,
                  label: 'Confirm password',
                  obscureText: _hideConfirm,
                  suffixIcon: _eye(_hideConfirm,
                      () => setState(() => _hideConfirm = !_hideConfirm)),
                  validator: (v) => v != _newController.text
                      ? 'Passwords do not match'
                      : null,
                ),
                const SizedBox(height: 24),
                GoldButton(
                  label: 'Update password',
                  loading: _loading,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
