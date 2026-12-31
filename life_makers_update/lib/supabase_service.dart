// supabase_service.dart
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'dart:io';

final supabase = Supabase.instance.client;

class SupabaseService {
  static String? _cachedRole;
  static String? _cachedCommittee;
  static String? _cachedName;

  static Future<String> _getDeviceId() async {
    final info = DeviceInfoPlugin();
    try {
      if (Platform.isAndroid) {
        final android = await info.androidInfo;
        return android.id;
      } else if (Platform.isIOS) {
        final ios = await info.iosInfo;
        return ios.identifierForVendor ?? 'unknown';
      }
    } catch (_) {}
    return 'unknown';
  }

  static Future<String?> signIn(String email, String password) async {
    try {
      await supabase.auth.signInWithPassword(email: email, password: password);

      final uid = supabase.auth.currentUser?.id;
      if (uid == null) return 'خطأ في تسجيل الدخول';

      final deviceId = await _getDeviceId();

      // ✅ باج كان موجود: لو _getDeviceId() فشلت وبترجع 'unknown'، الكود
      // القديم كان بيحفظها كأنها جهاز حقيقي — فأي دخول بعد كده من جهاز
      // حقيقي هيتقارن بـ 'unknown' ويفشل دايمًا، والعضو بيتقفل نهائيًا من
      // غير أي جهاز شغال. الحل: لو معرفناش نجيب device id حقيقي، منربطش
      // ومنفرضش القفل خالص للجلسة دي، بدل ما نتسمّر على قيمة وهمية.
      if (deviceId != 'unknown') {
        final profile = await supabase
            .from('profiles')
            .select('device_id')
            .eq('id', uid)
            .maybeSingle();

        final savedDeviceId = profile?['device_id'];

        if (savedDeviceId == null || savedDeviceId.toString().isEmpty) {
          await supabase
              .from('profiles')
              .update({'device_id': deviceId})
              .eq('id', uid);
        } else if (savedDeviceId != deviceId) {
          await supabase.auth.signOut();
          return 'الاكونت بيشتغل على جهاز واحد بس.. بطل لعب 😑';
        }
      }

      return null;
    } on AuthException catch (e) {
      debugPrint('❌ signIn auth error: ${e.message}');
      final msg = e.message.toLowerCase();
      if (msg.contains('invalid login credentials') || msg.contains('invalid_credentials')) {
        return 'الإيميل أو كلمة المرور غلط';
      }
      if (msg.contains('email not confirmed')) {
        return 'الإيميل لسه محتاج تأكيد';
      }
      return 'حصل خطأ أثناء تسجيل الدخول، حاول تاني';
    } catch (e) {
      debugPrint('❌ signIn error: $e');
      return 'حصل خطأ أثناء تسجيل الدخول، تأكد من الاتصال بالإنترنت وحاول تاني';
    }
  }

