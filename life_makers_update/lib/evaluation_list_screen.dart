import 'package:flutter/material.dart';
import 'colors.dart';
import 'app_background.dart';
import 'ui_helpers.dart';
import 'evaluation_data.dart';
import 'evaluation_edit_screen.dart';
import 'skill_data.dart';
import 'supabase_service.dart';

class EvaluationListScreen extends StatefulWidget {
  final SkillData member;
  const EvaluationListScreen({super.key, required this.member});

  @override
  State<EvaluationListScreen> createState() => _EvaluationListScreenState();
}

class _EvaluationListScreenState extends State<EvaluationListScreen> {
  List<EvaluationData> evaluations = [];
  bool isLoading = true;
  bool hasError = false;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      isLoading = true;
      hasError = false;
    });
    try {
      final data = await SupabaseService.fetchEvaluations(widget.member.id);
      if (!mounted) return;
      setState(() {
        evaluations = data.map((e) => EvaluationData.fromMap(e)).toList()
          ..sort((a, b) => b.evalMonth.compareTo(a.evalMonth));
        isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        hasError = true;
      });
    }
  }

  void _openEditor({EvaluationData? existing}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EvaluationEditScreen(
          member: widget.member,
          existing: existing,
        ),
      ),
    ).then((changed) {
      if (changed == true) _fetch();
    });
  }

  Future<void> _delete(EvaluationData e) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('هل تريد حذف هذا التقييم؟', textAlign: TextAlign.center),
        content: Text(
          e.evalMonth.isEmpty ? 'التقييم هيتحذف نهائيًا' : 'تقييم "${e.evalMonth}" هيتحذف نهائيًا',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('لا')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('نعم، احذف', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    // ✅ لُفّت بـ try/catch — بعد ما deleteEvaluation بقى يسيب الأخطاء تطلع
    // بره، من غير try/catch هنا كان ممكن الحذف يفشل من غير أي رسالة توضح
    // للمستخدم، وميحصلش refresh للقائمة
    try {
      await SupabaseService.deleteEvaluation(e.id);
      await _fetch();
      if (mounted) showSuccessSnack(context, 'تم الحذف بنجاح');
    } catch (err) {
      debugPrint('❌ delete evaluation error: $err');
      if (mounted) showErrorSnack(context, 'حصل خطأ أثناء الحذف، حاول تاني');
    }
  }

  Color _scoreColor(int total) {
    if (total >= 85) return Colors.green;
    if (total >= 65) return Colors.orange;
    return Colors.red;
  }

  // ✅ متوسط تقييم الليدر لكل الاستمارات
  double get _averageScore {
    if (evaluations.isEmpty) return 0;
    final total = evaluations.fold<int>(0, (sum, e) => sum + e.leaderScore);
    return total / evaluations.length;
  }

  Widget _summaryCard() {
    final avg = _averageScore;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          // متوسط التقييم
          Expanded(
            child: Column(
              children: [
                Text(
                  evaluations.isEmpty ? '—' : avg.toStringAsFixed(0),
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: evaluations.isEmpty ? Colors.grey : _scoreColor(avg.round()),
                  ),
                ),
                const SizedBox(height: 2),
                const Text('متوسط التقييم', style: TextStyle(fontSize: 12, color: Colors.black54)),
              ],
            ),
          ),
          Container(width: 1, height: 40, color: Colors.grey.shade200),
          // عدد الاستمارات
          Expanded(
            child: Column(
              children: [
                Text('${evaluations.length}',
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: primaryNavy)),
                const SizedBox(height: 2),
                const Text('عدد الاستمارات', style: TextStyle(fontSize: 12, color: Colors.black54)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 10),
              buildHeader('استمارات ${widget.member.name}'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    const Icon(Icons.groups, color: Colors.white70, size: 18),
                    const SizedBox(width: 6),
                    Text(widget.member.committee,
                        style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ],
                ),
              ),
              if (!isLoading && !hasError) _summaryCard(),
              Expanded(
                child: isLoading
                    ? const Center(child: CircularProgressIndicator(color: Colors.white))
                    : hasError
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.error_outline, color: Colors.white70, size: 40),
                                const SizedBox(height: 10),
                                const Text('حصل خطأ في تحميل التقييمات',
                                    style: TextStyle(color: Colors.white70)),
                                const SizedBox(height: 10),
                                ElevatedButton(onPressed: _fetch, child: const Text('حاول تاني')),
                              ],
                            ),
                          )
                        : evaluations.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.assignment_outlined,
                                          color: Colors.white54, size: 56),
                                      const SizedBox(height: 12),
                                      const Text(
                                        'لا يوجد تقييمات بعد',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 17,
                                            fontWeight: FontWeight.bold),
                                      ),
                                      const SizedBox(height: 6),
                                      const Text(
                                        'اضغط + لإضافة أول استمارة تقييم لهذا العضو',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(color: Colors.white60, fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : RefreshIndicator(
                                onRefresh: _fetch,
                                child: ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                                  itemCount: evaluations.length,
                                  itemBuilder: (c, i) {
                                    final e = evaluations[i];
                                    final total = e.leaderScore;
                                    return Card(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      elevation: 2,
                                      shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(14)),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () => _openEditor(existing: e),
                                        child: Padding(
                                          padding: const EdgeInsets.all(14),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 46,
                                                height: 46,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: _scoreColor(total).withValues(alpha: 0.12),
                                                ),
                                                child: Center(
                                                  child: Text(
                                                    '$total',
                                                    style: TextStyle(
                                                        color: _scoreColor(total),
                                                        fontWeight: FontWeight.bold,
                                                        fontSize: 15),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.end,
                                                  children: [
                                                    Text(
                                                      e.evalMonth.isEmpty ? 'بدون شهر' : e.evalMonth,
                                                      style: const TextStyle(
                                                          fontWeight: FontWeight.bold, fontSize: 15),
                                                    ),
                                                    const SizedBox(height: 3),
                                                    Text(
                                                      'تقييم الليدر: $total / 100',
                                                      style: const TextStyle(
                                                          color: Colors.black54, fontSize: 12),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              IconButton(
                                                icon: const Icon(Icons.delete_outline,
                                                    color: Colors.red),
                                                onPressed: () => _delete(e),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        backgroundColor: primaryNavy,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('تقييم جديد', style: TextStyle(color: Colors.white)),
      ),
    );
  }
}
