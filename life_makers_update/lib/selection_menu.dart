// selection_menu.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'colors.dart';
import 'app_background.dart';
import 'projects_grid.dart';
import 'skills_table_screen.dart';
import 'my_profile_screen.dart';
import 'supabase_service.dart';
import 'welcome_screen.dart';

class SelectionMenu extends StatefulWidget {
  const SelectionMenu({super.key});

  @override
  State<SelectionMenu> createState() => _SelectionMenuState();
}

class _SelectionMenuState extends State<SelectionMenu> {
  bool _loading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    setState(() { _loading = true; _hasError = false; });
    try {
      await SupabaseService.loadRole();
      final valid = await SupabaseService.isSessionValid();
      if (!valid && mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const WelcomeScreen()),
          (route) => false,
        );
        return;
      }
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (mounted) setState(() { _loading = false; _hasError = true; });
    }
  }

  Future<bool> _onWillPop() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('هل تريد الخروج؟',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.bold)),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('لا', style: TextStyle(fontSize: 16)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('نعم',
                style: TextStyle(fontSize: 16, color: Colors.white)),
          ),
        ],
      ),
    );
    if (result == true) SystemNavigator.pop();
    return false;
  }

  // ✅ تأكيد قبل تسجيل الخروج
  Future<void> _confirmLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('هل تريد تسجيل الخروج؟',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.bold)),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('لا', style: TextStyle(fontSize: 16)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('نعم',
                style: TextStyle(fontSize: 16, color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await SupabaseService.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        body: AppBackground(
          child: const Center(
              child: CircularProgressIndicator(color: Colors.white)),
        ),
      );
    }

    if (_hasError) {
      return Scaffold(
        body: AppBackground(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, color: Colors.white70, size: 40),
                const SizedBox(height: 10),
                const Text('حصل خطأ في تحميل البيانات',
                    style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: _checkSession,
                  child: const Text('حاول تاني'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final role = SupabaseService.getRole() ?? 'volunteer';
    // ✅ عدّلنا هنا: الأدمن/العضو/الليدر كلهم عندهم نفس صلاحية الوصول
    // للمشروعات ولأبطال الحكاية دلوقتي (بعد تحديث نظام الأدوار)
    final canSeeProjects = role == 'admin' || role == 'member' || role == 'leader';
    final canSeeSkills = role == 'admin' || role == 'member' || role == 'leader';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onWillPop();
      },
      child: Scaffold(
        body: AppBackground(
          child: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    icon: const Icon(Icons.logout, color: Colors.white),
                    onPressed: _confirmLogout, // ✅ بقى فيه تأكيد
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25), width: 2),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.blueAccent.withValues(alpha: 0.25),
                          blurRadius: 25,
                          spreadRadius: 2)
                    ],
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/logo.jpeg',
                      height: 110,
                      width: 110,
                      fit: BoxFit.cover,
                      errorBuilder: (c, e, s) => Container(
                        width: 110,
                        height: 110,
                        color: accentBlue.withValues(alpha: 0.2),
                        child: const Icon(Icons.volunteer_activism,
                            size: 55, color: Colors.white),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text('متنساش تجدد النية ',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w300)),
                const SizedBox(height: 30),
                if (canSeeProjects)
                  _menuCard(
                      context,
                      'مشروعات',
                      'assets/images/projects.png',
                      Colors.blueAccent,
                      () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ProjectsGrid(),
                            maintainState: false,
                          ))),
                if (canSeeSkills)
                  _menuCard(
                      context,
                      '    ابطال الحكاية  ',
                      'assets/images/skills.png',
                      Colors.orangeAccent,
                      () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SkillsTableScreen(),
                            maintainState: false,
                          ))),
                _menuCard(
                    context,
                    '    اشطر ليدر  ',
                    'assets/images/b72aca6c-ca1f-4fdb-b853-2545c96dadc6.png',
                    Colors.purpleAccent,
                    () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const MyProfileScreen(),
                          maintainState: false,
                        ))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _menuCard(BuildContext context, String title, String imagePath,
      Color accent, VoidCallback tap) {
    return GestureDetector(
      onTap: tap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 25, vertical: 10),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 12,
                offset: const Offset(0, 6))
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: 0.12)),
              child: ClipOval(
                child: Image.asset(
                  imagePath,
                  width: 50,
                  height: 50,
                  fit: BoxFit.cover,
                  errorBuilder: (c, e, s) =>
                      Icon(Icons.image, size: 40, color: accent),
                ),
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87))),
            const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}
