import 'package:flutter/material.dart';
import 'case_data.dart';
import 'ui_helpers.dart';
import 'supabase_service.dart';

class CaseDetailsScreen extends StatefulWidget {
  final CaseData data;
  final String projectFile;
  final bool readOnly;
  const CaseDetailsScreen({
    super.key,
    required this.data,
    required this.projectFile,
    this.readOnly = false,
  });

  @override
  State<CaseDetailsScreen> createState() => _CaseDetailsScreenState();
}

class _CaseDetailsScreenState extends State<CaseDetailsScreen> {
  late TextEditingController jobCtrl, ageCtrl, incomeCtrl,
      detailsCtrl, membersCountCtrl, childrenInEducationCtrl;
  late List<TextEditingController> phoneCtrls;

  final List<Color> ratingColors = [Colors.red, Colors.yellow, Colors.green];
  late int selectedColorIndex;

  bool saving = false;

  // ✅ بتتبع أي ملف/مشروع لسه بيتحفظ في السيرفر، عشان نمنع دوس مزدوج
  // على نفس الـ chip يسبب تضارب (مثلاً تدوس تاني قبل ما الأول يخلص)
  final Set<String> _pendingFileToggles = {};
  final Set<String> _pendingProjectToggles = {};

  // ✅ جديد: خيارات المشروعات المستفيدة (multi-select)
  static const List<String> availableProjects = [
    'شنطة رمضان',
    'قلم وكراسة',
    'معرض الملابس',
  ];

  // ✅ لمقارنة الحالة الأصلية بأي تعديل يحصل
  late String _initialSnapshot;

  List<String> get availableFiles {
    const titleMap = {
      'ملف تعليم': 'تعليم',
      'ملف صحة': 'صحة',
      'ملف عرايس': 'عرايس',
      'ملف إطعام': 'إطعام',
      'ملف إنسان': 'إنسان',
      'ملف غرمات': 'غرمات',
    };
    final currentFile = titleMap[widget.projectFile] ?? widget.projectFile;
    return ['تعليم', 'إطعام', 'عرايس', 'غرمات', 'صحة', 'إنسان']
        .where((f) => f != currentFile)
        .toList();
  }

  double opacity = 0;
  double offsetY = 30;

  @override
  void initState() {
    super.initState();
    jobCtrl          = TextEditingController(text: widget.data.job);
    ageCtrl           = TextEditingController(text: widget.data.age);
    incomeCtrl        = TextEditingController(text: widget.data.income);
    detailsCtrl       = TextEditingController(text: widget.data.details);
    membersCountCtrl  = TextEditingController(text: widget.data.membersCount);
    childrenInEducationCtrl = TextEditingController(text: widget.data.childrenInEducation);

    final phonesList = widget.data.phone
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    phoneCtrls = (phonesList.isEmpty ? [''] : phonesList)
        .map((p) => TextEditingController(text: p))
        .toList();

    selectedColorIndex = widget.data.rating;
    _initialSnapshot = _buildSnapshot();

    Future.delayed(const Duration(milliseconds: 150), () {
      setState(() { opacity = 1; offsetY = 0; });
    });
  }

