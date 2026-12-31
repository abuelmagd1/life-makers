import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'colors.dart';
import 'app_background.dart';
import 'ui_helpers.dart';
import 'evaluation_data.dart';
import 'skill_data.dart';
import 'skills_table_screen.dart' show committees;
import 'supabase_service.dart';

const List<String> _arabicMonths = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

class EvaluationEditScreen extends StatefulWidget {
  final SkillData member;
  final EvaluationData? existing;
  const EvaluationEditScreen({super.key, required this.member, this.existing});

  @override
  State<EvaluationEditScreen> createState() => _EvaluationEditScreenState();
}

class _EvaluationEditScreenState extends State<EvaluationEditScreen> {
  late EvaluationData original;
  bool saving = false;
  bool exporting = false;
  bool dirty = false;

  late TextEditingController leaderNameCtrl;
  late TextEditingController presentCtrl;
  late TextEditingController totalCtrl;
  late TextEditingController excusedCtrl;
  late TextEditingController unexcusedCtrl;
  late TextEditingController lateCtrl;
  late TextEditingController notesCtrl;

  late String selectedCommittee;
  String? selectedMonthName;
  int selectedYear = 2026;

  late int respScore;
  late int commScore;
  late int probScore;
  late int teamScore;
  late int initScore;
  late int rulesScore;

  late int intizamScore;
  late int iltizamScore;
  late int tasksQualityScore;
  late int extraScore;
  late int leaderScore;
  late int committeeScore;

  late List<List<TextEditingController>> taskCtrls;
  // يوم/شهر فقط لكل مهمة (من غير سنة)
  late List<int> taskDay;
  late List<int> taskMonth;

  // تاريخ التوقيع بنفس نظام يوم/شهر (من غير سنة) - فاضي لحد ما حد يختاره فعليًا
  int? signDay;
  int? signMonth;

  // ✅ الليدر مايقدرش يغيّر اللجنة (مقفولة على لجنته هو بس)، الأدمن يقدر يغيّرها عادي
  bool get _committeeLocked => SupabaseService.getRole() == 'leader';

  int get _completedSections {
    int done = 0;
    if (selectedMonthName != null && leaderNameCtrl.text.trim().isNotEmpty) done++;
    if (presentCtrl.text.trim().isNotEmpty && totalCtrl.text.trim().isNotEmpty) done++;
    if (taskCtrls.any((row) => row[1].text.trim().isNotEmpty)) done++;
    if (respScore > 0 || commScore > 0 || probScore > 0 || teamScore > 0 || initScore > 0 || rulesScore > 0) done++;
    if (leaderScore > 0) done++;
    return done;
  }

  // عدد أيام الشهر (فبراير بيتاخد 29 بالسماح، وباقي الشهور القصيرة 30)
  int _daysInMonth(int month) {
    switch (month) {
      case 2:
        return 29;
      case 4:
      case 6:
      case 9:
      case 11:
        return 30;
      default:
        return 31;
    }
  }

  // بيرجع [يوم, شهر] بس، بيتجاهل السنة لو موجودة في نص قديم
  List<int> _parseDayMonth(String raw) {
    final parts = raw.split('/');
    if (parts.length >= 2) {
      final month = (int.tryParse(parts[1].trim()) ?? 1).clamp(1, 12);
      final day = (int.tryParse(parts[0].trim()) ?? 1).clamp(1, _daysInMonth(month));
      return [day, month];
    }
    return [1, 1];
  }

  // بيحول "يوم/شهر" رقمي لعرض بشري زي "5 مارس" وقت تصدير الـ PDF
  String _formatDayMonth(String raw) {
    if (raw.trim().isEmpty) return raw;
    final parts = raw.split('/');
    if (parts.length >= 2) {
      final day = int.tryParse(parts[0].trim());
      final month = int.tryParse(parts[1].trim());
      if (day != null && month != null && month >= 1 && month <= 12) {
        return '$day ${_arabicMonths[month - 1]}';
      }
    }
    return raw;
  }

