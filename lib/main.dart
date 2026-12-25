import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'pages/login_page.dart';
import 'pages/home_page.dart';
import 'pages/reset_password_page.dart';
import 'pages/student_profile_page.dart';
import 'theme/app_theme.dart';


const supabaseUrl = 'https://sjtczvkmdwcxtziqigyh.supabase.co';
const supabaseAnonKey = 'sb_publishable_qzwKTTbGUoQZmodnNyxDKQ_gUgdT_dw';


final navigatorKey = GlobalKey<NavigatorState>();


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final isRecoveryLink =
      kIsWeb && Uri.base.toString().contains('type=recovery');

  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.implicit,
    ),
  );

  runApp(MyApp(startOnRecovery: isRecoveryLink));
}


final supabase = Supabase.instance.client;

class MyApp extends StatefulWidget {
  final bool startOnRecovery;
  const MyApp({super.key, this.startOnRecovery = false});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();


supabase.auth.onAuthStateChange.listen((data) async {
  debugPrint('AUTH EVENT: ${data.event}');
  final event = data.event;
  final nav = navigatorKey.currentState;
  if (nav == null) return;

  if (event == AuthChangeEvent.passwordRecovery) {
    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const ResetPasswordPage()),
      (route) => false,
    );
  } else if (event == AuthChangeEvent.signedIn && !widget.startOnRecovery) {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;

    // final existing = await supabase
    //     .from('student_profiles')
    //     .select('id')
    //     .eq('id', uid)
    //     .maybeSingle();

    // if (!nav.mounted) return;
        final existing = await supabase
        .from('student_profiles')
        .select('field_id')
        .eq('id', uid)
        .maybeSingle();

    if (!nav.mounted) return;

    if (existing == null || existing['field_id'] == null) {
      nav.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const StudentProfilePage()),
        (route) => false,
      );
    } else {
      nav.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomePage()),
        (route) => false,
      );
    }
  }
});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Auth Demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.bg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.accent,
          brightness: Brightness.dark,
        ),
      ),
      home: widget.startOnRecovery
          ? const ResetPasswordPage()
          : const LoginPage(),
    );
  }
}
