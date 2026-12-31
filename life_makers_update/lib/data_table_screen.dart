// data_table_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:excel/excel.dart' hide Border;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'colors.dart';
import 'app_background.dart';
import 'ui_helpers.dart';
import 'case_data.dart';
import 'case_details_screen.dart';
import 'supabase_service.dart';

class DataTableScreen extends StatefulWidget {
  final String title;
  const DataTableScreen({super.key, required this.title});

  @override
  State<DataTableScreen> createState() => _DataTableScreenState();
}

class _DataTableScreenState extends State<DataTableScreen> {
  List<CaseData> cases = [];
  String query = '';
  bool isAscending = true;
  int? sortColumnIndex;
  late String role;
  bool isLoading = true;
  bool hasError = false;

  int currentPage = 0;
  static const int rowsPerPage = 25;

  String _normalize(String s) => s
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي');

  String get _exportFileName {
    final q = query.trim().toLowerCase();
    if (q.isEmpty || q == 'all') {
      return widget.title;
    }
    return query.trim();
  }

  @override
  void initState() {
    super.initState();
    role = SupabaseService.getRole() ?? 'volunteer';
    fetchCases();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> fetchCases() async {
    setState(() {
      isLoading = true;
      hasError = false;
    });

    try {
      final data = await SupabaseService.fetchBeneficiariesByFile(widget.title);
      debugPrint('📥 fetchBeneficiariesByFile("${widget.title}") -> ${data.length} صف');

      final list = data.map((e) => CaseData.fromMap(e)).toList();

      final ids = list
          .map((c) => c.supabaseId)
          .where((id) => id.isNotEmpty)
          .toList();

      // ✅ الملفات المرتبطة والمشروعات المستفيدة بـ query واحد لكل واحدة، وبالتوازي
      // (مش الواحد وراء التاني) عشان الشاشة تفتح أسرع
      final results = await Future.wait([
        SupabaseService.fetchAllBeneficiaryFiles(ids),
        SupabaseService.fetchAllBeneficiaryProjects(ids),
      ]);
      final filesMap = results[0];
      final projectsMap = results[1];

      for (final c in list) {
        c.linkedFiles = filesMap[c.supabaseId] ?? [];
        c.projects = projectsMap[c.supabaseId] ?? [];
      }

      if (mounted) {
        setState(() {
          cases = list;
          isLoading = false;
          currentPage = 0;
        });
      }
    } catch (e, st) {
      debugPrint('❌ fetchCases error: $e');
      debugPrint('$st');
      if (mounted) {
        setState(() {
          isLoading = false;
          hasError = true;
        });
      }
    }
  }

  // ✅ عدّلنا هنا: بعد تحديث نظام الأدوار، admin/member/leader كلهم عندهم
  // صلاحية كاملة على الحالات (زي بعض بالظبط). متطوع بس هو اللي مالوش وصول
  // خالص (وأصلاً مش بيشوف الشاشة دي من selection_menu.dart).
  bool get canEdit => role == 'admin' || role == 'member' || role == 'leader';
  bool get canAdd => role == 'admin' || role == 'member' || role == 'leader';
  bool get isReadOnly => !canEdit;

  List<CaseData> get filtered => cases.where((e) {
        final q = _normalize(query);
        if (q.isEmpty || q == 'all') return true;
        final ratingText = e.rating == 0 ? 'أحمر' : (e.rating == 1 ? 'أصفر' : 'أخضر');
        return _normalize(e.name).contains(q) ||
            _normalize(e.id).contains(q) ||
            _normalize(e.area).contains(q) ||
            _normalize(e.details).contains(q) ||
            _normalize(e.phone).contains(q) ||
            _normalize(e.job).contains(q) ||
            _normalize(e.age).contains(q) ||
            _normalize(e.income).contains(q) ||
            _normalize(e.status).contains(q) ||
            _normalize(e.houseType).contains(q) ||
            _normalize(e.membersCount).contains(q) ||
            _normalize(e.childrenInEducation).contains(q) ||
            e.linkedFiles.any((f) => _normalize(f).contains(q)) ||
            e.projects.any((p) => _normalize(p).contains(q)) || // ✅ جديد: سيرش بالمشروعات
            _normalize(ratingText).contains(q);
      }).toList();

  List<CaseData> get pagedFiltered {
    final all = filtered;
    final start = currentPage * rowsPerPage;
    if (start >= all.length) return [];
    final end = (start + rowsPerPage).clamp(0, all.length);
    return all.sublist(start, end);
  }

  int get totalPages => (filtered.length / rowsPerPage).ceil().clamp(1, 999999);

  void _onSort(int col, bool asc) {
    setState(() {
      sortColumnIndex = col;
      isAscending = asc;
      if (col == 2) {
        cases.sort((a, b) => asc ? a.name.compareTo(b.name) : b.name.compareTo(a.name));
      }
      if (col == 5) {
        cases.sort((a, b) => asc ? a.rating.compareTo(b.rating) : b.rating.compareTo(a.rating));
      }
      currentPage = 0;
    });
  }

  List<String> _headersFor(int option) {
    switch (option) {
      case 1:
        return ['الاسم', 'الرقم القومي', 'التليفون', '#'];
      case 2:
        return ['الاسم', 'الرقم القومي', 'التليفون', 'المنطقة', '#'];
      case 3:
        return ['الاسم', 'الرقم القومي', 'التليفون', 'المنطقة', 'التقييم', 'عدد الأفراد', '#'];
      default:
        return [
          'الاسم', 'الرقم القومي', 'التليفون', 'المنطقة',
          'الملفات المرتبطة', 'المشروعات المستفيدة', 'الدخل', 'التقييم',
          'الحالة الاجتماعية', 'الوظيفة', 'نوع المنزل', 'السن', 'عدد الأفراد',
          'عدد الأطفال الملتحقين بالتعليم', '#',
        ];
    }
  }

  List<String> _valuesFor(int option, CaseData e, int index) {
    final rating = e.rating == 0 ? 'أحمر' : (e.rating == 1 ? 'أصفر' : 'أخضر');
    final idx = '${index + 1}';
    final phoneMultiline = formatPhonesMultiline(e.phone);
    switch (option) {
      case 1:
        return [e.name, e.id, phoneMultiline, idx];
      case 2:
        return [e.name, e.id, phoneMultiline, e.area, idx];
      case 3:
        return [e.name, e.id, phoneMultiline, e.area, rating, e.membersCount, idx];
      default:
        return [
          e.name, e.id, phoneMultiline, e.area,
          e.linkedFiles.join(' - '), e.projects.join(' - '), e.income, rating,
          e.status, e.job, e.houseType, e.age, e.membersCount,
          e.childrenInEducation, idx,
        ];
    }
  }

  double _columnWidthFor(String header) {
    switch (header) {
      case '#':
        return 6;
      case 'الاسم':
        return 22;
      case 'الرقم القومي':
        return 18;
      case 'التليفون':
        return 16;
      case 'المنطقة':
        return 18;
      case 'الملفات المرتبطة':
        return 22;
      case 'المشروعات المستفيدة':
        return 20;
      case 'الدخل':
        return 12;
      case 'التقييم':
        return 10;
      case 'الحالة الاجتماعية':
        return 16;
      case 'الوظيفة':
        return 16;
      case 'نوع المنزل':
        return 12;
      case 'السن':
        return 8;
      case 'عدد الأفراد':
        return 12;
      case 'عدد الأطفال الملتحقين بالتعليم':
        return 18;
      default:
        return 16;
    }
  }

  // ✅ ترتيب مخصص للـ PDF: "#" أول عمود على اليمين، وبعده الاسم
  List<String> _pdfOrder(List<String> row) {
    if (row.isEmpty) return row;
    final hash = row.last;
    final rest = row.sublist(0, row.length - 1);
    return [...rest.reversed, hash];
  }

  Future<void> _exportExcel(int option) async {
    final navigator = Navigator.of(context);
    showExportingDialog(context);
    try {
      final excel = Excel.createExcel();
      final sheet = excel['Sheet1'];
      sheet.isRTL = true;
      String ar(String t) => '\u202B$t\u202C';

      final headers = reorderForExcel(_headersFor(option));
      final phoneColIndex = headers.indexOf('التليفون');

      final headerStyle = CellStyle(
        bold: true,
        fontColorHex: ExcelColor.fromHexString('FFFFFFFF'),
        backgroundColorHex: ExcelColor.fromHexString('FF1E3A5F'),
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
      );

      final evenRowStyle = CellStyle(
        backgroundColorHex: ExcelColor.fromHexString('FFF2F2F2'),
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
      );
      final oddRowStyle = CellStyle(
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
      );

      final evenPhoneStyle = CellStyle(
        backgroundColorHex: ExcelColor.fromHexString('FFF2F2F2'),
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
        textWrapping: TextWrapping.WrapText,
      );
      final oddPhoneStyle = CellStyle(
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
        textWrapping: TextWrapping.WrapText,
      );

      sheet.appendRow(headers.map((h) => TextCellValue(ar(h))).toList());
      for (int c = 0; c < headers.length; c++) {
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0)).cellStyle = headerStyle;
        sheet.setColumnWidth(c, _columnWidthFor(headers[c]));
      }
      sheet.setRowHeight(0, 22);

      final data = filtered;
      for (int i = 0; i < data.length; i++) {
        final values = reorderForExcel(_valuesFor(option, data[i], i));
        sheet.appendRow(values.map((v) => TextCellValue(ar(v))).toList());
        final rowIdx = i + 1;
        final rowStyle = i.isEven ? evenRowStyle : oddRowStyle;
        final phoneStyle = i.isEven ? evenPhoneStyle : oddPhoneStyle;

        for (int c = 0; c < values.length; c++) {
          final isPhoneCol = c == phoneColIndex;
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIdx)).cellStyle =
              isPhoneCol ? phoneStyle : rowStyle;
        }

