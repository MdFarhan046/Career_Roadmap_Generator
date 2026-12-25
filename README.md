# Flutter + Supabase Auth App (Dark / Gold theme)

## Files
- `lib/main.dart` — App entry point, Supabase init, dark theme, global auth-state listener (login redirect + password recovery)
- `lib/theme/app_theme.dart` — সব রং ও টেক্সট স্টাইল (colors, fonts) এক জায়গায়
- `lib/widgets/hero_card.dart` — উপরের gradient hero card (সব auth পেজে ব্যবহৃত)
- `lib/widgets/mini_trend_chart.dart` — hero card এর decorative line chart
- `lib/widgets/app_text_field.dart` — reusable dark rounded input field
- `lib/widgets/gold_button.dart` — reusable gold/amber বাটন
- `lib/pages/login_page.dart` — Login screen (Username/Email + Password)
- `lib/pages/register_page.dart` — Register screen (Name, Username, Email, Password, Confirm Password)
- `lib/pages/forgot_password_page.dart` — Email দিয়ে reset link পাঠানোর পেজ
- `lib/pages/reset_password_page.dart` — নতুন password সেট করার পেজ (email link থেকে আসে)
- `lib/pages/home_page.dart` — Login এর পরের সহজ home screen
- `supabase_setup.sql` — Supabase এ profiles table + security policy + trigger বানানোর SQL

## pubspec.yaml এ যোগ করতে হবে
```yaml
dependencies:
  flutter:
    sdk: flutter
  supabase_flutter: ^2.8.0
  google_fonts: ^6.2.1
```

## Password Reset কিভাবে কাজ করছে

1. Login page → "Forgot password?" → `ForgotPasswordPage`
2. Email দিলে Supabase একটা reset link পাঠায় (`resetPasswordForEmail`)
3. ইউজার ইমেইলে ক্লিক করলে অ্যাপ আবার খোলে, Supabase automatic session সেট করে (`AuthChangeEvent.passwordRecovery`)
4. `main.dart` এর listener এটা ধরে `ResetPasswordPage` এ নিয়ে যায়
5. সেখানে নতুন password দিলে `updateUser()` কল হয়ে password বদলে যায়, তারপর Login page এ ফিরে যায়

⚠️ Supabase Dashboard এ **Authentication → URL Configuration** এ গিয়ে **Site URL** ঠিক আছে কিনা দেখে নিও (ডিফল্ট থাকলেও কাজ করবে, তবে production এ real domain বসাতে হবে)।

## Setup
1. Supabase.com এ প্রজেক্ট বানাও
2. SQL Editor এ `supabase_setup.sql` এর কোড রান করো
3. Project Settings > API থেকে URL আর anon key নিয়ে `lib/main.dart` এ বসাও
4. `flutter pub get` চালাও
5. `flutter run`
