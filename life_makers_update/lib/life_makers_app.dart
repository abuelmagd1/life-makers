import 'package:flutter/material.dart';
import 'colors.dart';
import 'welcome_screen.dart';
import 'selection_menu.dart';
import 'supabase_service.dart';

class LifeMakersApp extends StatefulWidget {
  const LifeMakersApp({super.key});

  @override
  State<LifeMakersApp> createState() => _LifeMakersAppState();
}

class _LifeMakersAppState extends State<LifeMakersApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  Widget _home = const Scaffold(
    body: Center(child: CircularProgressIndicator()),
  );

  @override
  void initState() {
    super.initState();
    _checkSession();
    // ✅ شلنا هنا subscription فاضي (onAuthStateChange.listen بجسم فاضي
    // تمامًا) كان موجود من غير أي فايدة — كود ميت مكنش بيعمل حاجة.
  }

  Future<void> _checkSession() async {
    final session = supabase.auth.currentSession;
    if (session != null) {
      await SupabaseService.loadRole();
    }
    if (mounted) {
      setState(() {
        _home = session != null ? const SelectionMenu() : const WelcomeScreen();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'صناع حياة المحمودية',
      theme: ThemeData(
        fontFamily: 'Arial',
        primaryColor: primaryNavy,
        colorScheme: ColorScheme.fromSeed(seedColor: primaryNavy),
      ),
      home: _home,
    );
  }
}