  @override
  void initState() {
    super.initState();
    original = widget.existing ??
        EvaluationData.empty(
          memberId: widget.member.id,
          memberName: widget.member.name,
          committee: widget.member.committee,
        );

    leaderNameCtrl = TextEditingController(text: original.leaderName);
    presentCtrl = TextEditingController(text: original.attendancePresent);
    totalCtrl = TextEditingController(text: original.attendanceTotal);
    excusedCtrl = TextEditingController(text: original.absenceExcused);
    unexcusedCtrl = TextEditingController(text: original.absenceUnexcused);
    lateCtrl = TextEditingController(text: original.lateCount);
    notesCtrl = TextEditingController(text: original.committeeNotes);

    selectedCommittee = committees.contains(original.committee)
        ? original.committee
        : (committees.contains(widget.member.committee) ? widget.member.committee : committees.first);

    _parseMonth(original.evalMonth);

    respScore = original.skillResponsibility;
    commScore = original.skillCommunication;
    probScore = original.skillProblemSolving;
    teamScore = original.skillTeamwork;
    initScore = original.skillInitiative;
    rulesScore = original.skillCommitmentRules;

    intizamScore = original.scoreIntizam;
    iltizamScore = original.scoreIltizam;
    tasksQualityScore = original.scoreTasksQuality;
    extraScore = original.scoreExtraPoints;
    leaderScore = original.leaderScore;
    committeeScore = original.committeeScore;

    taskCtrls = original.tasks
        .map((t) => [
              TextEditingController(text: t.date),
              TextEditingController(text: t.description),
              TextEditingController(text: t.commitment),
            ])
        .toList();

    taskDay = [];
    taskMonth = [];
    for (final t in original.tasks) {
      final parsed = _parseDayMonth(t.date);
      taskDay.add(parsed[0]);
      taskMonth.add(parsed[1]);
    }

    // لو مفيش تاريخ توقيع محفوظ، سيبه فاضي بدل ما نفرض قيمة افتراضية
    if (original.signatureDate.trim().isNotEmpty) {
      final signParsed = _parseDayMonth(original.signatureDate);
      signDay = signParsed[0];
      signMonth = signParsed[1];
    }

    for (final c in [
      leaderNameCtrl, presentCtrl, totalCtrl, excusedCtrl, unexcusedCtrl,
      lateCtrl, notesCtrl,
    ]) {
      c.addListener(_markDirty);
    }
    for (final row in taskCtrls) {
      for (final c in row) {
        c.addListener(_markDirty);
      }
    }
  }

  void _markDirty() {
    if (!dirty) setState(() => dirty = true);
  }

  void _parseMonth(String raw) {
    if (raw.trim().isEmpty) {
      selectedMonthName = null;
      selectedYear = 2026;
      return;
    }
    final parts = raw.trim().split(RegExp(r'\s+'));
    if (parts.isNotEmpty && _arabicMonths.contains(parts[0])) {
      selectedMonthName = parts[0];
      if (parts.length > 1) {
        final parsedYear = int.tryParse(parts[1]) ?? 2026;
        selectedYear = parsedYear < 2026 ? 2026 : parsedYear;
      }
    } else {
      selectedMonthName = null;
    }
  }

  String get _monthText => selectedMonthName == null ? '' : '$selectedMonthName $selectedYear';

  @override
  void dispose() {
    for (final c in [
      leaderNameCtrl, presentCtrl, totalCtrl, excusedCtrl, unexcusedCtrl,
      lateCtrl, notesCtrl,
    ]) {
      c.dispose();
    }
    for (final row in taskCtrls) {
      for (final c in row) {
        c.dispose();
      }
    }
    super.dispose();
  }

  void _addTaskRow() {
    setState(() {
      final row = [
        TextEditingController(text: '1/1'),
        TextEditingController(),
        TextEditingController(),
      ];
      for (final c in row) {
        c.addListener(_markDirty);
      }
      taskCtrls.add(row);
      taskDay.add(1);
      taskMonth.add(1);
      dirty = true;
    });
  }