  static Future<String?> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    required String nationalId,
    required String role,
  }) async {
    try {
      final res = await supabase.functions.invoke('create-user', body: {
        'email': email,
        'password': password,
        'full_name': fullName,
        'phone': phone,
        'national_id': nationalId,
        'role': role,
      });

      if (res.status != 200) {
        final data = res.data;
        return data?['error'] ?? 'حصل خطأ في إنشاء الأكونت';
      }
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  static Future<void> signOut() async {
    await supabase.auth.signOut();
    _cachedRole = null;
    _cachedCommittee = null;
    _cachedName = null;
  }

  // ✅ بقت بترجع true/false بدل ما تكون Future<void> — عشان الشاشة اللي
  // بتنادها (زي شاشة تسجيل الدخول) تقدر تعرف إن الصلاحية "متطوع" دي
  // فعلاً هي دور اليوزر، ولا هي مجرد fallback لأن التحميل فشل (نت مقطوع
  // مثلاً)، وتنبّه المستخدم بدل ما تسيبه في صلاحيات ناقصة من غير تفسير.
  //
  // ✅ جديد: بقت بتجيب وتخزّن الـ committee والاسم كمان مع الدور — الاسم
  // لازم عشان سجل النشاط (activity log) يقدر يسجّل "مين" عمل التعديل من
  // غير ما يعمل استعلام إضافي كل مرة.
  static Future<bool> loadRole() async {
    try {
      var uid = supabase.auth.currentUser?.id;
      if (uid == null) {
        await Future.delayed(const Duration(milliseconds: 800));
        uid = supabase.auth.currentUser?.id;
      }
      if (uid == null) {
        _cachedRole = 'volunteer';
        _cachedCommittee = null;
        _cachedName = null;
        return false;
      }
      final res = await supabase
          .from('profiles')
          .select('role, committee, full_name')
          .eq('id', uid)
          .maybeSingle()
          .timeout(const Duration(seconds: 5));
      _cachedRole = res?['role'] ?? 'volunteer';
      _cachedCommittee = res?['committee'];
      _cachedName = res?['full_name'];
      return true;
    } catch (e) {
      _cachedRole = 'volunteer';
      _cachedCommittee = null;
      _cachedName = null;
      return false;
    }
  }

  static String? getRole() => _cachedRole;
  static String? getCommittee() => _cachedCommittee;
  static String? getName() => _cachedName;

  static Future<Map<String, dynamic>?> getProfile() async {
    try {
      final uid = supabase.auth.currentUser?.id;
      if (uid == null) return null;
      final res = await supabase
          .from('profiles')
          .select()
          .eq('id', uid)
          .maybeSingle();
      return res;
    } catch (e) {
      return null;
    }
  }

  static Future<bool> isSessionValid() async {
    try {
      final session = supabase.auth.currentSession;
      if (session == null) return false;
      final expiresAt = session.expiresAt;
      if (expiresAt == null) return true;
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      if (expiresAt - now < 300) {
        await supabase.auth.refreshSession();
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>> fetchBeneficiaries() async {
    try {
      final res = await supabase.from('beneficiaries').select();
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> fetchBeneficiariesByFile(
      String projectFile) async {
    try {
      final res1 = await supabase
          .from('beneficiaries')
          .select()
          .eq('project_file', projectFile);

      const titleMap = {
        'ملف تعليم': 'تعليم',
        'ملف صحة': 'صحة',
        'ملف عرايس': 'عرايس',
        'ملف إطعام': 'إطعام',
        'ملف إنسان': 'إنسان',
        'ملف غرمات': 'غرمات',
      };
      final shortName = titleMap[projectFile] ?? projectFile;

      final res2 = await supabase
          .from('beneficiary_files')
          .select('beneficiary_id')
          .eq('file_name', shortName);

      final linkedIds = List<Map<String, dynamic>>.from(res2)
          .map((e) => e['beneficiary_id'] as String)
          .toList();

      List<Map<String, dynamic>> res3 = [];
      if (linkedIds.isNotEmpty) {
        res3 = await supabase
            .from('beneficiaries')
            .select()
            .inFilter('id', linkedIds);
      }

      final all = <String, Map<String, dynamic>>{};
      for (final e in [
        ...List<Map<String, dynamic>>.from(res1),
        ...res3,
      ]) {
        all[e['id']] = e;
      }
      return all.values.toList();
    } catch (e) {
      return [];
    }
  }

  static Future<Map<String, dynamic>?> insertBeneficiary(
      Map<String, dynamic> data) async {
    try {
      final res = await supabase
          .from('beneficiaries')
          .insert(data)
          .select()
          .single();
      // ✅ جديد: تسجيل "مين ضاف الحالة دي وإمتى" في سجل النشاط (best-effort،
      // فشل التسجيل نفسه مايأثرش على نجاح الإضافة الأساسية)
      final newId = res['id']?.toString();
      if (newId != null && newId.isNotEmpty) {
        await _logBeneficiaryActivity(newId, 'created');
      }
      return res;
    } catch (e) {
      return null;
    }
  }

  // ⚠️ ملاحظة: مفيش try/catch هنا عن قصد. الميثود دي بتتنادى من شاشات
  // فيها try/catch بيوري رسالة نجاح/فشل حقيقية للمستخدم (زي _save في
  // case_details_screen)، فلو ابتلعنا الـ exception هنا، الشاشة هتفتكر
  // إن الحفظ نجح وهي فعليًا فشلت (فقدان بيانات صامت).
  static Future<void> updateBeneficiary(
      String id, Map<String, dynamic> data) async {
    await supabase.from('beneficiaries').update(data).eq('id', id);
    // ✅ جديد: تسجيل "مين عدّل وإمتى" — بعد نجاح التحديث فعليًا بس
    await _logBeneficiaryActivity(id, 'updated');
  }

  // ⚠️ نفس الملاحظة: خليه يرمي الـ exception عشان الشاشة اللي بتستدعيه
  // (زي _delete في data_table_screen) تقدر توري رسالة خطأ حقيقية.
  static Future<void> deleteBeneficiary(String id) async {
    await supabase.from('beneficiaries').delete().eq('id', id);
  }

  static Future<List<String>> fetchBeneficiaryFiles(
      String beneficiaryId) async {
    try {
      if (beneficiaryId.isEmpty) return [];
      final res = await supabase
          .from('beneficiary_files')
          .select('file_name')
          .eq('beneficiary_id', beneficiaryId);
      return List<Map<String, dynamic>>.from(res)
          .map((e) => e['file_name'] as String)
          .toList();
    } catch (e) {
      return [];
    }
  }

  // ✅ جديد: بتجيب ملفات كل المستفيدين المطلوبين بـ query واحد بدل ما تعمل loop
  static Future<Map<String, List<String>>> fetchAllBeneficiaryFiles(
      List<String> beneficiaryIds) async {
    if (beneficiaryIds.isEmpty) return {};
    try {
      final res = await supabase
          .from('beneficiary_files')
          .select('beneficiary_id, file_name')
          .inFilter('beneficiary_id', beneficiaryIds);

      final map = <String, List<String>>{};
      for (final row in List<Map<String, dynamic>>.from(res)) {
        final id = row['beneficiary_id'] as String;
        final file = row['file_name'] as String;
        map.putIfAbsent(id, () => []).add(file);
      }
      return map;
    } catch (e) {
      return {};
    }
  }

  // ⚠️ من غير try/catch عن قصد: case_details_screen بيعمل optimistic update
  // (بيغيّر الشكل فورًا) وبيرجّعه لو فشل — وده مبني على إن الـ exception
  // فعلاً توصله. لو ابتلعناها هنا، الشاشة هتفضل واهمة إن التعديل اتحفظ.
  static Future<void> toggleBeneficiaryFile(
      String beneficiaryId, String fileName, bool add) async {
    if (add) {
      await supabase.from('beneficiary_files').upsert({
        'beneficiary_id': beneficiaryId,
        'file_name': fileName,
      });
    } else {
      await supabase
          .from('beneficiary_files')
          .delete()
          .eq('beneficiary_id', beneficiaryId)
          .eq('file_name', fileName);
    }
    // ✅ جديد: تسجيل في سجل النشاط إن الملفات المرتبطة اتغيّرت
    await _logBeneficiaryActivity(
      beneficiaryId,
      'updated',
      detail: add ? 'أضاف ملف: $fileName' : 'أزال ملف: $fileName',
    );
  }

  // ================== ✅ جديد: المشروعات المستفيدة (beneficiary_projects) ==================

  static Future<List<String>> fetchBeneficiaryProjects(
      String beneficiaryId) async {
    try {
      if (beneficiaryId.isEmpty) return [];
      final res = await supabase
          .from('beneficiary_projects')
          .select('project_name')
          .eq('beneficiary_id', beneficiaryId);
      return List<Map<String, dynamic>>.from(res)
          .map((e) => e['project_name'] as String)
          .toList();
    } catch (e) {
      return [];
    }
  }

  // بتجيب مشروعات كل المستفيدين المطلوبين بـ query واحد (نفس فكرة fetchAllBeneficiaryFiles)
  // مفيدة لو هتعرض/تعمل سيرش بالمشروعات في شاشة قائمة المستفيدين
  static Future<Map<String, List<String>>> fetchAllBeneficiaryProjects(
      List<String> beneficiaryIds) async {
    if (beneficiaryIds.isEmpty) return {};
    try {
      final res = await supabase
          .from('beneficiary_projects')
          .select('beneficiary_id, project_name')
          .inFilter('beneficiary_id', beneficiaryIds);

      final map = <String, List<String>>{};
      for (final row in List<Map<String, dynamic>>.from(res)) {
        final id = row['beneficiary_id'] as String;
        final project = row['project_name'] as String;
        map.putIfAbsent(id, () => []).add(project);
      }
      return map;
    } catch (e) {
      return {};
    }
  }

  // ⚠️ من غير try/catch عن قصد — نفس سبب toggleBeneficiaryFile بالظبط.
  static Future<void> toggleBeneficiaryProject(
      String beneficiaryId, String projectName, bool add) async {
    if (add) {
      // onConflict لازم الـ unique constraint اللي في الـ SQL (beneficiary_id, project_name)
      // عشان الـ upsert يعرف يمنع التكرار صح
      await supabase.from('beneficiary_projects').upsert(
        {
          'beneficiary_id': beneficiaryId,
          'project_name': projectName,
        },
        onConflict: 'beneficiary_id,project_name',
      );
    } else {
      await supabase
          .from('beneficiary_projects')
          .delete()
          .eq('beneficiary_id', beneficiaryId)
          .eq('project_name', projectName);
    }
    // ✅ جديد: تسجيل في سجل النشاط إن المشروعات المستفيدة اتغيّرت
    await _logBeneficiaryActivity(
      beneficiaryId,
      'updated',
      detail: add ? 'أضاف مشروع: $projectName' : 'أزال مشروع: $projectName',
    );
  }

  // ✅ جديد: تسجيل نشاط الحالة (إنشاء/تعديل) — best-effort دايمًا (ملفوفة
  // بـ try/catch من جوّاها) عشان فشل التسجيل نفسه ميأثرش على العملية
  // الأساسية اللي نجحت بالفعل قبل ما نوصل هنا
  static Future<void> _logBeneficiaryActivity(
      String beneficiaryId, String action, {String? detail}) async {
    try {
      final row = {
        'beneficiary_id': beneficiaryId,
        'actor_id': supabase.auth.currentUser?.id,
        'actor_name': _cachedName ?? 'غير معروف',
        'action': action,
        if (detail != null) 'detail': detail,
      };
      await supabase.from('beneficiary_activity_log').insert(row);
    } catch (e) {
      debugPrint('⚠️ activity log insert failed: $e');
    }
  }

  // ✅ جديد: جلب سجل النشاط بتاع حالة معيّنة (للأدمن بس — متحقق منها في
  // الواجهة وفي RLS الاتنين)
  static Future<List<Map<String, dynamic>>> fetchBeneficiaryActivityLog(
      String beneficiaryId) async {
    try {
      final res = await supabase
          .from('beneficiary_activity_log')
          .select()
          .eq('beneficiary_id', beneficiaryId)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      return [];
    }
  }

  // ============================================================================

  static Future<List<Map<String, dynamic>>> fetchProfiles() async {
    try {
      final res = await supabase.from('profiles').select();
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      return [];
    }
  }

  // ⚠️ من غير try/catch عن قصد (زي updateBeneficiary بالظبط) — عشان الشاشة
  // اللي بتنادي الميثود دي تقدر تعرف لو الحفظ فشل فعلاً وتوري رسالة صح.
  static Future<void> insertProfile(Map<String, dynamic> data) async {
    await supabase.from('profiles').insert(data);
  }

  static Future<void> updateProfile(
      String id, Map<String, dynamic> data) async {
    await supabase.from('profiles').update(data).eq('id', id);
  }

  static Future<void> updateProfileByEmail(
      String email, Map<String, dynamic> data) async {
    await supabase.from('profiles').update(data).eq('email', email);
  }

  static Future<String?> resetPassword(String email) async {
    try {
      await supabase.auth.resetPasswordForEmail(email);
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  static Future<void> deleteProfile(String id) async {
    // الحذف من جدول profiles لازم ينجح، فمن غير try/catch عن قصد
    await supabase.from('profiles').delete().eq('id', id);
    // استدعاء الـ edge function لحذف حساب الـ auth: عملية تانوية بعد نجاح
    // الحذف الأساسي، فبنسيبها best-effort (بنسجّل الخطأ بس من غير ما نفشّل
    // العملية كلها بسببها لو الـ profile اتحذف فعلاً)
    try {
      await supabase.functions.invoke('delete-user', body: {'userId': id});
    } catch (e) {
      debugPrint('⚠️ delete-user function failed for $id: $e');
    }
  }
  static Future<List<Map<String, dynamic>>> fetchEvaluations(String memberId) async {
  try {
    final res = await supabase.from('evaluations').select().eq('member_id', memberId);
    return List<Map<String, dynamic>>.from(res);
  } catch (e) {
    return [];
  }
}

static Future<Map<String, dynamic>?> insertEvaluation(Map<String, dynamic> data) async {
  try {
    final res = await supabase.from('evaluations').insert(data).select().single();
    return res;
  } catch (e) {
    return null;
  }
}

// ⚠️ من غير try/catch عن قصد — نفس السبب اللي فوق.
static Future<void> updateEvaluation(String id, Map<String, dynamic> data) async {
  await supabase.from('evaluations').update(data).eq('id', id);
}

static Future<void> deleteEvaluation(String id) async {
  await supabase.from('evaluations').delete().eq('id', id);
}

  static Future<void> resetDeviceId(String userId) async {
    await supabase
        .from('profiles')
        .update({'device_id': null})
        .eq('id', userId);
  }

  // ✅ جديد: بيدوّر على عضو (profile) عنده نفس الرقم القومي (للتحقق من
  // التكرار قبل إضافة عضو جديد من شاشة "أبطال الحكاية")
  static Future<Map<String, dynamic>?> findProfileByNationalId(
      String nationalId) async {
    final trimmed = nationalId.trim();
    if (trimmed.isEmpty) return null;
    final res = await supabase
        .from('profiles')
        .select()
        .eq('national_id', trimmed)
        .limit(1);
    final list = List<Map<String, dynamic>>.from(res);
    return list.isEmpty ? null : list.first;
  }

  // ✅ جديد: بيدوّر على مستفيد عنده نفس الرقم القومي (للتحقق من التكرار
  // قبل إضافة حالة جديدة). بيرجع أول نتيجة لو لقى، أو null لو مفيش.
  static Future<Map<String, dynamic>?> findBeneficiaryByNationalId(
      String nationalId) async {
    final trimmed = nationalId.trim();
    if (trimmed.isEmpty) return null;
    final res = await supabase
        .from('beneficiaries')
        .select()
        .eq('national_id', trimmed)
        .limit(1);
    final list = List<Map<String, dynamic>>.from(res);
    return list.isEmpty ? null : list.first;
  }
}