  @override
  void dispose() {
    jobCtrl.dispose(); ageCtrl.dispose(); incomeCtrl.dispose();
    detailsCtrl.dispose(); membersCountCtrl.dispose(); childrenInEducationCtrl.dispose();
    for (final c in phoneCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  String _buildSnapshot() {
    final phones = phoneCtrls.map((c) => c.text.trim()).join(',');
    return [
      jobCtrl.text, ageCtrl.text, incomeCtrl.text, detailsCtrl.text,
      membersCountCtrl.text, childrenInEducationCtrl.text, phones, widget.data.status,
      widget.data.houseType, selectedColorIndex.toString(),
    ].join('|');
  }

  bool get _hasUnsavedChanges =>
      !widget.readOnly && _buildSnapshot() != _initialSnapshot;

  void _addPhone() {
    setState(() => phoneCtrls.add(TextEditingController()));
  }

  void _removePhone(int index) {
    setState(() {
      phoneCtrls[index].dispose();
      phoneCtrls.removeAt(index);
    });
  }

  Future<void> _save() async {
    if (widget.data.supabaseId.isEmpty || saving) return;

    setState(() => saving = true);

    final joinedPhones = phoneCtrls
        .map((c) => c.text.trim())
        .where((p) => p.isNotEmpty)
        .join(', ');

    widget.data
      ..job          = jobCtrl.text
      ..age          = ageCtrl.text
      ..income       = incomeCtrl.text
      ..phone        = joinedPhones
      ..details      = detailsCtrl.text
      ..membersCount = membersCountCtrl.text
      ..childrenInEducation = childrenInEducationCtrl.text
      ..rating       = selectedColorIndex;

    final map = widget.data.toMap();
    map['project_file'] = widget.projectFile;

    try {
      await SupabaseService.updateBeneficiary(widget.data.supabaseId, map);
      _initialSnapshot = _buildSnapshot(); // ✅ بعد الحفظ، الحالة الحالية بقت "محفوظة"
      if (!mounted) return;
      showSuccessSnack(context, 'تم حفظ البيانات بنجاح');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      showErrorSnack(context, 'حصل خطأ أثناء الحفظ، حاول تاني');
    }
  }

  // ✅ تحذير قبل الخروج لو في تعديلات لسه ما اتحفظتش
  Future<void> _handleBack() async {
    if (_hasUnsavedChanges) {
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
        backgroundColor: const Color(0xFF0B0F3A),
        appBar: AppBar(
          backgroundColor: Colors.transparent, elevation: 0, centerTitle: true,
          iconTheme: const IconThemeData(color: Colors.white),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios),
            onPressed: _handleBack,
          ),
          title: Text(widget.data.name,
              style: const TextStyle(color: Colors.white,
                  fontWeight: FontWeight.bold)),
          // ✅ جديد: سجل النشاط (مين ضاف/عدّل وإمتى) — للأدمن بس
          actions: [
            if (SupabaseService.getRole() == 'admin' &&
                widget.data.supabaseId.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.history),
                tooltip: 'سجل النشاط',
                onPressed: _showActivityLog,
              ),
          ],
        ),
        body: AnimatedOpacity(
          duration: const Duration(milliseconds: 500),
          opacity: opacity,
          child: AnimatedSlide(
            duration: const Duration(milliseconds: 500),
            offset: Offset(0, offsetY / 100),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.blueAccent.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('الملف: ${widget.projectFile}',
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: _input('الوظيفة', jobCtrl)),
                      const SizedBox(width: 12),
                      Expanded(child: _input('السن', ageCtrl)),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: _drop('الحالة',
                          ['أعزب/ة', 'متزوج/ة', 'مطلق/ة', 'أرمل/ة'],
                          widget.data.status,
                          (v) => setState(() => widget.data.status = v!))),
                      const SizedBox(width: 12),
                      Expanded(child: _input('الدخل', incomeCtrl)),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: _drop('نوع المنزل',
                          ['ملك', 'إيجار'],
                          widget.data.houseType.isEmpty
                              ? 'ملك'
                              : widget.data.houseType,
                          (v) => setState(() => widget.data.houseType = v!))),
                      const SizedBox(width: 12),
                      Expanded(child: _input('عدد الأفراد', membersCountCtrl)),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: _input('عدد الأطفال الملتحقين بالتعليم', childrenInEducationCtrl)),
                      const SizedBox(width: 12),
                      const Expanded(child: SizedBox()),
                    ]),
                    const SizedBox(height: 12),

                    // ── تليفون: أكتر من قيمة ──────────────────────
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('تليفون', style: TextStyle(color: Colors.white70)),
                        const SizedBox(height: 5),
                        ...List.generate(phoneCtrls.length, (i) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                if (!widget.readOnly && phoneCtrls.length > 1)
                                  IconButton(
                                    icon: const Icon(Icons.remove_circle,
                                        color: Colors.redAccent),
                                    onPressed: () => _removePhone(i),
                                  ),
                                Expanded(
                                  child: TextField(
                                    controller: phoneCtrls[i],
                                    textAlign: TextAlign.right,
                                    enabled: !widget.readOnly,
                                    keyboardType: TextInputType.phone,
                                    decoration: InputDecoration(
                                      filled: true,
                                      fillColor: widget.readOnly
                                          ? Colors.white60
                                          : Colors.white,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide.none,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        if (!widget.readOnly)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: _addPhone,
                              icon: const Icon(Icons.add, color: Colors.white70),
                              label: const Text('إضافة تليفون',
                                  style: TextStyle(color: Colors.white70)),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _input('تفاصيل الحالة', detailsCtrl, lines: 3),
                    const SizedBox(height: 20),

                    if (!widget.readOnly) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          const Text('ملفات إضافية',
                              style: TextStyle(color: Colors.white)),
                          const SizedBox(width: 6),
                          _instantSaveHint(),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8, runSpacing: 6,
                        children: availableFiles.map((file) {
                          final selected =
                              widget.data.linkedFiles.contains(file);
                          final isPending = _pendingFileToggles.contains(file);
                          return FilterChip(
                            label: Text(file),
                            selected: selected,
                            selectedColor: Colors.blueAccent,
                            // ✅ لو نفس الملف لسه بيتحفظ، نمنع دوس تاني عليه
                            onSelected: isPending ? null : (v) async {
                              setState(() {
                                _pendingFileToggles.add(file);
                                v
                                    ? widget.data.linkedFiles.add(file)
                                    : widget.data.linkedFiles.remove(file);
                              });
                              try {
                                await SupabaseService.toggleBeneficiaryFile(
                                  widget.data.supabaseId,
                                  file,
                                  v,
                                );
                              } catch (e) {
                               debugPrint('❌ toggleBeneficiaryFile error: $e');
                               if (!context.mounted) return;
                                // ✅ رجّع الحالة القديمة لو فشل التحديث
                                setState(() => v
                                    ? widget.data.linkedFiles.remove(file)
                                    : widget.data.linkedFiles.add(file));
                                showErrorSnack(context, 'حصل خطأ، حاول تاني');
                              } finally {
                                if (mounted) {
                                  setState(() => _pendingFileToggles.remove(file));
                                }
                              }
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),

                      // ── ✅ جديد: المشروعات المستفيدة (multi-select) ──────────
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          const Text('المشروعات المستفيدة',
                              style: TextStyle(color: Colors.white)),
                          const SizedBox(width: 6),
                          _instantSaveHint(),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8, runSpacing: 6,
                        children: availableProjects.map((project) {
                          final selected =
                              widget.data.projects.contains(project);
                          final isPending =
                              _pendingProjectToggles.contains(project);
                          return FilterChip(
                            label: Text(project),
                            selected: selected,
                            selectedColor: Colors.greenAccent,
                            // ✅ لو نفس المشروع لسه بيتحفظ، نمنع دوس تاني عليه
                            onSelected: isPending ? null : (v) async {
                              setState(() {
                                _pendingProjectToggles.add(project);
                                v
                                    ? widget.data.projects.add(project)
                                    : widget.data.projects.remove(project);
                              });
                              try {
                                await SupabaseService.toggleBeneficiaryProject(
                                  widget.data.supabaseId,
                                  project,
                                  v,
                                );
                              } catch (e) {
                                debugPrint('❌ toggleBeneficiaryProject error: $e');
                                if (!context.mounted) return;
                                // ✅ رجّع الحالة القديمة لو فشل التحديث
                                setState(() => v
                                    ? widget.data.projects.remove(project)
                                    : widget.data.projects.add(project));
                                showErrorSnack(context, 'حصل خطأ، حاول تاني');
                              } finally {
                                if (mounted) {
                                  setState(
                                      () => _pendingProjectToggles.remove(project));
                                }
                              }
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),
                      // ──────────────────────────────────────────────────────

                      const Text('تقييم الحالة',
                          style: TextStyle(color: Colors.white)),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: List.generate(
                            3,
                            (i) => GestureDetector(
                                  onTap: () =>
                                      setState(() => selectedColorIndex = i),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    width: 52, height: 52,
                                    decoration: BoxDecoration(
                                      color: ratingColors[i],
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: selectedColorIndex == i
                                            ? Colors.white
                                            : Colors.transparent,
                                        width: 2,
                                      ),
                                    ),
                                    child: selectedColorIndex == i
                                        ? const Icon(Icons.check,
                                            color: Colors.black)
                                        : null,
                                  ),
                                )),
                      ),
                      const SizedBox(height: 30),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'باقي البيانات (زي الوظيفة والتفاصيل) محتاجة تدوس الزرار ده عشان تتحفظ',
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 11),
                          textAlign: TextAlign.right,
                        ),
                      ),
                      const SizedBox(height: 8),
                      // ✅ زرار بارتفاع ثابت مع spinner جواه وقت الحفظ
                      ElevatedButton(
                        onPressed: saving ? null : _save,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          disabledBackgroundColor: Colors.white70,
                          foregroundColor: const Color(0xFF0B0F3A),
                          minimumSize: const Size(double.infinity, 55),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: saving
                            ? const SizedBox(
                                width: 22, height: 22,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Color(0xFF0B0F3A)),
                              )
                            : const Text('حفظ البيانات',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],

                    if (widget.readOnly) ...[
                      const SizedBox(height: 20),
                      const Text('ملفات إضافية',
                          style: TextStyle(color: Colors.white)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8, runSpacing: 6,
                        children: widget.data.linkedFiles.map((file) =>
                          Chip(
                            label: Text(file),
                            backgroundColor: Colors.blueAccent.withValues(alpha: 0.3),
                            labelStyle: const TextStyle(color: Colors.white),
                          )
                        ).toList(),
                      ),
                      const SizedBox(height: 20),

                      // ── ✅ جديد: عرض المشروعات المستفيدة في وضع العرض فقط ──
                      const Text('المشروعات المستفيدة',
                          style: TextStyle(color: Colors.white)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8, runSpacing: 6,
                        children: widget.data.projects.map((project) =>
                          Chip(
                            label: Text(project),
                            backgroundColor: Colors.greenAccent.withValues(alpha: 0.3),
                            labelStyle: const TextStyle(color: Colors.white),
                          )
                        ).toList(),
                      ),
                      const SizedBox(height: 20),
                      // ──────────────────────────────────────────────────────

                      const Text('تقييم الحالة',
                          style: TextStyle(color: Colors.white)),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: List.generate(
                            3,
                            (i) => AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: 52, height: 52,
                                  decoration: BoxDecoration(
                                    color: ratingColors[i].withValues(
                                        alpha: selectedColorIndex == i ? 1 : 0.3),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: selectedColorIndex == i
                                          ? Colors.white
                                          : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                  child: selectedColorIndex == i
                                      ? const Icon(Icons.check,
                                          color: Colors.black)
                                      : null,
                                )),
                      ),
                      const SizedBox(height: 20),
                      const Center(
                        child: Text('وضع العرض فقط',
                            style: TextStyle(
                                color: Colors.white38, fontSize: 13)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ✅ توضيح صغير جنب عناوين "ملفات إضافية" و"المشروعات المستفيدة" إن
  // الاختيار بيتحفظ فورًا، عكس باقي الحقول اللي محتاجة زرار "حفظ البيانات"
  // ✅ جديد: بيورّي سجل النشاط بتاع الحالة دي (مين ضافها/عدّلها وإمتى بالظبط)
  // — الزرار نفسه ظاهر للأدمن بس، والـ RLS في قاعدة البيانات متحقق منها
  // كمان (دفاع مزدوج، مش بس إخفاء في الواجهة)
  void _showActivityLog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        builder: (ctx, scrollController) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('سجل النشاط',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 12),
              Expanded(
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: SupabaseService
                      .fetchBeneficiaryActivityLog(widget.data.supabaseId),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final logs = snapshot.data ?? [];
                    if (logs.isEmpty) {
                      return const Center(
                          child: Text('لا يوجد سجل نشاط مسجّل لهذه الحالة'));
                    }
                    return ListView.separated(
                      controller: scrollController,
                      itemCount: logs.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (c, i) {
                        final log = logs[i];
                        final action = log['action'] as String? ?? '';
                        final actorName =
                            log['actor_name'] as String? ?? 'غير معروف';
                        final detail = log['detail'] as String?;
                        final createdAt = log['created_at'] as String? ?? '';
                        final isCreated = action == 'created';
                        final label = isCreated
                            ? 'تم إنشاء الحالة'
                            : (detail ?? 'تم تعديل بيانات الحالة');
                        return ListTile(
                          leading: Icon(
                            isCreated
                                ? Icons.add_circle_outline
                                : Icons.edit_outlined,
                            color: isCreated ? Colors.green : Colors.blue,
                          ),
                          title: Text(label, textAlign: TextAlign.right),
                          subtitle: Text(
                            '$actorName  •  ${_formatLogTimestamp(createdAt)}',
                            textAlign: TextAlign.right,
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // بيحوّل التاريخ من صيغة ISO الجاية من قاعدة البيانات لصيغة عربية
  // مفهومة (يوم شهر سنة - الساعة:الدقيقة ص/م)، من غير ما نحتاج مكتبة intl
  String _formatLogTimestamp(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      const months = [
        'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
        'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
      ];
      final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      final period = dt.hour >= 12 ? 'م' : 'ص';
      final minute = dt.minute.toString().padLeft(2, '0');
      return '${dt.day} ${months[dt.month - 1]} ${dt.year} - $hour12:$minute $period';
    } catch (_) {
      return iso;
    }
  }

  Widget _instantSaveHint() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.greenAccent.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Text(
        'يُحفظ فورًا',
        style: TextStyle(color: Colors.greenAccent, fontSize: 10),
      ),
    );
  }

  Widget _input(String label, TextEditingController ctrl, {int lines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 5),
        TextField(
          controller: ctrl,
          maxLines: lines,
          textAlign: TextAlign.right,
          enabled: !widget.readOnly,
          decoration: InputDecoration(
            filled: true,
            fillColor: widget.readOnly ? Colors.white60 : Colors.white,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none),
          ),
        ),
      ],
    );
  }

  Widget _drop(String label, List<String> items, String current,
      ValueChanged<String?> onChange) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: widget.readOnly ? Colors.white60 : Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButton<String>(
            value: current,
            isExpanded: true,
            underline: const SizedBox(),
            onChanged: widget.readOnly ? null : onChange,
            items: items
                .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                .toList(),
          ),
        ),
      ],
    );
  }
}
