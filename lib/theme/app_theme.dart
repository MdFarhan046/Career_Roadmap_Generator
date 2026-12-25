import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// এই ফাইলে সব রং আর টেক্সট স্টাইল রাখা আছে,
/// ডিজাইন পরিবর্তন করতে হলে শুধু এখানেই পরিবর্তন করলেই হবে।
class AppColors {
  static const bg = Color(0xFF0A1420); // পুরো অ্যাপের background (গাঢ় নেভি)
  static const heroTop = Color(0xFF1B3A57); // hero card gradient (উপরে)
  static const heroBottom = Color(0xFF0E2033); // hero card gradient (নিচে)
  static const surface = Color(0xFF121F2E); // input field background
  static const border = Color(0xFF223244); // input field border
  static const accent = Color(0xFFE0A458); // gold accent (button, highlight)
  static const textPrimary = Colors.white;
  static const textSecondary = Color(0xFF9AA7B4);
  static const pillBg = Color(0xFF14243A); // টগলের পেছনের ব্যাকগ্রাউন্ড
  static const pillActive = Color(0xFF24435F); // সিলেক্টেড ট্যাবের হাইলাইট
}

class AppText {
  static TextStyle headline = GoogleFonts.playfairDisplay(
    color: AppColors.textPrimary,
    fontSize: 26,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );

  static TextStyle sectionTitle = GoogleFonts.playfairDisplay(
    color: AppColors.textPrimary,
    fontSize: 22,
    fontWeight: FontWeight.w600,
  );

  static TextStyle body = GoogleFonts.inter(
    color: AppColors.textSecondary,
    fontSize: 14,
    height: 1.4,
  );

  static TextStyle label = GoogleFonts.inter(
    color: AppColors.textSecondary,
    fontSize: 13,
  );

  static TextStyle inputText = GoogleFonts.inter(
    color: AppColors.textPrimary,
    fontSize: 15,
  );

  static TextStyle button = GoogleFonts.inter(
    color: const Color(0xFF0A1420),
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );

  static TextStyle link = GoogleFonts.inter(
    color: AppColors.accent,
    fontSize: 14,
    fontWeight: FontWeight.w600,
  );
}
