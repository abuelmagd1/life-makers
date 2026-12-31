// skills_table_screen.dart
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:excel/excel.dart' hide Border;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'dart:async';
import 'colors.dart';
import 'app_background.dart';
import 'ui_helpers.dart';
import 'skill_data.dart';
import 'supabase_service.dart';
import 'evaluation_list_screen.dart';

const List<String> committees = [
  'مجلس إدارة',
  'مشروعات ثابتة',
  'مشروعات غير ثابتة',
  'ميديا',
  'مهارات',
  'علاقات عامة',
  'صناع بكره',
];

class SkillsTableScreen extends StatefulWidget {
  const SkillsTableScreen({super.key});

  @override
  State<SkillsTableScreen> createState() => _SkillsTableScreenState();
}

class _SkillsTableScreenState extends State<SkillsTableScreen>
    with SingleTickerProviderStateMixin {
  List<SkillData> skills = [];
  String q = '';
  String role = 'volunteer';
  RealtimeChannel? _channel;

  // ✅ جديد: كانت الشاشة دي من غير أي مؤشر تحميل — لو النت بطيء كانت
  // بتظهر فاضية (جدول من غير صفوف) من غير أي تفسير للمستخدم
  bool isLoading = true;
  bool hasError = false;

  bool _showSplash = true;
  late AnimationController _animCtrl;
  late Animation<double> _fadeAnim;

  final String _fullText = 'امتنان  •  انتماء  •  اثر';
  String _typedText = '';
  Timer? _typeTimer;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeInOut);
    _animCtrl.forward();
    _startTypewriter();
    _init();
    _subscribeRealtime();
  }

  void _startTypewriter() {
    int index = 0;
    _typeTimer = Timer.periodic(const Duration(milliseconds: 60), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (index < _fullText.length) {
        setState(() => _typedText = _fullText.substring(0, index + 1));
        index++;
      } else {
        timer.cancel();
        if (!mounted) return;
        _animCtrl.reverse().then((_) {
          if (mounted) setState(() => _showSplash = false);
        });
      }
    });
  }

  void _subscribeRealtime() {
    _channel = supabase
        .channel('profiles_realtime')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'profiles',
          callback: (payload) => fetchSkills(),
        )
        .subscribe();
  }

  @override
  void dispose() {
    _typeTimer?.cancel();
    _animCtrl.dispose();
    _channel?.unsubscribe();
    super.dispose();
  }

  Future<void> _init() async {
    await SupabaseService.loadRole();
    if (mounted) setState(() => role = SupabaseService.getRole() ?? 'volunteer');
    await fetchSkills();
  }

  Future<void> fetchSkills() async {
    if (mounted) setState(() { isLoading = true; hasError = false; });
    try {
      final data = await SupabaseService.fetchProfiles();
      const roleOrder = {'admin': 0, 'leader': 1, 'member': 2, 'volunteer': 3};
      if (mounted) {
        setState(() {
          skills = data
              .map((e) => SkillData(
                    name: e['full_name'] ?? '',
                    role: e['role'] ?? '',
                    email: e['email'] ?? '',
                    phone: e['phone'] ?? '',
                    id: e['id'] ?? '',
                    nationalId: e['national_id'] ?? '',
                    committee: e['committee'] ?? '',
                  ))
              .toList()
            ..sort((a, b) => (roleOrder[a.role] ?? 4).compareTo(roleOrder[b.role] ?? 4));
          isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ fetchSkills error: $e');
      if (mounted) setState(() { isLoading = false; hasError = true; });
    }
  }

  bool get canEdit => role == 'admin';
  // ✅ عدّلنا هنا: بعد تحديث نظام الأدوار، العضو والليدر الاتنين مايشوفوش
  // بيانات التواصل (إيميل/تليفون/رقم قومي) — الأدمن بس اللي يشوفها كاملة
  bool get _hideContactColumns => role == 'member' || role == 'leader';
  // ✅ جديد: هل المستخدم الحالي ليدر، ولجنته إيه (عشان زرار "تقييم" يظهر
  // بس لأعضاء نفس لجنته)
  bool get isLeader => role == 'leader';
  String? get _myCommittee => SupabaseService.getCommittee();
  // ✅ باج كان موجود: كان بيتحقق بس من تطابق اللجنة، مش من دور الشخص
  // قدامه. يعني لو ليدر تاني (أو الأدمن) في نفس اللجنة، أو حتى الليدر
  // نفسه في صفه، كان الزرار بيظهر برضو. دلوقتي لازم الشخص يكون دوره
  // "عضو" فعلاً، مش أي حد تاني بيشارك نفس اسم اللجنة.
  bool _canEvaluate(SkillData s) =>
      canEdit || (isLeader && s.role == 'member' && s.committee == _myCommittee);

  // ✅ جديد: فلتر "أعضاء لجنتي بس" — مفيد للّيدر عشان يلاقي بسرعة مين
  // محتاج يقيّمه من غير ما يدوّر في قائمة كل الأعضاء
  bool _myCommitteeOnly = false;

  List<SkillData> get displayed => skills
      .where((s) =>
          s.name.contains(q) ||
          s.email.contains(q) ||
          s.role.contains(q) ||
          s.phone.contains(q) ||
          s.nationalId.contains(q) ||
          s.committee.contains(q))
      .where((s) => !_myCommitteeOnly || (s.role == 'member' && s.committee == _myCommittee))
      .toList();

  // ✅ جديد: بيتحقق لو الرقم القومي ده مسجل قبل كده لعضو تاني، ولو لقى
  // نتيجة بيسأل المستخدم يتأكد قبل ما يكمل — بيرجع true لو نقدر نكمل
  Future<bool> _confirmProceedDespiteDuplicateNationalId(String nationalId) async {
    final trimmed = nationalId.trim();
    if (trimmed.isEmpty) return true; // مفيش رقم قومي، مفيش حاجة نتحقق منها

    Map<String, dynamic>? existingMatch;
    try {
      existingMatch = await SupabaseService.findProfileByNationalId(trimmed);
    } catch (e) {
      debugPrint('❌ duplicate national id check error: $e');
      // تعذر التحقق (مثلاً مفيش نت) — منمنعش الإضافة بسبب فشل التحقق نفسه
      return true;
    }

    if (existingMatch == null) return true;
    if (!mounted) return true;

    final existingName = existingMatch['full_name'] ?? '';
    final proceed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('الرقم القومي مسجل بالفعل', textAlign: TextAlign.center),
        content: Text(
          'في عضو مسجل بنفس الرقم القومي باسم "$existingName".\nتحب تضيف العضو ده برضو؟',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('أضف برضو', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    return proceed ?? false;
  }

  Future<void> _delete(SkillData s) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('هل تريد حذف هذا العضو؟', textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('لا'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('نعم', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    // ✅ لُفّت بـ try/catch — بعد ما deleteProfile بقى يسيب الأخطاء تطلع بره
    try {
      await SupabaseService.deleteProfile(s.id);
      if (mounted) showSuccessSnack(context, 'تم الحذف بنجاح');
    } catch (e) {
      debugPrint('❌ delete profile error: $e');
      if (mounted) showErrorSnack(context, 'حصل خطأ أثناء الحذف، حاول تاني');
    }
  }

  List<String> _headersFor(int option) {
    return option == 1
        ? ['الاسم', 'اللجنة', '#']
        : ['الاسم', 'اللجنة', 'التليفون', '#'];
  }

  List<String> _valuesFor(int option, SkillData s, int index) {
    final idx = '${index + 1}';
    final phoneMultiline = formatPhonesMultiline(s.phone);
    return option == 1
        ? [s.name, s.committee, idx]
        : [s.name, s.committee, phoneMultiline, idx];
  }

  List<String> _pdfOrder(List<String> row) {
    if (row.isEmpty) return row;
    final hash = row.last;
    final rest = row.sublist(0, row.length - 1);
    return [...rest.reversed, hash];
  }

  Future<void> _exportExcel(int option) async {
    final excel = Excel.createExcel();
    final sheet = excel['Sheet1'];
    sheet.isRTL = true;
    String ar(String t) => '\u202B$t\u202C';

    final headers = reorderForExcel(_headersFor(option));
    sheet.appendRow(headers.map((h) => TextCellValue(ar(h))).toList());

    final data = displayed;
    for (int i = 0; i < data.length; i++) {
      final values = reorderForExcel(_valuesFor(option, data[i], i));
      sheet.appendRow(values.map((v) => TextCellValue(ar(v))).toList());
    }

    final bytes = excel.encode();
    if (bytes == null) {
      if (mounted) showErrorSnack(context, 'فشل ترميز ملف الإكسل');
      return;
    }
    // ✅ باج كان موجود: الكتابة على الديسك من غير try/catch — لو فشلت
    // (مساحة تخزين، صلاحيات) كانت بتفشل بصمت من غير أي رسالة للمستخدم
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/أبطال_الحكاية.xlsx');
      await file.writeAsBytes(bytes);
      if (!mounted) return;
      await saveOrShareFile(context, file, 'أبطال_الحكاية.xlsx');
    } catch (e) {
      debugPrint('❌ excel export error: $e');
      if (mounted) showErrorSnack(context, 'حصل خطأ أثناء تجهيز الملف: $e');
    }
  }

  Future<void> _exportPdf(int option) async {
    final data = displayed;
    if (data.isEmpty) {
      if (mounted) showErrorSnack(context, 'لا توجد بيانات لتصديرها');
      return;
    }

    pw.Font arabicFont;
    try {
      final fontData = await rootBundle.load('assets/fonts/arabic.ttf');
      arabicFont = pw.Font.ttf(fontData);
    } catch (e) {
      if (mounted) showErrorSnack(context, 'تعذر تحميل الخط العربي: $e');
      return;
    }

    final style = pw.TextStyle(font: arabicFont, fontSize: 11);
    final headerStyle = pw.TextStyle(font: arabicFont, fontSize: 20, fontWeight: pw.FontWeight.bold);
    final colStyle = pw.TextStyle(font: arabicFont, fontSize: 11, fontWeight: pw.FontWeight.bold);

    final headers = _pdfOrder(_headersFor(option));

    // ✅ باج كان موجود: بناء الجدول وكتابة الملف من غير try/catch — لو
    // فشلت أي خطوة كانت بتفشل بصمت من غير أي رسالة للمستخدم
    try {
      final rows = <pw.TableRow>[
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey300),
          children: headers
              .map((h) => pw.Padding(
                    padding: const pw.EdgeInsets.all(6),
                    child: pw.Text(h, style: colStyle, textAlign: pw.TextAlign.center, textDirection: pw.TextDirection.rtl),
                  ))
              .toList(),
        ),
      ];

      for (int i = 0; i < data.length; i++) {
        final values = _pdfOrder(_valuesFor(option, data[i], i));
        rows.add(
          pw.TableRow(
            children: values
                .map((v) => pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text(v.isEmpty ? '-' : v, style: style, textAlign: pw.TextAlign.center, textDirection: pw.TextDirection.rtl),
                    ))
                .toList(),
          ),
        );
      }

      final pdf = pw.Document();
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          textDirection: pw.TextDirection.rtl,
          build: (pw.Context context) => [
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text('أبطال الحكاية', style: headerStyle, textDirection: pw.TextDirection.rtl),
            ),
            pw.SizedBox(height: 20),
            pw.Table(border: pw.TableBorder.all(), children: rows),
          ],
        ),
      );

      final bytes = await pdf.save();
      if (bytes.isEmpty) {
        if (mounted) showErrorSnack(context, 'الملف اتولد فاضي');
        return;
      }

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/أبطال_الحكاية.pdf');
      await file.writeAsBytes(bytes);
      if (!mounted) return;
      await saveOrShareFile(context, file, 'أبطال_الحكاية.pdf');
    } catch (e) {
      debugPrint('❌ pdf export error: $e');
      if (mounted) showErrorSnack(context, 'حصل خطأ أثناء تجهيز الملف: $e');
    }
  }

  void _showDownloadDialog() {
    final options = [
      {'label': 'الاسم + اللجنة', 'value': 1},
      {'label': 'الاسم + اللجنة + التليفون', 'value': 2},
    ];

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('اختر البيانات المطلوبة', textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: options
              .map((o) => ListTile(
                    title: Text(o['label'] as String, textAlign: TextAlign.right),
                    onTap: () {
                      Navigator.pop(context);
                      _showFormatDialog(o['value'] as int);
                    },
                  ))
              .toList(),
        ),
      ),
    );
  }

  void _showFormatDialog(int option) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('تحميل بصيغة', textAlign: TextAlign.center),
        content: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.table_chart, color: Colors.white),
              label: const Text('Excel', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              onPressed: () {
                Navigator.pop(context);
                _exportExcel(option);
              },
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
              label: const Text('PDF', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () {
                Navigator.pop(context);
                _exportPdf(option);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showAddDialog() {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final niCtrl = TextEditingController();
    String selectedRole = 'member';
    String selectedCommittee = committees.first;
    final roles = ['admin', 'leader', 'member', 'volunteer'];
    String? err;
    bool submitting = false;

    void disposeControllers() {
      nameCtrl.dispose();
      emailCtrl.dispose();
      passCtrl.dispose();
      phoneCtrl.dispose();
      niCtrl.dispose();
    }

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('إضافة عضو جديد', textAlign: TextAlign.right),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  controller: nameCtrl,
                  textAlign: TextAlign.right,
                  decoration: const InputDecoration(hintText: 'الاسم *')),
              const SizedBox(height: 10),
              TextField(
                  controller: phoneCtrl,
                  textAlign: TextAlign.right,
                  decoration: const InputDecoration(hintText: 'التليفون *')),
              const SizedBox(height: 10),
              TextField(
                  controller: niCtrl,
                  textAlign: TextAlign.right,
                  decoration: const InputDecoration(hintText: 'الرقم القومي (اختياري)')),
              const SizedBox(height: 10),
              DropdownButton<String>(
                value: selectedRole,
                isExpanded: true,
                items: roles.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                onChanged: (v) => setS(() => selectedRole = v!),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: const Text('اللجنة', style: TextStyle(color: Colors.grey)),
              ),
              DropdownButton<String>(
                value: selectedCommittee,
                isExpanded: true,
                items: committees.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setS(() => selectedCommittee = v!),
              ),
              const Divider(height: 24),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
                ),
                child: const Text(
                  'بيانات تسجيل الدخول — اختياري\n'
                  'خليها فاضية لو العضو مش هيستخدم الأبليكشن',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: Colors.blue, fontSize: 12),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                  controller: emailCtrl,
                  textAlign: TextAlign.right,
                  decoration: const InputDecoration(hintText: 'الإيميل (اختياري)')),
              const SizedBox(height: 10),
              TextField(
                  controller: passCtrl,
                  obscureText: true,
                  textAlign: TextAlign.right,
                  decoration: const InputDecoration(hintText: 'كلمة السر (اختياري)')),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(err!, style: const TextStyle(color: Colors.red, fontSize: 12)),
              ],
            ]),
          ),
          actions: [
            TextButton(
                onPressed: submitting
                    ? null
                    : () => Navigator.pop(context),
                child: const Text('إلغاء')),
            ElevatedButton(
              // ✅ منع الضغط المزدوج وقت الإرسال
              onPressed: submitting
                  ? null
                  : () async {
                if (nameCtrl.text.trim().isEmpty || phoneCtrl.text.trim().isEmpty) {
                  setS(() => err = 'الاسم والتليفون مطلوبان');
                  return;
                }

                setS(() { submitting = true; err = null; });
                try {
                  // ✅ نتحقق من تكرار الرقم القومي قبل الإضافة
                  final proceed =
                      await _confirmProceedDespiteDuplicateNationalId(niCtrl.text);
                  if (!proceed) {
                    setS(() => submitting = false);
                    return;
                  }

                  if (emailCtrl.text.trim().isNotEmpty && passCtrl.text.trim().isNotEmpty) {
                    final error = await SupabaseService.signUp(
                      email: emailCtrl.text.trim(),
                      password: passCtrl.text.trim(),
                      fullName: nameCtrl.text.trim(),
                      phone: phoneCtrl.text.trim(),
                      nationalId: niCtrl.text.trim(),
                      role: selectedRole,
                    );
                    if (error != null) {
                      setS(() { err = error; submitting = false; });
                      return;
                    }
                    await SupabaseService.updateProfileByEmail(emailCtrl.text.trim(), {
                      'role': selectedRole,
                      'committee': selectedCommittee,
                    });
                  } else {
                    await SupabaseService.insertProfile({
                      'full_name': nameCtrl.text.trim(),
                      'phone': phoneCtrl.text.trim(),
                      'national_id': niCtrl.text.trim(),
                      'role': selectedRole,
                      'committee': selectedCommittee,
                    });
                  }
                  // ignore: use_build_context_synchronously
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  debugPrint('❌ add member error: $e');
                  setS(() { err = 'حصل خطأ، حاول تاني'; submitting = false; });
                }
              },
              child: submitting
                  ? const SizedBox(
                      width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('إضافة'),
            ),
          ],
        ),
      ),
    ).then((_) => disposeControllers());
  }

  void _showEditDialog(SkillData existing) {
    final n = TextEditingController(text: existing.name);
    final p = TextEditingController(text: existing.phone);
    final ni = TextEditingController(text: existing.nationalId);
    String selectedRole = existing.role;
    String selectedCommittee = existing.committee.isEmpty ? committees.first : existing.committee;
    final roles = ['admin', 'leader', 'member', 'volunteer'];
    String? err;
    bool submitting = false;

    void disposeControllers() {
      n.dispose();
      p.dispose();
      ni.dispose();
    }

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('تعديل بيانات العضو'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: n, decoration: const InputDecoration(hintText: 'الاسم')),
              const SizedBox(height: 10),
              TextField(controller: p, decoration: const InputDecoration(hintText: 'التليفون')),
              const SizedBox(height: 10),
              TextField(controller: ni, decoration: const InputDecoration(hintText: 'الرقم القومي')),
              const SizedBox(height: 10),
              DropdownButton<String>(
                value: selectedRole,
                isExpanded: true,
                items: roles.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                onChanged: (v) => setS(() => selectedRole = v!),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: const Text('اللجنة', style: TextStyle(color: Colors.grey)),
              ),
              DropdownButton<String>(
                value: selectedCommittee,
                isExpanded: true,
                items: committees.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setS(() => selectedCommittee = v!),
              ),
              // ✅ جديد: كانت الرسالة دي مش موجودة أصلًا في ديالوج التعديل
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(err!, style: const TextStyle(color: Colors.red, fontSize: 12)),
              ],
            ]),
          ),
          actions: [
            TextButton(
                onPressed: submitting
                    ? null
                    : () => Navigator.pop(context),
                child: const Text('إلغاء')),
            ElevatedButton(
              // ✅ لُفّت بـ try/catch — بعد ما updateProfile بقى يسيب الأخطاء
              // تطلع بره، من غير try/catch هنا كان ممكن يحصل exception غير
              // ملحوظ ومحدش يعرف إن التعديل فشل
              onPressed: submitting
                  ? null
                  : () async {
                setS(() { submitting = true; err = null; });
                try {
                  await SupabaseService.updateProfile(existing.id, {
                    'full_name': n.text,
                    'phone': p.text,
                    'national_id': ni.text,
                    'role': selectedRole,
                    'committee': selectedCommittee,
                  });
                  // ignore: use_build_context_synchronously
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  debugPrint('❌ edit member error: $e');
                  setS(() { err = 'حصل خطأ أثناء الحفظ، حاول تاني'; submitting = false; });
                }
              },
              child: submitting
                  ? const SizedBox(
                      width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('حفظ'),
            ),
          ],
        ),
      ),
    ).then((_) => disposeControllers());
  }

  @override
  Widget build(BuildContext context) {
    if (_showSplash) {
      return Scaffold(
        body: AppBackground(
          child: Center(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Text(
                _typedText,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: AppBackground(
        child: Column(
          children: [
            buildHeader('أبطال الحكاية'),
            const SizedBox(height: 8),
            buildSearchField((v) => setState(() => q = v)),
            // ✅ جديد: فلتر سريع للّيدر بس، يلاقي بيه أعضاء لجنته اللي محتاج يقيّمهم
            if (isLeader)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 2),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilterChip(
                    label: const Text('أعضاء لجنتي بس'),
                    avatar: const Icon(Icons.groups_2, size: 18),
                    selected: _myCommitteeOnly,
                    selectedColor: Colors.white.withValues(alpha: 0.9),
                    backgroundColor: Colors.white.withValues(alpha: 0.15),
                    labelStyle: TextStyle(
                        color: _myCommitteeOnly ? primaryNavy : Colors.white,
                        fontWeight: FontWeight.bold),
                    onSelected: (v) => setState(() => _myCommitteeOnly = v),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.download, color: Colors.white),
                  label: const Text('تحميل', style: TextStyle(color: Colors.white)),
                  style: ElevatedButton.styleFrom(backgroundColor: primaryNavy),
                  onPressed: _showDownloadDialog,
                ),
              ),
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)),
                child: isLoading
                    ? buildTableSkeleton(columns: canEdit || isLeader ? 6 : 5)
                    : hasError
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.error_outline, color: Colors.redAccent, size: 40),
                                const SizedBox(height: 10),
                                const Text('حصل خطأ في تحميل البيانات'),
                                const SizedBox(height: 10),
                                ElevatedButton(onPressed: fetchSkills, child: const Text('حاول تاني')),
                              ],
                            ),
                          )
                        // ✅ جديد: رسالة فاضية مخصصة لو الفلتر "أعضاء لجنتي بس"
                        // مفعّل ومفيش نتايج، بدل رسالة عامة مش واضحة السبب
                        : displayed.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Text(
                                    _myCommitteeOnly
                                        ? 'مفيش أعضاء مسجلين في لجنتك لسه'
                                        : 'لا توجد نتائج',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 15, color: Colors.black54),
                                  ),
                                ),
                              )
                            : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.vertical,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(Colors.grey[200]),
                      columns: [
                        const DataColumn(label: Text('#')),
                        // ✅ عدّلنا هنا: عمود الإجراءات بقى ظاهر لو المستخدم
                        // يقدر يعدّل عضو (أدمن) أو يقيّم حد على الأقل (أدمن
                        // أو ليدر عنده عضو من نفس لجنته)
                        if (canEdit || isLeader) const DataColumn(label: Text('الإجراءات')),
                        const DataColumn(label: Text('الاسم')),
                        const DataColumn(label: Text('دور')),
                        const DataColumn(label: Text('اللجنة')),
                        if (!_hideContactColumns) const DataColumn(label: Text('إيميل')),
                        if (!_hideContactColumns) const DataColumn(label: Text('تليفون')),
                        if (!_hideContactColumns) const DataColumn(label: Text('رقم قومي')),
                      ],
                      rows: displayed.asMap().entries.map((entry) {
                        final i = entry.key;
                        final s = entry.value;
                        // ✅ جديد: تمييز بصري خفيف لصف أي عضو في نفس لجنة الليدر
                        final isMyCommitteeRow =
                            isLeader && s.role == 'member' && s.committee == _myCommittee;
                        return DataRow(
                          color: isMyCommitteeRow
                              ? WidgetStateProperty.all(Colors.teal.withValues(alpha: 0.06))
                              : null,
                          cells: [
                          DataCell(Text('${i + 1}')),
                          if (canEdit || isLeader)
                            DataCell(Row(children: [
                              // ✅ زرار "تقييم" ظاهر بس لو المستخدم يقدر
                              // فعلاً يقيّم العضو ده (أدمن، أو ليدر ولجنته
                              // بتطابق لجنة العضو)
                              if (_canEvaluate(s)) ...[
                                Material(
                                  color: Colors.teal.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(20),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => EvaluationListScreen(member: s)),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: const [
                                          Icon(Icons.assignment_turned_in, color: Colors.teal, size: 16),
                                          SizedBox(width: 4),
                                          Text('تقييم',
                                              style: TextStyle(
                                                  color: Colors.teal,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12)),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              // ✅ تعديل/حذف عضو لسه للأدمن بس، زي ما كانت
                              if (canEdit) ...[
                                IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _delete(s)),
                                IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showEditDialog(s)),
                              ],
                            ])),
                          DataCell(Text(s.name)),
                          DataCell(Text(s.role)),
                          DataCell(Text(s.committee)),
                          if (!_hideContactColumns) DataCell(Text(s.email)),
                          if (!_hideContactColumns) DataCell(Text(s.phone)),
                          if (!_hideContactColumns) DataCell(Text(s.nationalId)),
                        ]);
                      }).toList(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: canEdit
          ? FloatingActionButton(
              onPressed: _showAddDialog,
              backgroundColor: primaryNavy,
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
    );
  }
}
