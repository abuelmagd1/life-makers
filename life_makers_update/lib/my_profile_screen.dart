// my_profile_screen.dart
import 'package:flutter/material.dart';
import 'colors.dart';
import 'app_background.dart';
import 'ui_helpers.dart';
import 'supabase_service.dart';

class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key});

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  Map<String, dynamic>? profile;
  bool loading = true;
  bool hasError = false;
  bool editing = false;
  bool saving = false;

  final nameCtrl     = TextEditingController();
  final phoneCtrl    = TextEditingController();
  final nationalCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    phoneCtrl.dispose();
    nationalCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { loading = true; hasError = false; });
    try {
      final p = await SupabaseService.getProfile();
      if (mounted) {
        setState(() {
          profile = p;
          loading = false;
          if (p != null) {
            nameCtrl.text     = p['full_name']   ?? '';
            phoneCtrl.text    = p['phone']        ?? '';
            nationalCtrl.text = p['national_id']  ?? '';
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() { loading = false; hasError = true; });
    }
  }

  // ✅ تحقق من صحة البيانات قبل الحفظ
  String? _validate() {
    if (nameCtrl.text.trim().isEmpty) return 'الاسم مطلوب';
    if (phoneCtrl.text.trim().isEmpty) return 'رقم الهاتف مطلوب';
    if (phoneCtrl.text.trim().length < 8) return 'رقم الهاتف غير صحيح';
    return null;
  }

  Future<void> _save() async {
    final error = _validate();
    if (error != null) {
      showErrorSnack(context, error);
      return;
    }

    setState(() => saving = true);
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) {
      setState(() => saving = false);
      if (mounted) showErrorSnack(context, 'حصل خطأ، حاول تسجّل دخول تاني');
      return;
    }

    try {
      await SupabaseService.updateProfile(uid, {
        'full_name':   nameCtrl.text.trim(),
        'phone':       phoneCtrl.text.trim(),
        'national_id': nationalCtrl.text.trim(),
      });
      await _load();
      setState(() { saving = false; editing = false; });
      if (mounted) showSuccessSnack(context, 'تم حفظ البيانات بنجاح');
    } catch (e) {
      setState(() => saving = false);
      if (mounted) showErrorSnack(context, 'حصل خطأ أثناء الحفظ، حاول تاني');
    }
  }

  // ✅ لو المستخدم عدّل بيانات ومارجعش يحفظ، بننبهه قبل الخروج
  bool get _hasUnsavedChanges {
    if (profile == null) return false;
    return nameCtrl.text != (profile!['full_name'] ?? '') ||
           phoneCtrl.text != (profile!['phone'] ?? '') ||
           nationalCtrl.text != (profile!['national_id'] ?? '');
  }

  Future<void> _handleBack() async {
    if (editing && _hasUnsavedChanges) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: const Text('تجاهل التعديلات؟', textAlign: TextAlign.center),
          content: const Text('لديك تعديلات لم يتم حفظها',
              textAlign: TextAlign.center),
          actionsAlignment: MainAxisAlignment.spaceEvenly,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('استمرار في التعديل'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('تجاهل', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
      if (discard != true) return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        body: AppBackground(
          child: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: editing
                          ? TextButton.icon(
                              icon: saving
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white))
                                  : const Icon(Icons.check, color: Colors.white),
                              label: const Text('حفظ',
                                  style: TextStyle(color: Colors.white)),
                              onPressed: saving ? null : _save,
                            )
                          : TextButton.icon(
                              icon: const Icon(Icons.edit, color: Colors.white),
                              label: const Text('تعديل',
                                  style: TextStyle(color: Colors.white)),
                              onPressed: () => setState(() => editing = true),
                            ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
                      onPressed: _handleBack,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const CircleAvatar(
                  radius: 45,
                  backgroundImage: AssetImage(
                      'assets/images/b72aca6c-ca1f-4fdb-b853-2545c96dadc6.png'),
                ),
                const SizedBox(height: 12),
                const Text(
                  'متنساش تجدد النية باكد عليك تانى اه',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 24),
                if (loading)
                  const Expanded(
                      child: Center(
                          child: CircularProgressIndicator(color: Colors.white)))
                else if (hasError)
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline,
                              color: Colors.white70, size: 40),
                          const SizedBox(height: 10),
                          const Text('حصل خطأ في تحميل البيانات',
                              style: TextStyle(color: Colors.white70)),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _load,
                            child: const Text('حاول تاني'),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (profile == null)
                  const Expanded(
                      child: Center(
                          child: Text('لا توجد بيانات',
                              style: TextStyle(
                                  color: Colors.white70, fontSize: 16))))
                else
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        _editableCard(Icons.person, 'الاسم الكامل', nameCtrl),
                        _editableCard(Icons.phone, 'رقم الهاتف', phoneCtrl,
                            type: TextInputType.phone),
                        _editableCard(Icons.badge, 'الرقم القومي', nationalCtrl,
                            type: TextInputType.number),
                        _infoCard(Icons.email, 'البريد الإلكتروني',
                            profile!['email'] ?? '-'),
                        _infoCard(Icons.verified_user, 'الدور',
                            _roleAr(profile!['role'] ?? 'volunteer')),
                        _infoCard(Icons.group_work, 'اللجنة',
                            profile!['committee'] ?? '-'),
                        if (editing)
                          Padding(
                            padding: const EdgeInsets.only(top: 8, bottom: 20),
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.cancel_outlined,
                                  color: Colors.white70),
                              label: const Text('إلغاء',
                                  style: TextStyle(color: Colors.white70)),
                              style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: Colors.white38),
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 12)),
                              onPressed: () {
                                nameCtrl.text = profile!['full_name'] ?? '';
                                phoneCtrl.text = profile!['phone'] ?? '';
                                nationalCtrl.text = profile!['national_id'] ?? '';
                                setState(() => editing = false);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ✅ عدّلنا هنا: 'board' بقت 'leader' بعد تحديث نظام الأدوار
  String _roleAr(String role) {
    switch (role) {
      case 'admin':     return 'مدير';
      case 'leader':    return 'ليدر';
      case 'member':    return 'عضو';
      case 'volunteer': return 'متطوع';
      default:          return 'متطوع';
    }
  }

  Widget _editableCard(
      IconData icon, String label, TextEditingController ctrl,
      {TextInputType type = TextInputType.text}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.93),
        borderRadius: BorderRadius.circular(16),
        border: editing
            ? Border.all(color: primaryNavy, width: 1.5)
            : null,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 8,
              offset: const Offset(0, 4))
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: primaryNavy, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                        fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                editing
                    ? TextField(
                        controller: ctrl,
                        keyboardType: type,
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87),
                        decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                            border: InputBorder.none),
                      )
                    : Text(ctrl.text.isEmpty ? '-' : ctrl.text,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87)),
              ],
            ),
          ),
          if (editing)
            const Icon(Icons.edit, size: 16, color: Colors.grey),
        ],
      ),
    );
  }

  Widget _infoCard(IconData icon, String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.93),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 8,
              offset: const Offset(0, 4))
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: primaryNavy, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                        fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(value,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
