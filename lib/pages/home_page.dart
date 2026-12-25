import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import 'profile_tab.dart';
import 'progress_tab.dart';
import 'resources_tab.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;
  static const _titles = ['My progress', 'Sources', 'My profile'];


  @override
  Widget build(BuildContext context) {
    final tabs = <Widget>[
      const ProgressTab(),
      const ResourcesTab(),
      const ProfileTab(),
    ];
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: Text(
          _titles[_index],
          style: GoogleFonts.playfairDisplay(
              fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white),
        ),
       
      ),
      body: SafeArea(child: tabs[_index]),
      bottomNavigationBar: NavigationBar(
        backgroundColor: AppColors.heroBottom,
        indicatorColor: AppColors.pillActive,
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.show_chart), label: 'Progress'),
          NavigationDestination(
              icon: Icon(Icons.menu_book_outlined), label: 'Resources'),
          NavigationDestination(
              icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
      ),
    );
  }
}