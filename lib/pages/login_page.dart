import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/hero_card.dart';
import '../widgets/gold_button.dart';
import 'register_page.dart';
import 'forgot_password_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }



//   // Future<String?> _resolveEmail(String identifier) async {
//   // final column = identifier.contains('@') ? 'email' : 'username';
//   // final response = await supabase
//   //     .from('profiles')
//   //     .select('email')
//   //     .ilike(column, identifier)
//   //     .maybeSingle();
//   // return response?['email'] as String?;
// }

  Future<String?> _resolveEmail(String identifier) async {
    final column = identifier.contains('@') ? 'email' : 'username';
    final response = await supabase
        .from('profiles')
        .select('email')
        .eq(column, identifier)
        .maybeSingle();
    return response?['email'] as String?;
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    try {
      final identifier = _identifierController.text.trim();
      final password = _passwordController.text;

      final email = await _resolveEmail(identifier);
      if (email == null) {
        _showMessage('No account found with this username/email');
        return;
      }

      await supabase.auth.signInWithPassword(email: email, password: password);
     
    }  on AuthException catch (e) {
        if (e.message.contains('Invalid login credentials')) {
         _showMessage('Incorrect password');
     } 
     else {
    _showMessage(e.message);
     }
} catch (e) {
      _showMessage('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.redAccent),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const HeroCard(headline: 'Welcome to Dashboard.'),
              const SizedBox(height: 28),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Welcome back', style: AppText.sectionTitle),
                      const SizedBox(height: 6),
                      Text('Log in to continue.', style: AppText.body),
                      const SizedBox(height: 24),
                      Text('Username or email', style: AppText.label),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _identifierController,
                        keyboardType: TextInputType.emailAddress,
                        style: AppText.inputText,
                        cursorColor: AppColors.accent,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 	'Please enter your username or email'
                            : null,
                        decoration: _fieldDecoration(),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Password', style: AppText.label),
                          TextButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                    builder: (_) => const ForgotPasswordPage()),
                              );
                            },
                            style: TextButton.styleFrom(padding: EdgeInsets.zero),
                            child: Text('Forgot password?',
                                style: AppText.link.copyWith(fontSize: 12)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscure,
                        style: AppText.inputText,
                        cursorColor: AppColors.accent,
                        validator: (v) =>
                            (v == null || v.isEmpty) ? 'Please enter a password' : null,
                        decoration: _fieldDecoration(
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscure ? Icons.visibility_off : Icons.visibility,
                              color: AppColors.textSecondary,
                            ),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      GoldButton(
                        label: 'Log in',
                        loading: _loading,
                        onPressed: _login,
                      ),
                      const SizedBox(height: 20),
                      Center(
                        child: GestureDetector(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const RegisterPage()),
                            );
                          },
                          child: RichText(
                            text: TextSpan(
                              style: AppText.body,
                              children: [
                                const TextSpan(text: 'New here? '),
                                TextSpan(
                                    text: 'Create an account',
                                    style: AppText.link),
                              ],
                            ),
                          ),
                        ),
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

  InputDecoration _fieldDecoration({Widget? suffixIcon}) {
    return InputDecoration(
      filled: true,
      fillColor: AppColors.surface,
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.accent, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
    );
  }
}