        if (phoneColIndex != -1) {
          final lineCount = values[phoneColIndex].split('\n').length;
          if (lineCount > 1) {
            sheet.setRowHeight(rowIdx, (lineCount * 15.0).clamp(20.0, 100.0));
          }
        }
      }

      final bytes = excel.encode();
      if (bytes == null) throw Exception('فشل ترميز ملف الإكسل');

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$_exportFileName.xlsx');
      await file.writeAsBytes(bytes);

      if (!mounted) return;
      navigator.pop();
      await saveOrShareFile(context, file, '$_exportFileName.xlsx');
    } catch (e, st) {
      debugPrint('❌ Excel export error: $e');
      debugPrint('$st');
      if (!mounted) return;
      navigator.pop();
      showErrorSnack(context, 'حصل خطأ أثناء تجهيز الملف: $e');
    }
  }

  Future<void> _exportPdf(int option) async {
    final navigator = Navigator.of(context);
    showExportingDialog(context);
    try {
      final data = filtered;
      debugPrint('🖨️ exporting PDF — filtered.length = ${data.length}, cases.length = ${cases.length}');

      if (data.isEmpty) {
        if (!mounted) return;
        navigator.pop();
        showErrorSnack(context, 'لا توجد بيانات لتصديرها');
        return;
      }

      pw.Font arabicFont;
      try {
        final fontData = await rootBundle.load('assets/fonts/arabic.ttf');
        arabicFont = pw.Font.ttf(fontData);
      } catch (e) {
        throw Exception('تعذر تحميل الخط العربي: $e');
      }

      final style = pw.TextStyle(font: arabicFont, fontSize: 9);
      final headerStyle = pw.TextStyle(font: arabicFont, fontSize: 18, fontWeight: pw.FontWeight.bold);
      final colStyle = pw.TextStyle(font: arabicFont, fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white);

      final headers = _pdfOrder(_headersFor(option));

      final rows = <pw.TableRow>[
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF1E3A5F)),
          children: headers
              .map((h) => pw.Padding(
                    padding: const pw.EdgeInsets.all(4),
                    child: pw.Text(
                      h,
                      style: colStyle,
                      textAlign: pw.TextAlign.center,
                      textDirection: pw.TextDirection.rtl,
                    ),
                  ))
              .toList(),
        ),
      ];

      for (int i = 0; i < data.length; i++) {
        final values = _pdfOrder(_valuesFor(option, data[i], i));
        rows.add(
          pw.TableRow(
            decoration: pw.BoxDecoration(
              color: i.isEven ? PdfColors.white : PdfColors.grey100,
            ),
            children: values
                .map((v) => pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Text(
                        v.isEmpty ? '-' : v,
                        style: style,
                        textAlign: pw.TextAlign.center,
                        textDirection: pw.TextDirection.rtl,
                      ),
                    ))
                .toList(),
          ),
        );
      }

      final pdf = pw.Document();
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          textDirection: pw.TextDirection.rtl,
          build: (pw.Context context) => [
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text(_exportFileName, style: headerStyle, textDirection: pw.TextDirection.rtl),
            ),
            pw.SizedBox(height: 16),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
              children: rows,
            ),
          ],
        ),
      );

      final bytes = await pdf.save();
      debugPrint('🖨️ PDF bytes generated: ${bytes.length}');
      if (bytes.isEmpty) throw Exception('الملف اتولد فاضي');

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$_exportFileName.pdf');
      await file.writeAsBytes(bytes);

      if (!mounted) return;
      navigator.pop();
      await saveOrShareFile(context, file, '$_exportFileName.pdf');
    } catch (e, st) {
      debugPrint('❌ PDF export error: $e');
      debugPrint('$st');
      if (!mounted) return;
      navigator.pop();
      showErrorSnack(context, 'حصل خطأ أثناء تجهيز الملف: $e');
    }
  }

  void _showDownloadDialog() {
    if (filtered.isEmpty) {
      showErrorSnack(context, 'لا توجد بيانات لتحميلها حاليًا');
      return;
    }

    final options = [
      {'label': 'الاسم + الرقم القومي + التليفون', 'value': 1},
      {'label': 'الاسم + الرقم القومي + التليفون + المنطقة', 'value': 2},
      {'label': 'الاسم + الرقم القومي + التليفون + المنطقة + التقييم + عدد الأفراد', 'value': 3},
      {'label': 'كل البيانات', 'value': 4},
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

  // ✅ جديد: بيتحقق لو الرقم القومي ده مسجل قبل كده، ولو لقى نتيجة بيسأل
  // المستخدم يتأكد قبل ما يكمل. بيرجع true لو نقدر نكمل الإضافة عادي.
  Future<bool> _confirmProceedDespiteDuplicate(String nationalId) async {
    final trimmed = nationalId.trim();
    if (trimmed.isEmpty) return true; // مفيش رقم قومي، مفيش حاجة نتحقق منها

    Map<String, dynamic>? existingMatch;
    try {
      existingMatch = await SupabaseService.findBeneficiaryByNationalId(trimmed);
    } catch (e) {
      debugPrint('❌ duplicate check error: $e');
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
          'في حالة مسجلة بنفس الرقم القومي باسم "$existingName".\nتحب تضيف الحالة دي برضو؟',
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

  void _showDialog({CaseData? existing}) {
    final areaCtrl = TextEditingController(text: existing?.area);
    final idCtrl = TextEditingController(text: existing?.id);
    final nameCtrl = TextEditingController(text: existing?.name);
    String? err;

    // ✅ باج كان موجود: الـ controllers دي معملهاش dispose أبدًا لو المستخدم
    // قفل الديالوج بالضغط برّه أو بزرار الرجوع (مش بس زرار "إلغاء") — ده
    // كان بيسرّب ذاكرة كل مرة حد يفتح "إضافة حالة" ويقفلها من غير إكمال.
    // الحل: تنظيف واحد مركزي بعد قفل الديالوج بأي طريقة، مش جوه كل زرار.
    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: Text(existing == null ? 'إضافة حالة جديدة' : 'تعديل بيانات', textAlign: TextAlign.right),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: nameCtrl,
                textAlign: TextAlign.right,
                decoration: const InputDecoration(hintText: 'الاسم *')),
            TextField(
                controller: idCtrl,
                textAlign: TextAlign.right,
                decoration: const InputDecoration(hintText: 'الرقم القومي')),
            TextField(
                controller: areaCtrl,
                textAlign: TextAlign.right,
                decoration: const InputDecoration(hintText: 'المنطقة')),
            if (err != null) ...[
              const SizedBox(height: 8),
              Text(err!, style: const TextStyle(color: Colors.red, fontSize: 12)),
            ],
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            if (existing == null)
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent),
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) {
                    setS(() => err = 'الاسم مطلوب');
                    return;
                  }

                  try {
                    // ✅ نتحقق من تكرار الرقم القومي قبل الإضافة
                    final proceed =
                        await _confirmProceedDespiteDuplicate(idCtrl.text);
                    if (!proceed) return;

                    final inserted = await SupabaseService.insertBeneficiary({
                      'full_name': nameCtrl.text.trim(),
                      'national_id': idCtrl.text.trim(),
                      'address': areaCtrl.text.trim(),
                      'phone': '',
                      'age': '',
                      'job': '',
                      'income': '',
                      'details': '',
                      'members_count': '',
                      'children_in_education': '',
                      'status': 'أعزب/ة',
                      'type_of_housing': 'ملك',
                      'rating': 1,
                      'project_file': widget.title,
                    });

                    if (inserted == null) {
                      setS(() => err = 'حصل خطأ أثناء الإضافة، حاول تاني');
                      return;
                    }

                    await fetchCases();

                    if (!mounted) return;
                    Navigator.pop(context);

                    final newCase = CaseData.fromMap(inserted);

                    if (!mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CaseDetailsScreen(
                          data: newCase,
                          projectFile: widget.title,
                          readOnly: false,
                        ),
                      ),
                    ).then((_) async {
                      await Future.delayed(const Duration(milliseconds: 400));
                      await fetchCases();
                    });
                  } catch (e) {
                    debugPrint('❌ add beneficiary error: $e');
                    setS(() => err = 'حصل خطأ، حاول تاني');
                  }
                },
                child: const Text('يلا نضيف باقى البيانات', style: TextStyle(color: Colors.white)),
              ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) {
                  setS(() => err = 'الاسم مطلوب');
                  return;
                }

                try {
                  bool success;
                  if (existing == null) {
                    // ✅ نتحقق من تكرار الرقم القومي قبل الإضافة
                    final proceed =
                        await _confirmProceedDespiteDuplicate(idCtrl.text);
                    if (!proceed) return;

                    final inserted = await SupabaseService.insertBeneficiary({
                      'full_name': nameCtrl.text.trim(),
                      'national_id': idCtrl.text.trim(),
                      'address': areaCtrl.text.trim(),
                      'phone': '',
                      'age': '',
                      'job': '',
                      'income': '',
                      'details': '',
                      'members_count': '',
                      'children_in_education': '',
                      'status': 'أعزب/ة',
                      'type_of_housing': '',
                      'rating': 1,
                      'project_file': widget.title,
                    });
                    success = inserted != null;
                  } else {
                    await SupabaseService.updateBeneficiary(existing.supabaseId, {
                      'full_name': nameCtrl.text.trim(),
                      'address': areaCtrl.text.trim(),
                    });
                    success = true;
                  }

                  if (!mounted) return;
                  Navigator.pop(context);
                  await fetchCases();
                  if (!mounted) return;
                  if (success) {
                    showSuccessSnack(context, existing == null ? 'تمت الإضافة بنجاح' : 'تم الحفظ بنجاح');
                  } else {
                    showErrorSnack(context, 'حصل خطأ، حاول تاني');
                  }
                } catch (e) {
                  debugPrint('❌ save beneficiary error: $e');
                  // ✅ الديالوج لسه مفتوح، فنوري رسالة الخطأ جواه بدل ما نقفله
                  // ونديه انطباع كاذب إن الحفظ فشل بهدوء
                  setS(() => err = 'حصل خطأ أثناء الحفظ، حاول تاني');
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    ).then((_) {
      nameCtrl.dispose();
      idCtrl.dispose();
      areaCtrl.dispose();
    });
  }

  Future<void> _delete(CaseData e) async {
    const titleMap = {
      'ملف تعليم': 'تعليم',
      'ملف صحة': 'صحة',
      'ملف عرايس': 'عرايس',
      'ملف إطعام': 'إطعام',
      'ملف إنسان': 'إنسان',
      'ملف غرمات': 'غرمات',
    };
    final shortName = titleMap[widget.title] ?? widget.title;

    final choice = await showDialog<int>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('حذف الحالة', textAlign: TextAlign.center),
        content: const Text('تريد حذف الحالة من أين؟', textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () => Navigator.pop(context, 1),
            child: const Text('من هذا الملف فقط', style: TextStyle(color: Colors.white)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, 2),
            child: const Text('من كل الملفات', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (choice == null) return;

    try {
      if (choice == 1) {
        if (e.linkedFiles.contains(shortName)) {
          await SupabaseService.toggleBeneficiaryFile(e.supabaseId, shortName, false);
        } else {
          await SupabaseService.deleteBeneficiary(e.supabaseId);
        }
      } else if (choice == 2) {
        await SupabaseService.deleteBeneficiary(e.supabaseId);
      }

      await fetchCases();
      if (mounted) showSuccessSnack(context, 'تم الحذف بنجاح');
    } catch (err) {
      debugPrint('❌ delete error: $err');
      if (mounted) showErrorSnack(context, 'حصل خطأ أثناء الحذف، حاول تاني');
    }
  }

  Widget _buildPaginationBar() {
    if (filtered.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: currentPage > 0 ? () => setState(() => currentPage--) : null,
          ),
          Text('صفحة ${currentPage + 1} من $totalPages', style: const TextStyle(fontWeight: FontWeight.bold)),
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: currentPage < totalPages - 1 ? () => setState(() => currentPage++) : null,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: Column(
          children: [
            const SizedBox(height: 60),
            buildHeader(widget.title),
            DebouncedSearchField(
              onChanged: (v) => setState(() {
                query = v;
                currentPage = 0;
              }),
            ),
            if (canEdit)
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
                    ? buildTableSkeleton(columns: canEdit ? 6 : 5)
                    : hasError
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.error_outline, color: Colors.redAccent, size: 40),
                                const SizedBox(height: 10),
                                const Text('حصل خطأ في تحميل البيانات'),
                                const SizedBox(height: 10),
                                ElevatedButton(onPressed: fetchCases, child: const Text('حاول تاني')),
                              ],
                            ),
                          )
                        : filtered.isEmpty
                            ? const Center(child: Text('لا توجد نتائج'))
                            : RefreshIndicator(
                                onRefresh: fetchCases,
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        child: SingleChildScrollView(
                                          scrollDirection: Axis.vertical,
                                          child: DataTable(
                                            sortColumnIndex: sortColumnIndex,
                                            sortAscending: isAscending,
                                            headingRowColor: WidgetStateProperty.all(Colors.grey[200]),
                                            columns: [
                                              const DataColumn(label: Text('#')),
                                              if (canEdit) const DataColumn(label: Text('الإجراءات')),
                                              DataColumn(label: const Text('الاسم'), onSort: _onSort),
                                              const DataColumn(label: Text('الرقم القومي')),
                                              const DataColumn(label: Text('المنطقة')),
                                              DataColumn(label: const Text('التقييم'), onSort: _onSort),
                                            ],
                                            rows: pagedFiltered.asMap().entries.map((entry) {
                                              final i = currentPage * rowsPerPage + entry.key;
                                              final e = entry.value;
                                              return DataRow(cells: [
                                                DataCell(Text('${i + 1}')),
                                                if (canEdit)
                                                  DataCell(Row(children: [
                                                    IconButton(
                                                        icon: const Icon(Icons.edit, color: Colors.blue, size: 20),
                                                        onPressed: () => _showDialog(existing: e)),
                                                    IconButton(
                                                        icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                                                        onPressed: () => _delete(e)),
                                                  ])),
                                                DataCell(GestureDetector(
                                                  onTap: () => Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (_) => CaseDetailsScreen(
                                                        data: e,
                                                        projectFile: widget.title,
                                                        readOnly: isReadOnly,
                                                      ),
                                                    ),
                                                  ).then((_) async {
                                                    await Future.delayed(const Duration(milliseconds: 400));
                                                    await fetchCases();
                                                  }),
                                                  child: Text(e.name,
                                                      style: const TextStyle(
                                                          fontWeight: FontWeight.bold,
                                                          decoration: TextDecoration.underline,
                                                          color: primaryNavy)),
                                                )),
                                                DataCell(Text(e.id)),
                                                DataCell(Text(e.area)),
                                                DataCell(CircleAvatar(
                                                  radius: 7,
                                                  backgroundColor: e.rating == 0
                                                      ? Colors.red
                                                      : (e.rating == 1 ? Colors.yellow : Colors.green),
                                                )),
                                              ]);
                                            }).toList(),
                                          ),
                                        ),
                                      ),
                                    ),
                                    _buildPaginationBar(),
                                  ],
                                ),
                              ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: canAdd
          ? FloatingActionButton(
              onPressed: () => _showDialog(),
              backgroundColor: primaryNavy,
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
    );
  }
}