  // ✅ بقى بيسأل تأكيد قبل الحذف
  Future<void> _removeTaskRow(int i) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('حذف المهمة؟', textAlign: TextAlign.center),
        content: const Text('هيتمسح وصف المهمة والتاريخ ومدى الالتزام، متأكد؟',
            textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!mounted) return;
    setState(() {
      for (final c in taskCtrls[i]) {
        c.dispose();
      }
      taskCtrls.removeAt(i);
      taskDay.removeAt(i);
      taskMonth.removeAt(i);
      dirty = true;
    });
  }

  // ✅ لو الشهر اتغيّر واليوم بقى أكبر من عدد أيامه، بيتظبط تلقائي
  void _updateTaskDate(int i, {int? day, int? month}) {
    setState(() {
      if (month != null) {
        taskMonth[i] = month;
        final maxDay = _daysInMonth(month);
        if (taskDay[i] > maxDay) taskDay[i] = maxDay;
      }
      if (day != null) taskDay[i] = day;
      taskCtrls[i][0].text = '${taskDay[i]}/${taskMonth[i]}';
      dirty = true;
    });
  }

  EvaluationData _collect() {
    return EvaluationData(
      id: original.id,
      memberId: widget.member.id,
      memberName: widget.member.name,
      committee: selectedCommittee,
      leaderName: leaderNameCtrl.text.trim(),
      evalMonth: _monthText,
      attendancePresent: presentCtrl.text.trim(),
      attendanceTotal: totalCtrl.text.trim(),
      absenceExcused: excusedCtrl.text.trim(),
      absenceUnexcused: unexcusedCtrl.text.trim(),
      lateCount: lateCtrl.text.trim(),
      tasks: taskCtrls
          .map((row) => TaskEntry(
                date: row[0].text.trim(),
                description: row[1].text.trim(),
                commitment: row[2].text.trim(),
              ))
          .toList(),
      committeeNotes: notesCtrl.text.trim(),
      skillResponsibility: respScore,
      skillCommunication: commScore,
      skillProblemSolving: probScore,
      skillTeamwork: teamScore,
      skillInitiative: initScore,
      skillCommitmentRules: rulesScore,
      scoreIntizam: intizamScore,
      scoreIltizam: iltizamScore,
      scoreTasksQuality: tasksQualityScore,
      scoreExtraPoints: extraScore,
      leaderScore: leaderScore,
      committeeScore: committeeScore,
      signatureDate: (signDay != null && signMonth != null) ? '$signDay/$signMonth' : '',
    );
  }

  Future<bool> _confirmDiscard() async {
    if (!dirty) return true;
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('تجاهل التعديلات؟', textAlign: TextAlign.center),
        content: const Text('في تعديلات لسه مش متحفوظة، عايز تسيب الصفحة من غير حفظ؟',
            textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('كمّل تعديل')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تجاهل', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  // ✅ لُفّت العملية كلها بـ try/catch — بعد ما insertEvaluation/updateEvaluation
  // بقوا يسيبوا الأخطاء تطلع بره، من غير try/catch هنا كان ممكن الـ spinner
  // يفضل شغال للأبد ومفيش رسالة توضح للمستخدم إن الحفظ فشل.
  Future<void> _save() async {
    if (selectedMonthName == null) {
      showErrorSnack(context, 'اختار الشهر الأول');
      return;
    }
    setState(() => saving = true);
    final toSave = _collect();
    try {
      bool success;
      if (toSave.id.isEmpty) {
        final inserted = await SupabaseService.insertEvaluation(toSave.toMap());
        success = inserted != null;
      } else {
        await SupabaseService.updateEvaluation(toSave.id, toSave.toMap());
        success = true;
      }
      if (!context.mounted) return;
      setState(() => saving = false);
      if (success) {
        dirty = false;
        // ignore: use_build_context_synchronously
        showSuccessSnack(context, 'تم الحفظ بنجاح');
        // ignore: use_build_context_synchronously
        Navigator.pop(context, true);
      } else {
        // ignore: use_build_context_synchronously
        showErrorSnack(context, 'حصل خطأ، حاول تاني');
      }
    } catch (e) {
      debugPrint('❌ save evaluation error: $e');
      if (!context.mounted) return;
      setState(() => saving = false);
      // ignore: use_build_context_synchronously
      showErrorSnack(context, 'حصل خطأ أثناء الحفظ، حاول تاني');
    }
  }

  Future<void> _exportPdf() async {
    setState(() => exporting = true);
    final d = _collect();
    pw.Font arabicFont;
    pw.Font arabicBold;
    try {
      final fontData = await rootBundle.load('assets/fonts/arabic.ttf');
      arabicFont = pw.Font.ttf(fontData);
      arabicBold = arabicFont;
      try {
        final boldData = await rootBundle.load('assets/fonts/arabic_bold.ttf');
        arabicBold = pw.Font.ttf(boldData);
      } catch (_) {}
    } catch (e) {
      if (context.mounted) {
        setState(() => exporting = false);
        // ignore: use_build_context_synchronously
        showErrorSnack(context, 'تعذر تحميل الخط العربي: $e');
      }
      return;
    }

    // ✅ باج كان موجود: من هنا لحد نهاية الميثود مكنش فيه try/catch خالص —
    // أي فشل (مساحة تخزين، صلاحيات، أي حاجة وقت بناء الجدول) كان بيسيب
    // الـ spinner شغال للأبد من غير رسالة خطأ للمستخدم.
    try {
      const headerBlue = PdfColor.fromInt(0xFFDCE9F5);
    const rowGrey = PdfColor.fromInt(0xFFF2F2F2);
    final borderColor = PdfColors.grey600;

    final titleStyle = pw.TextStyle(font: arabicBold, fontSize: 15, fontWeight: pw.FontWeight.bold);
    final sectionStyle = pw.TextStyle(font: arabicBold, fontSize: 11.5, fontWeight: pw.FontWeight.bold);
    final labelStyle = pw.TextStyle(font: arabicBold, fontSize: 9, fontWeight: pw.FontWeight.bold);
    final valueStyle = pw.TextStyle(font: arabicFont, fontSize: 9);
    final cellStyle = pw.TextStyle(font: arabicFont, fontSize: 9);
    final headerCellStyle = pw.TextStyle(font: arabicBold, fontSize: 9, fontWeight: pw.FontWeight.bold);

    // القيمة على شمال التسمية (label يمين، value شمال)
    pw.Widget infoField(String label, String value) {
      return pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey500, width: 0.7)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.Text(label, style: labelStyle, textDirection: pw.TextDirection.rtl),
              pw.SizedBox(width: 6),
              pw.Expanded(
                child: pw.Text(value.isEmpty ? ' ' : value,
                    style: valueStyle, textAlign: pw.TextAlign.center, textDirection: pw.TextDirection.rtl),
              ),
            ],
          ),
        ),
      );
    }

    pw.Widget tableCell(String text, {bool header = false, PdfColor? bg}) => pw.Container(
          color: bg,
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3.5),
          alignment: pw.Alignment.center,
          child: pw.Text(
            text.isEmpty ? '—' : text,
            style: header ? headerCellStyle : cellStyle,
            textAlign: pw.TextAlign.center,
            textDirection: pw.TextDirection.rtl,
          ),
        );

    final attendanceTable = pw.Table(
      border: pw.TableBorder.all(color: borderColor, width: 0.6),
      columnWidths: const {0: pw.FlexColumnWidth(1), 1: pw.FlexColumnWidth(2)},
      children: [
        pw.TableRow(children: [
          tableCell('التقييم', header: true, bg: headerBlue),
          tableCell('البند', header: true, bg: headerBlue),
        ]),
        pw.TableRow(children: [
          tableCell('${d.attendancePresent.isEmpty ? '_' : d.attendancePresent} / ${d.attendanceTotal.isEmpty ? '_' : d.attendanceTotal}'),
          tableCell('نسبة حضور الاجتماعات'),
        ]),
        pw.TableRow(children: [
          tableCell('بعذر: ${d.absenceExcused.isEmpty ? '0' : d.absenceExcused} / بدون عذر: ${d.absenceUnexcused.isEmpty ? '0' : d.absenceUnexcused}'),
          tableCell('عدد مرات الغياب'),
        ]),
        pw.TableRow(children: [tableCell(d.lateCount), tableCell('عدد مرات التأخير')]),
      ],
    );

    final tasksRows = d.tasks
        .where((t) => !t.isEmpty)
        .map((t) => pw.TableRow(children: [
              tableCell(t.commitment),
              tableCell(t.description),
              tableCell(_formatDayMonth(t.date)),
            ]))
        .toList();
    if (tasksRows.isEmpty) {
      tasksRows.add(pw.TableRow(children: [tableCell(''), tableCell(''), tableCell('')]));
    }

    final tasksTable = pw.Table(
      border: pw.TableBorder.all(color: borderColor, width: 0.6),
      columnWidths: const {0: pw.FlexColumnWidth(1.4), 1: pw.FlexColumnWidth(2), 2: pw.FlexColumnWidth(1)},
      children: [
        pw.TableRow(children: [
          tableCell('مدى الالتزام بموعد التسليم', header: true, bg: headerBlue),
          tableCell('وصف المهمة', header: true, bg: headerBlue),
          tableCell('التاريخ', header: true, bg: headerBlue),
        ]),
        ...tasksRows,
      ],
    );

    final skillsTable = pw.Table(
      border: pw.TableBorder.all(color: borderColor, width: 0.6),
      children: [
        pw.TableRow(children: [
          tableCell('التقييم', header: true, bg: headerBlue),
          tableCell('المهارة', header: true, bg: headerBlue),
          tableCell('التقييم', header: true, bg: headerBlue),
          tableCell('المهارة', header: true, bg: headerBlue),
        ]),
        pw.TableRow(children: [
          tableCell('${d.skillTeamwork} / 10'),
          tableCell('العمل الجماعي'),
          tableCell('${d.skillResponsibility} / 10'),
          tableCell('تحمل المسؤولية'),
        ]),
        pw.TableRow(children: [
          tableCell('${d.skillInitiative} / 10'),
          tableCell('المبادرة'),
          tableCell('${d.skillCommunication} / 10'),
          tableCell('التواصل'),
        ]),
        pw.TableRow(children: [
          tableCell('${d.skillCommitmentRules} / 10'),
          tableCell('الالتزام بقواعد الجمعية'),
          tableCell('${d.skillProblemSolving} / 10'),
          tableCell('حل المشكلات'),
        ]),
      ],
    );

    final finalTable = pw.Table(
      border: pw.TableBorder.all(color: borderColor, width: 0.6),
      columnWidths: const {0: pw.FlexColumnWidth(1.3), 1: pw.FlexColumnWidth(2.2)},
      children: [
        pw.TableRow(decoration: const pw.BoxDecoration(color: rowGrey), children: [
          tableCell('${d.scoreIntizam} / 25'),
          tableCell('الانتظام', header: true),
        ]),
        pw.TableRow(children: [
          tableCell('${d.scoreIltizam} / 15'),
          tableCell('الالتزام', header: true),
        ]),
        pw.TableRow(decoration: const pw.BoxDecoration(color: rowGrey), children: [
          tableCell('${d.scoreTasksQuality} / 30'),
          tableCell('جودة التاسكات', header: true),
        ]),
        pw.TableRow(children: [
          tableCell('${d.scoreExtraPoints} / 30'),
          tableCell('نقاط إضافية', header: true),
        ]),
        pw.TableRow(decoration: const pw.BoxDecoration(color: rowGrey), children: [
          tableCell('تقييم لجنة مهارات: ${d.committeeScore} / 100'),
          tableCell('تقييم الليدر: ${d.leaderScore} / 100', header: true),
        ]),
      ],
    );

    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        textDirection: pw.TextDirection.rtl,
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Center(
              child: pw.Text('جمعية صناع حياة المحمودية',
                  style: titleStyle, textDirection: pw.TextDirection.rtl),
            ),
            pw.Divider(thickness: 0.8, color: PdfColors.grey700),
            pw.SizedBox(height: 4),
            pw.Center(
              child: pw.Text('استمارة متابعة وتقييم', style: sectionStyle, textDirection: pw.TextDirection.rtl),
            ),
            pw.SizedBox(height: 8),

            pw.Row(children: [
              infoField('اسم العضو/المتطوع:', d.memberName),
              pw.SizedBox(width: 8),
              infoField('اللجنة:', d.committee),
            ]),
            pw.Row(children: [
              infoField('اسم الليدر:', d.leaderName),
              pw.SizedBox(width: 8),
              infoField('الشهر:', d.evalMonth),
            ]),
            pw.SizedBox(height: 10),

            pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text('أولًا: الانتظام', style: sectionStyle, textDirection: pw.TextDirection.rtl)),
            pw.SizedBox(height: 4),
            attendanceTable,
            pw.SizedBox(height: 10),

            pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text('ثانيًا: المهمات', style: sectionStyle, textDirection: pw.TextDirection.rtl)),
            pw.SizedBox(height: 4),
            tasksTable,
            if (d.committeeNotes.isNotEmpty) ...[
              pw.SizedBox(height: 4),
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text('ملاحظات رئيس اللجنة: ${d.committeeNotes}',
                    style: valueStyle, textDirection: pw.TextDirection.rtl),
              ),
            ],
            pw.SizedBox(height: 10),

            pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text('ثالثًا: المهارات', style: sectionStyle, textDirection: pw.TextDirection.rtl)),
            pw.SizedBox(height: 4),
            skillsTable,
            pw.SizedBox(height: 12),

            pw.Center(child: pw.Text('التقييم النهائي', style: sectionStyle, textDirection: pw.TextDirection.rtl)),
            pw.SizedBox(height: 4),
            finalTable,

            pw.SizedBox(height: 16),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('توقيع رئيس المجلس: ..........................',
                    style: valueStyle, textDirection: pw.TextDirection.rtl),
                pw.Text('التاريخ: ${d.signatureDate.isEmpty ? '__ / __' : _formatDayMonth(d.signatureDate)}',
                    style: valueStyle, textDirection: pw.TextDirection.rtl),
              ],
            ),
          ],
        ),
      ),
    );

    final bytes = await pdf.save();
    final dir = await getTemporaryDirectory();
    final fileName = 'تقييم_${d.memberName}_${d.evalMonth}'.replaceAll(' ', '_');
    final file = File('${dir.path}/$fileName.pdf');
    await file.writeAsBytes(bytes);
    if (!context.mounted) return;
    setState(() => exporting = false);
    // ignore: use_build_context_synchronously
    await saveOrShareFile(context, file, '$fileName.pdf');
    } catch (e) {
      debugPrint('❌ export evaluation pdf error: $e');
      if (context.mounted) {
        setState(() => exporting = false);
        // ignore: use_build_context_synchronously
        showErrorSnack(context, 'حصل خطأ أثناء تجهيز الملف، حاول تاني');
      }
    }
  }

  Widget _sectionCard({required String title, required IconData icon, required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(title,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: primaryNavy)),
              const SizedBox(width: 8),
              Icon(icon, color: primaryNavy, size: 18),
            ],
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _stepperField(String label, int value, int max, ValueChanged<int> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 44,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: value == 0 ? Colors.grey.shade200 : primaryNavy.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text('$value/$max',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: value == 0 ? Colors.grey.shade600 : primaryNavy)),
          ),
          const SizedBox(width: 6),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.remove_circle_outline, size: 20),
            color: primaryNavy,
            onPressed: value > 0 ? () { onChanged(value - 1); _markDirty(); } : null,
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.add_circle_outline, size: 20),
            color: primaryNavy,
            onPressed: value < max ? () { onChanged(value + 1); _markDirty(); } : null,
          ),
          Expanded(
            child: Text(label, textAlign: TextAlign.right, style: const TextStyle(fontSize: 13.5)),
          ),
        ],
      ),
    );
  }

  Widget _monthPicker() {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<String>(
            initialValue: selectedMonthName,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'الشهر', border: OutlineInputBorder()),
            items: _arabicMonths.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
            onChanged: (v) => setState(() { selectedMonthName = v; dirty = true; }),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: DropdownButtonFormField<int>(
            initialValue: selectedYear,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'السنة', border: OutlineInputBorder()),
            items: List.generate(11, (i) => 2026 + i)
                .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                .toList(),
            onChanged: (v) => setState(() { selectedYear = v!; dirty = true; }),
          ),
        ),
      ],
    );
  }

  Widget _numField(String label, TextEditingController ctrl) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextField(
        controller: ctrl,
        textAlign: TextAlign.right,
        keyboardType: TextInputType.number,
        // ✅ منع أي حرف غير رقمي من الأساس، مش بس اقتراح لوحة المفاتيح
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
      ),
    );
  }

  Widget _finalScoreField(String label, int value, int max, ValueChanged<int> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            child: Slider(
              value: value.toDouble(),
              min: 0,
              max: max.toDouble(),
              divisions: max,
              activeColor: primaryNavy,
              label: '$value',
              onChanged: (v) { onChanged(v.round()); _markDirty(); },
            ),
          ),
          Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: primaryNavy.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text('$value/$max',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: primaryNavy)),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label, textAlign: TextAlign.right, style: const TextStyle(fontSize: 13.5))),
        ],
      ),
    );
  }

  // يوم/شهر (اسم الشهر) بدون سنة - تستخدمها المهام وتاريخ التوقيع
  // عدد أيام دروب داون "يوم" بيتقيّد حسب الشهر المختار (مفيش يوم 31 في فبراير)
  Widget _dayMonthPicker({
    required int? day,
    required int? month,
    required ValueChanged<int> onDayChanged,
    required ValueChanged<int> onMonthChanged,
  }) {
    final maxDay = month != null ? _daysInMonth(month) : 31;
    final safeDay = (day != null && day > maxDay) ? maxDay : day;
    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<int>(
            initialValue: month,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'شهر', hintText: 'اختر', border: OutlineInputBorder(), isDense: true),
            items: List.generate(12, (k) => k + 1)
                .map((m) => DropdownMenuItem(value: m, child: Text(_arabicMonths[m - 1])))
                .toList(),
            onChanged: (v) { if (v != null) onMonthChanged(v); },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButtonFormField<int>(
            initialValue: safeDay,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'يوم', hintText: 'اختر', border: OutlineInputBorder(), isDense: true),
            items: List.generate(maxDay, (k) => k + 1)
                .map((dd) => DropdownMenuItem(value: dd, child: Text('$dd')))
                .toList(),
            onChanged: (v) { if (v != null) onDayChanged(v); },
          ),
        ),
      ],
    );
  }

  Widget _progressBar() {
    final total = 5;
    final done = _completedSections;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('$done من $total أقسام مكتملة',
                  style: const TextStyle(fontSize: 12, color: Colors.black54)),
              const Text('تقدّم الاستمارة', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: done / total,
              minHeight: 8,
              backgroundColor: Colors.grey.shade200,
              color: done == total ? Colors.green : primaryNavy,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await _confirmDiscard();
        if (ok && context.mounted) Navigator.pop(context, false);
      },
      child: Scaffold(
        body: AppBackground(
          child: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 10),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_forward, color: Colors.white),
                      onPressed: () async {
                        final ok = await _confirmDiscard();
                        if (ok && context.mounted) Navigator.pop(context, false);
                      },
                    ),
                    Expanded(
                      child: Text(
                        widget.member.name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.all(12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _progressBar(),
                          const SizedBox(height: 12),
                          _sectionCard(title: 'بيانات أساسية', icon: Icons.badge_outlined, children: [
                            // ✅ الليدر بس يقدر يقيّم أعضاء لجنته (متحقق منه
                            // من قاعدة البيانات كمان)، فمنعنا الدروب داون هنا
                            // عشان مايغيّرش اللجنة بالغلط ويطلعله خطأ حفظ
                            // غامض من غير سبب واضح
                            DropdownButtonFormField<String>(
                              initialValue: selectedCommittee,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: 'اللجنة',
                                border: const OutlineInputBorder(),
                                isDense: true,
                                helperText: _committeeLocked
                                    ? 'محدّدة تلقائيًا بلجنتك كليدر'
                                    : null,
                              ),
                              items: committees.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                              onChanged: _committeeLocked
                                  ? null
                                  : (v) => setState(() { selectedCommittee = v!; dirty = true; }),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: leaderNameCtrl,
                              textAlign: TextAlign.right,
                              decoration: const InputDecoration(labelText: 'اسم الليدر', border: OutlineInputBorder(), isDense: true),
                            ),
                            const SizedBox(height: 10),
                            _monthPicker(),
                          ]),
                          _sectionCard(title: 'أولًا: الانتظام', icon: Icons.event_available_outlined, children: [
                            Row(children: [
                              Expanded(child: _numField('حضر', presentCtrl)),
                              const SizedBox(width: 8),
                              Expanded(child: _numField('من إجمالي', totalCtrl)),
                            ]),
                            Row(children: [
                              Expanded(child: _numField('غياب بعذر', excusedCtrl)),
                              const SizedBox(width: 8),
                              Expanded(child: _numField('غياب بدون عذر', unexcusedCtrl)),
                            ]),
                            _numField('عدد مرات التأخير', lateCtrl),
                          ]),
                          _sectionCard(title: 'ثانيًا: المهمات', icon: Icons.checklist_outlined, children: [
                            ...taskCtrls.asMap().entries.map((entry) {
                              final i = entry.key;
                              final row = entry.value;
                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border: Border.all(color: Colors.grey.shade300),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(children: [
                                  Row(
                                    children: [
                                      const Expanded(
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: Text('التاريخ',
                                              style: TextStyle(color: Colors.black54, fontSize: 12)),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.close, color: Colors.red, size: 18),
                                        onPressed: () => _removeTaskRow(i),
                                      ),
                                    ],
                                  ),
                                  _dayMonthPicker(
                                    day: taskDay[i],
                                    month: taskMonth[i],
                                    onDayChanged: (v) => _updateTaskDate(i, day: v),
                                    onMonthChanged: (v) => _updateTaskDate(i, month: v),
                                  ),
                                  const SizedBox(height: 8),
                                  TextField(
                                    controller: row[1],
                                    textAlign: TextAlign.right,
                                    decoration: const InputDecoration(labelText: 'وصف المهمة', isDense: true),
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: row[2],
                                    textAlign: TextAlign.right,
                                    decoration: const InputDecoration(labelText: 'مدى الالتزام بموعد التسليم', isDense: true),
                                  ),
                                ]),
                              );
                            }),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: _addTaskRow,
                                icon: const Icon(Icons.add),
                                label: const Text('إضافة مهمة'),
                              ),
                            ),
                            const SizedBox(height: 4),
                            TextField(
                              controller: notesCtrl,
                              textAlign: TextAlign.right,
                              maxLines: 2,
                              decoration: const InputDecoration(labelText: 'ملاحظات رئيس اللجنة', border: OutlineInputBorder(), isDense: true),
                            ),
                          ]),
                          _sectionCard(title: 'ثالثًا: المهارات', icon: Icons.star_border, children: [
                            _stepperField('تحمل المسؤولية', respScore, 10, (v) => setState(() => respScore = v)),
                            _stepperField('التواصل', commScore, 10, (v) => setState(() => commScore = v)),
                            _stepperField('حل المشكلات', probScore, 10, (v) => setState(() => probScore = v)),
                            _stepperField('العمل الجماعي', teamScore, 10, (v) => setState(() => teamScore = v)),
                            _stepperField('المبادرة', initScore, 10, (v) => setState(() => initScore = v)),
                            _stepperField('الالتزام بقواعد الجمعية', rulesScore, 10, (v) => setState(() => rulesScore = v)),
                          ]),
                          _sectionCard(title: '★ التقييم النهائي', icon: Icons.emoji_events_outlined, children: [
                            _finalScoreField('الانتظام', intizamScore, 25, (v) => setState(() => intizamScore = v)),
                            _finalScoreField('الالتزام', iltizamScore, 15, (v) => setState(() => iltizamScore = v)),
                            _finalScoreField('جودة التاسكات', tasksQualityScore, 30, (v) => setState(() => tasksQualityScore = v)),
                            _finalScoreField('نقاط إضافية', extraScore, 30, (v) => setState(() => extraScore = v)),
                            Container(
                              margin: const EdgeInsets.symmetric(vertical: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: primaryNavy.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('${intizamScore + iltizamScore + tasksQualityScore + extraScore} / 100',
                                      style: const TextStyle(fontWeight: FontWeight.bold, color: primaryNavy)),
                                  const Text('إجمالي البنود الأربعة', style: TextStyle(fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                            const Divider(),
                            _finalScoreField('تقييم الليدر', leaderScore, 100, (v) => setState(() => leaderScore = v)),
                            _finalScoreField('تقييم لجنة مهارات', committeeScore, 100, (v) => setState(() => committeeScore = v)),
                            const SizedBox(height: 10),
                            const Align(
                              alignment: Alignment.centerRight,
                              child: Text('تاريخ التوقيع', style: TextStyle(fontSize: 12, color: Colors.black54)),
                            ),
                            const SizedBox(height: 4),
                            _dayMonthPicker(
                              day: signDay,
                              month: signMonth,
                              onDayChanged: (v) => setState(() { signDay = v; dirty = true; }),
                              onMonthChanged: (v) => setState(() {
                                signMonth = v;
                                if (signDay != null) {
                                  final maxDay = _daysInMonth(v);
                                  if (signDay! > maxDay) signDay = maxDay;
                                }
                                dirty = true;
                              }),
                            ),
                          ]),
                          const SizedBox(height: 6),
                          Row(children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: exporting
                                    ? const SizedBox(
                                        width: 16, height: 16,
                                        child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.picture_as_pdf, color: Colors.red),
                                label: const Text('تصدير PDF'),
                                onPressed: exporting ? null : _exportPdf,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(backgroundColor: primaryNavy),
                                icon: saving
                                    ? const SizedBox(
                                        width: 16, height: 16,
                                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                    : const Icon(Icons.save, color: Colors.white),
                                label: const Text('حفظ', style: TextStyle(color: Colors.white)),
                                onPressed: saving ? null : _save,
                              ),
                            ),
                          ]),
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
