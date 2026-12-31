// projects_grid.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:excel/excel.dart' hide Border;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'dart:async';
import 'colors.dart';
import 'app_background.dart';
import 'ui_helpers.dart';
import 'data_table_screen.dart';
import 'case_details_screen.dart';
import 'case_data.dart';
import 'supabase_service.dart';

class ProjectsGrid extends StatefulWidget {
  const ProjectsGrid({super.key});

  @override
  State<ProjectsGrid> createState() => _ProjectsGridState();
}

class _ProjectsGridState extends State<ProjectsGrid> {
  final searchCtrl = TextEditingController();
  Timer? _debounce;
  bool searching = false;
  List<Map<String, dynamic>> results = [];
  bool loading = false;
  bool hasError = false;

  // ✅ باج أمني كان موجود: نتايج البحث هنا كانت بتفتح CaseDetailsScreen من
  // غير تحديد readOnly، فكانت بتاخد القيمة الافتراضية (false = قابلة للتعديل)
  // بغض النظر عن دور المستخدم. يعني عضو (member) المفروض يكون "عرض فقط"
  // كان يقدر يعدّل بيانات أي حالة لو وصلها من شاشة البحث دي (بدل ما يمر
  // بـ DataTableScreen اللي بتحسب isReadOnly صح). دلوقتي بنحسب نفس القيمة
  // هنا برضو.
  // ✅ عدّلنا هنا: بعد تحديث نظام الأدوار، admin/member/leader كلهم عندهم
  // صلاحية كاملة على الحالات، فمفيش حد بيوصل للشاشة دي ويكون read-only فعليًا
  bool get _isReadOnly {
    final role = SupabaseService.getRole() ?? 'volunteer';
    return !(role == 'admin' || role == 'member' || role == 'leader');
  }

  // ✅ باج أداء كان موجود: نتايج البحث (خصوصًا "all") كانت بتتعرض كلها
  // دفعة واحدة من غير صفحات، بعكس DataTableScreen اللي فيها pagination.
  // لو عدد الحالات كبر، الشاشة كانت هتتقل. دلوقتي بنفس النمط: 25 صف للصفحة.
  int currentPage = 0;
  static const int rowsPerPage = 25;

  List<Map<String, dynamic>> get pagedResults {
    final start = currentPage * rowsPerPage;
    if (start >= results.length) return [];
    final end = (start + rowsPerPage).clamp(0, results.length);
    return results.sublist(start, end);
  }

  int get totalPages => (results.length / rowsPerPage).ceil().clamp(1, 999999);

  final files = [
    {"title": "ملف تعليم", "image": "assets/images/education.png"},
    {"title": "ملف صحة",   "image": "assets/images/health.png"},
    {"title": "ملف عرايس", "image": "assets/images/wedding.png"},
    {"title": "ملف إطعام", "image": "assets/images/food.png"},
    {"title": "ملف إنسان", "image": "assets/images/human.png"},
    {"title": "ملف غرمات", "image": "assets/images/fines.png"},
  ];

  String get _exportFileName {
    final q = searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty || q == 'all') {
      return 'قاعدة جمعية صناع حياة المحمودية';
    }
    return searchCtrl.text.trim();
  }

  String _normalize(String s) => s
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي');

  @override
  void dispose() {
    _debounce?.cancel();
    searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String v) {
    setState(() => searching = v.trim().isNotEmpty);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(v));
  }

  Future<void> _search(String q) async {
    if (q.trim().isEmpty) {
      setState(() { results = []; loading = false; hasError = false; currentPage = 0; });
      return;
    }

    setState(() { loading = true; hasError = false; });

    try {
      final all = await SupabaseService.fetchBeneficiaries();

      // ✅ باج كان موجود: كنا بنجيب الملفات/المشروعات المرتبطة بعد الفلترة،
      // فكان فعليًا مستحيل نسرش فيهم. دلوقتي بنجيبهم لكل الحالات الأول،
      // وبعدين نفلتر ونثري بيهم مع بعض — زي بحث data_table_screen.dart بالظبط.
      final allIds = all
          .map((b) => b['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
      final fetched = await Future.wait([
        SupabaseService.fetchAllBeneficiaryFiles(allIds),
        SupabaseService.fetchAllBeneficiaryProjects(allIds),
      ]);
      final filesMap = fetched[0];
      final projectsMap = fetched[1];

      List<Map<String, dynamic>> filtered;
      if (q.trim().toLowerCase() == 'all') {
        filtered = all;
      } else {
        final query = _normalize(q.trim().toLowerCase());
        filtered = all.where((b) {
          final id = b['id']?.toString() ?? '';
          final ratingVal = (b['rating'] as num?)?.toInt() ?? 1;
          final ratingText = ratingVal == 0 ? 'أحمر' : (ratingVal == 1 ? 'أصفر' : 'أخضر');
          final linkedFiles = filesMap[id] ?? <String>[];
          final linkedProjects = projectsMap[id] ?? <String>[];
          return _normalize(b['full_name']          ?? '').toLowerCase().contains(query) ||
                 _normalize(b['phone']              ?? '').toLowerCase().contains(query) ||
                 _normalize(b['national_id']        ?? '').toLowerCase().contains(query) ||
                 _normalize(b['address']            ?? '').toLowerCase().contains(query) ||
                 _normalize(b['project_file']       ?? '').toLowerCase().contains(query) ||
                 _normalize(b['details']            ?? '').toLowerCase().contains(query) ||
                 _normalize(b['status']             ?? '').toLowerCase().contains(query) ||
                 _normalize(b['job']                ?? '').toLowerCase().contains(query) ||
                 _normalize(b['age']?.toString()    ?? '').toLowerCase().contains(query) ||
                 _normalize(b['income']?.toString() ?? '').toLowerCase().contains(query) ||
                 _normalize(b['type_of_housing']    ?? '').toLowerCase().contains(query) ||
                 _normalize(b['members_count']?.toString() ?? '').toLowerCase().contains(query) ||
                 _normalize(b['children_in_education']?.toString() ?? '').toLowerCase().contains(query) ||
                 // ✅ جديد: السيرش بقى بيدوّر في الملفات المرتبطة والمشروعات المستفيدة كمان
                 linkedFiles.any((f) => _normalize(f).toLowerCase().contains(query)) ||
                 linkedProjects.any((p) => _normalize(p).toLowerCase().contains(query)) ||
                 _normalize(ratingText).contains(query);
        }).toList();
      }

      final enriched = filtered.map((b) {
        final id = b['id']?.toString() ?? '';
        final projectFile = b['project_file'] ?? '';
        final linkedFiles = filesMap[id] ?? <String>[];
        final allFiles = <String>{projectFile, ...linkedFiles}
            .where((f) => f.isNotEmpty)
            .toList();
        final allProjects = projectsMap[id] ?? <String>[];
        return {...b, '_allFiles': allFiles, '_allProjects': allProjects};
      }).toList();

      if (mounted) setState(() { results = enriched; loading = false; currentPage = 0; });
    } catch (e) {
      if (mounted) setState(() { loading = false; hasError = true; results = []; currentPage = 0; });
    }
  }

  List<String> _headersFor(int option) {
    switch (option) {
      case 1: return ['الاسم', 'الرقم القومي', 'التليفون', '#'];
      case 2: return ['الاسم', 'الرقم القومي', 'التليفون', 'المنطقة', '#'];
      case 3: return ['الاسم', 'الرقم القومي', 'التليفون', 'المنطقة', 'التقييم', 'عدد الأفراد', '#'];
      default: return [
          'الاسم', 'الرقم القومي', 'التليفون', 'المنطقة',
          'الملفات المرتبطة', 'المشروعات المستفيدة', 'الدخل', 'التقييم',
          'الحالة الاجتماعية', 'الوظيفة', 'نوع المنزل', 'السن', 'عدد الأفراد',
          'عدد الأطفال الملتحقين بالتعليم', '#',
        ];
    }
  }

  List<String> _valuesFor(int option, Map<String, dynamic> b, int index) {
    final ratingVal = (b['rating'] as num?)?.toInt() ?? 1;
    final rating = ratingVal == 0 ? 'أحمر' : (ratingVal == 1 ? 'أصفر' : 'أخضر');
    final allFiles = (b['_allFiles'] as List<String>? ?? []).join(' - ');
    final allProjects = (b['_allProjects'] as List<String>? ?? []).join(' - ');
    final membersCount = b['members_count']?.toString() ?? '';
    final childrenInEducation = b['children_in_education']?.toString() ?? '';
    final phoneMultiline = formatPhonesMultiline(b['phone'] ?? '');
    final idx = '${index + 1}';
    switch (option) {
      case 1: return [b['full_name'] ?? '', b['national_id'] ?? '', phoneMultiline, idx];
      case 2: return [b['full_name'] ?? '', b['national_id'] ?? '', phoneMultiline, b['address'] ?? '', idx];
      case 3: return [b['full_name'] ?? '', b['national_id'] ?? '', phoneMultiline, b['address'] ?? '', rating, membersCount, idx];
      default: return [
          b['full_name'] ?? '',
          b['national_id'] ?? '',
          phoneMultiline,
          b['address'] ?? '',
          allFiles,
          allProjects,
          b['income']?.toString() ?? '',
          rating,
          b['status'] ?? '',
          b['job'] ?? '',
          b['type_of_housing'] ?? '',
          b['age']?.toString() ?? '',
          membersCount,
          childrenInEducation,
          idx,
        ];
    }
  }

  double _columnWidthFor(String header) {
    switch (header) {
      case '#': return 6;
      case 'الاسم': return 22;
      case 'الرقم القومي': return 18;
      case 'التليفون': return 16;
      case 'المنطقة': return 18;
      case 'الملفات المرتبطة': return 22;
      case 'المشروعات المستفيدة': return 20;
      case 'الدخل': return 12;
      case 'التقييم': return 10;
      case 'الحالة الاجتماعية': return 16;
      case 'الوظيفة': return 16;
      case 'نوع المنزل': return 12;
      case 'السن': return 8;
      case 'عدد الأفراد': return 12;
      case 'عدد الأطفال الملتحقين بالتعليم': return 18;
      default: return 16;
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
    if (results.isEmpty) return;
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

      for (int i = 0; i < results.length; i++) {
        final values = reorderForExcel(_valuesFor(option, results[i], i));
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
    } catch (e) {
      if (!mounted) return;
      navigator.pop();
      showErrorSnack(context, 'حصل خطأ أثناء تجهيز الملف: $e');
    }
  }

  Future<void> _exportPdf(int option) async {
    if (results.isEmpty) return;
    final navigator = Navigator.of(context);
    showExportingDialog(context);
    try {
      pw.Font arabicFont;
      try {
        final fontData = await rootBundle.load('assets/fonts/arabic.ttf');
        arabicFont = pw.Font.ttf(fontData);
      } catch (e) {
        throw Exception('تعذر تحميل الخط العربي: $e');
      }

      final style = pw.TextStyle(font: arabicFont, fontSize: 8);
      final headerStyle = pw.TextStyle(font: arabicFont, fontSize: 18, fontWeight: pw.FontWeight.bold);
      final colStyle = pw.TextStyle(font: arabicFont, fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white);

      final headers = _pdfOrder(_headersFor(option));

      final rows = <pw.TableRow>[
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF1E3A5F)),
          children: headers.map((h) => pw.Padding(
            padding: const pw.EdgeInsets.all(4),
            child: pw.Text(h, style: colStyle,
                textAlign: pw.TextAlign.center,
                textDirection: pw.TextDirection.rtl),
          )).toList(),
        ),
      ];

      for (int i = 0; i < results.length; i++) {
        final values = _pdfOrder(_valuesFor(option, results[i], i));
        rows.add(
          pw.TableRow(
            decoration: pw.BoxDecoration(
              color: i.isEven ? PdfColors.white : PdfColors.grey100,
            ),
            children: values.map((v) => pw.Padding(
              padding: const pw.EdgeInsets.all(3),
              child: pw.Text(v.isEmpty ? '-' : v, style: style,
                  textAlign: pw.TextAlign.center,
                  textDirection: pw.TextDirection.rtl),
            )).toList(),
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
      if (bytes.isEmpty) throw Exception('الملف اتولد فاضي');

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$_exportFileName.pdf');
      await file.writeAsBytes(bytes);

      if (!mounted) return;
      navigator.pop();
      await saveOrShareFile(context, file, '$_exportFileName.pdf');
    } catch (e) {
      if (!mounted) return;
      navigator.pop();
      showErrorSnack(context, 'حصل خطأ أثناء تجهيز الملف: $e');
    }
  }

  void _showDownloadDialog() {
    if (results.isEmpty) {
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
          children: options.map((o) => ListTile(
            title: Text(o['label'] as String, textAlign: TextAlign.right),
            onTap: () {
              Navigator.pop(context);
              _showFormatDialog(o['value'] as int);
            },
          )).toList(),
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
              onPressed: () { Navigator.pop(context); _exportExcel(option); },
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
              label: const Text('PDF', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () { Navigator.pop(context); _exportPdf(option); },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: Column(
          children: [
            const SizedBox(height: 20),
            buildHeader("مشروعات"),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: TextField(
                controller: searchCtrl,
                textAlign: TextAlign.right,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'ابحث عن حالة...',
                  hintStyle: const TextStyle(color: Colors.white60),
                  prefixIcon: const Icon(Icons.search, color: Colors.white70),
                  suffixIcon: searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close, color: Colors.white70),
                          onPressed: () {
                            searchCtrl.clear();
                            _debounce?.cancel();
                            setState(() { results = []; searching = false; hasError = false; });
                          })
                      : null,
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.15),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: _onSearchChanged,
              ),
            ),
            if (searching && results.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.download, color: Colors.white),
                    label: const Text('تحميل النتائج',
                        style: TextStyle(color: Colors.white)),
                    style: ElevatedButton.styleFrom(backgroundColor: primaryNavy),
                    onPressed: _showDownloadDialog,
                  ),
                ),
              ),
            Expanded(
              child: searching
                  ? loading
                      ? const Center(
                          child: CircularProgressIndicator(color: Colors.white))
                      : hasError
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.error_outline, color: Colors.white70, size: 40),
                                  const SizedBox(height: 10),
                                  const Text('حصل خطأ في البحث',
                                      style: TextStyle(color: Colors.white70)),
                                  const SizedBox(height: 10),
                                  ElevatedButton(
                                    onPressed: () => _search(searchCtrl.text),
                                    child: const Text('حاول تاني'),
                                  ),
                                ],
                              ),
                            )
                          : results.isEmpty
                              ? const Center(
                                  child: Text('لا توجد نتائج',
                                      style: TextStyle(
                                          color: Colors.white70, fontSize: 16)))
                              : Column(
                                  children: [
                                    Expanded(
                                      child: ListView.builder(
                                        padding: const EdgeInsets.all(16),
                                        // ✅ صفحة واحدة بس (25 عنصر) بدل كل النتائج مرة واحدة
                                        itemCount: pagedResults.length,
                                        itemBuilder: (c, i) {
                                          final b = pagedResults[i];
                                          final caseData = CaseData.fromMap(b);
                                          // ✅ باج كان موجود: CaseData.fromMap ماكانش بيحمّل
                                          // linkedFiles/projects (زيها زي data_table_screen.dart
                                          // بالظبط)، بس هنا — بعكس data_table_screen — محدش كان
                                          // بينقلهم من الـ map بعد ما جبناهم في _search() فعلاً.
                                          // النتيجة: فتح أي حالة من هنا كان بيوريها من غير ملفات
                                          // ولا مشروعات مرتبطة، رغم إنها موجودة فعليًا.
                                          caseData.linkedFiles =
                                              List<String>.from(b['_allFiles'] ?? []);
                                          caseData.projects =
                                              List<String>.from(b['_allProjects'] ?? []);
                                          return Card(
                                            margin: const EdgeInsets.only(bottom: 10),
                                            shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(12)),
                                            child: ListTile(
                                              onTap: () => Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) => CaseDetailsScreen(
                                                    data: caseData,
                                                    projectFile: b['project_file'] ?? '',
                                                    // ✅ الإصلاح: زي DataTableScreen بالظبط،
                                                    // نحدد readOnly حسب دور المستخدم بدل ما
                                                    // نسيبها على القيمة الافتراضية (قابلة للتعديل)
                                                    readOnly: _isReadOnly,
                                                  ),
                                                ),
                                              ).then((_) => _search(searchCtrl.text)),
                                              leading: const Icon(Icons.person,
                                                  color: primaryNavy),
                                              title: Text(b['full_name'] ?? '',
                                                  style: const TextStyle(
                                                      fontWeight: FontWeight.bold)),
                                              subtitle: Text(
                                                '${b['phone'] ?? ''} | ${b['national_id'] ?? ''} | ${b['project_file'] ?? ''}',
                                                textDirection: TextDirection.rtl,
                                              ),
                                              trailing: const Icon(
                                                  Icons.arrow_forward_ios,
                                                  size: 14,
                                                  color: Colors.grey),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    if (totalPages > 1) _buildPaginationBar(),
                                  ],
                                )
                  : GridView.builder(
                      padding: const EdgeInsets.all(20),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 0.85,
                        crossAxisSpacing: 15,
                        mainAxisSpacing: 15,
                      ),
                      itemCount: files.length,
                      itemBuilder: (c, i) => _gridCard(
                          context,
                          files[i]["title"] as String,
                          files[i]["image"] as String),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaginationBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_right, color: Colors.white),
            onPressed: currentPage > 0 ? () => setState(() => currentPage--) : null,
          ),
          Text('صفحة ${currentPage + 1} من $totalPages',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          IconButton(
            icon: const Icon(Icons.chevron_left, color: Colors.white),
            onPressed: currentPage < totalPages - 1 ? () => setState(() => currentPage++) : null,
          ),
        ],
      ),
    );
  }

  Widget _gridCard(BuildContext context, String title, String imagePath) {
    return GestureDetector(
      onTap: () => Navigator.push(
          context,
          PageRouteBuilder(
            transitionDuration: const Duration(milliseconds: 500),
            pageBuilder: (_, animation, __) => SlideTransition(
              position: Tween<Offset>(
                      begin: const Offset(0, 1), end: Offset.zero)
                  .animate(animation),
              child: DataTableScreen(title: title),
            ),
          )),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 10,
                offset: const Offset(0, 5))
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Image.asset(
                  imagePath,
                  fit: BoxFit.contain,
                  errorBuilder: (c, e, s) => const Icon(
                      Icons.image_not_supported,
                      size: 64,
                      color: Colors.grey),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: primaryNavy)),
            ),
          ],
        ),
      ),
    );
  }
}
