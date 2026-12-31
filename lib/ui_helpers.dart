// ui_helpers.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:open_filex/open_filex.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui';

Widget buildGlassCard({required Widget child}) {
  return ClipRRect(
    borderRadius: BorderRadius.circular(25),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(25),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: child,
      ),
    ),
  );
}

Widget buildModernTextField(
  String hint,
  IconData icon, {
  bool isPass = false,
  TextEditingController? controller,
  TextInputType? keyboardType,
  TextInputAction? textInputAction,
  ValueChanged<String>? onSubmitted,
  List<String>? autofillHints,
}) {
  return TextField(
    controller: controller,
    obscureText: isPass,
    keyboardType: keyboardType,
    textInputAction: textInputAction,
    onSubmitted: onSubmitted,
    autofillHints: autofillHints,
    cursorColor: Colors.white,
    style: const TextStyle(color: Colors.white, fontSize: 15),
    decoration: InputDecoration(
      prefixIcon: Icon(icon, color: Colors.white70),
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white54, fontSize: 14),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.06),
      contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 15),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: Colors.white, width: 1.2),
      ),
    ),
  );
}

class PasswordField extends StatefulWidget {
  final String hint;
  final IconData icon;
  final TextEditingController? controller;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final List<String>? autofillHints;

  const PasswordField({
    super.key,
    required this.hint,
    this.icon = Icons.lock_outline,
    this.controller,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints,
  });

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      obscureText: _obscure,
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onSubmitted,
      autofillHints: widget.autofillHints,
      cursorColor: Colors.white,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: InputDecoration(
        prefixIcon: Icon(widget.icon, color: Colors.white70),
        suffixIcon: IconButton(
          icon: Icon(
            _obscure ? Icons.visibility_off : Icons.visibility,
            color: Colors.white54,
          ),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
        hintText: widget.hint,
        hintStyle: const TextStyle(color: Colors.white54, fontSize: 14),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.06),
        contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 15),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Colors.white, width: 1.2),
        ),
      ),
    );
  }
}

Widget buildActionButton(String label, VoidCallback? onPressed, {bool loading = false}) {
  return Container(
    width: double.infinity,
    height: 55,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(15),
      gradient: const LinearGradient(
        colors: [Color(0xFF4C6FFF), Color(0xFF6A5CFF)],
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.blueAccent.withValues(alpha: 0.25),
          blurRadius: 25,
          offset: const Offset(0, 12),
        ),
      ],
    ),
    child: ElevatedButton(
      onPressed: loading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.transparent,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      child: loading
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : Text(label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1)),
    ),
  );
}

Widget buildHeader(String title) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 35),
    child: Row(
      children: [
        const BackButton(color: Colors.white),
        const Spacer(),
        Text(title,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold)),
      ],
    ),
  );
}

Widget buildSearchField(ValueChanged<String> onChanged) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
    child: TextField(
      onChanged: onChanged,
      textAlign: TextAlign.right,
      decoration: InputDecoration(
        hintText: "ابحث...",
        prefixIcon: const Icon(Icons.search),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );
}

class DebouncedSearchField extends StatefulWidget {
  final ValueChanged<String> onChanged;
  final String hint;
  final Duration delay;

  const DebouncedSearchField({
    super.key,
    required this.onChanged,
    this.hint = "ابحث...",
    this.delay = const Duration(milliseconds: 400),
  });

  @override
  State<DebouncedSearchField> createState() => _DebouncedSearchFieldState();
}

class _DebouncedSearchFieldState extends State<DebouncedSearchField> {
  Timer? _debounce;
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(widget.delay, () => widget.onChanged(value));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
      child: TextField(
        controller: _ctrl,
        onChanged: _onChanged,
        textAlign: TextAlign.right,
        decoration: InputDecoration(
          hintText: widget.hint,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _ctrl,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _ctrl.clear();
                      _debounce?.cancel();
                      widget.onChanged('');
                    },
                  ),
          ),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }
}

Widget buildTableSkeleton({int rows = 6, int columns = 4}) {
  return Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      children: List.generate(rows, (r) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(columns, (c) {
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Container(
                    height: 16,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              );
            }),
          ),
        );
      }),
    ),
  );
}

void showSuccessSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message, textAlign: TextAlign.right),
      backgroundColor: Colors.green,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}

void showErrorSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message, textAlign: TextAlign.right),
      backgroundColor: Colors.redAccent,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}

void showExportingDialog(BuildContext context) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const AlertDialog(
      content: Row(
        children: [
          CircularProgressIndicator(),
          SizedBox(width: 16),
          Text('جاري تجهيز الملف...'),
        ],
      ),
    ),
  );
}

// يرجّع القائمة معكوسة عشان جدول الـ PDF (اللي مبيعرفش RTL تلقائي)
// أول عنصر في القائمة الأصلية (مثلاً "الاسم") يظهر في أقصى اليمين
List<T> reversedForPdf<T>(List<T> list) => list.reversed.toList();

// يحط آخر عنصر (عادة الرقم التسلسلي #) في أول القائمة
// عشان في شيت الإكسل (بعد ما نفعّل isRTL) يظهر في أقصى اليمين
List<T> reorderForExcel<T>(List<T> list) {
  if (list.isEmpty) return list;
  return [list.last, ...list.sublist(0, list.length - 1)];
}

// لو الحالة ليها أكتر من رقم تليفون (مفصولين بفاصلة)
// بيرجعهم كل واحد في سطر لوحده بدل ما يكونوا جنب بعض
String formatPhonesMultiline(String phone) {
  final parts = phone
      .split(',')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  return parts.isEmpty ? '-' : parts.join('\n');
}

// بيرجع الـ mime type المناسب حسب امتداد الملف، بيتبعت للكود النيتف
String _mimeStringFor(String ext) {
  switch (ext.toLowerCase()) {
    case 'pdf':
      return 'application/pdf';
    case 'xlsx':
      return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    case 'csv':
      return 'text/csv';
    default:
      return 'application/octet-stream';
  }
}

// ✅ قناة التواصل مع كود Kotlin نيتف بيحفظ في MediaStore.Downloads مباشرة.
// استخدمنا كود نيتف بنتحكم فيه بالكامل بدل باكدج خارجية (file_saver) عشان
// الـ API بتاعها بيتغير بين النسخ، وكمان مش واضح فين بالظبط بتحفظ الملف
// فعليًا على أندرويد 10+ (Scoped Storage) - MediaStore هو المسار الرسمي
// المضمون من جوجل عشان الملف يظهر في تطبيق "الملفات" ومجلد Downloads.
const MethodChannel _downloadsChannel = MethodChannel('app.channel/downloads');

Future<String?> _saveViaMediaStore(
    Uint8List bytes, String fileName, String mimeType) async {
  try {
    final path = await _downloadsChannel.invokeMethod<String>(
      'saveToDownloads',
      {'bytes': bytes, 'fileName': fileName, 'mimeType': mimeType},
    );
    return path;
  } catch (e) {
    debugPrint('⚠️ فشل الحفظ عبر MediaStore: $e');
    return null;
  }
}

enum _ExportChoice { download, share }

// ✅ نافذة اختيار صريحة بدل الفولباك الصامت - المستخدم بيقرر هو عايز إيه
Future<_ExportChoice?> _askExportChoice(BuildContext context) {
  return showModalBottomSheet<_ExportChoice>(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('عايز تعمل إيه بالملف؟',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ),
          ListTile(
            leading: const Icon(Icons.download_rounded, color: Colors.green),
            title: const Text('تحميل مباشر لمجلد التنزيلات', textAlign: TextAlign.right),
            onTap: () => Navigator.pop(ctx, _ExportChoice.download),
          ),
          ListTile(
            leading: const Icon(Icons.share_rounded, color: Colors.blue),
            title: const Text('مشاركة (واتساب، إيميل، تليجرام...)', textAlign: TextAlign.right),
            onTap: () => Navigator.pop(ctx, _ExportChoice.share),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

// رسالة نجاح التحميل مع زرار "فتح" يفتح الملف من جوّه التطبيق مباشرة
void _showDownloadSuccessSnack(BuildContext context, String savedPath) {
  ScaffoldMessenger.of(context).clearSnackBars();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: const Text('تم تحميل الملف في مجلد التنزيلات 📁', textAlign: TextAlign.right),
      backgroundColor: Colors.green,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      action: SnackBarAction(
        label: 'فتح',
        textColor: Colors.white,
        onPressed: () async {
          try {
            final result = await OpenFilex.open(savedPath);
            if (result.type != ResultType.done && context.mounted) {
              showErrorSnack(context, 'الملف محفوظ، لكن مفيش تطبيق يقدر يفتحه على الجهاز');
            }
          } catch (e) {
            debugPrint('⚠️ تعذر فتح الملف: $e');
            if (context.mounted) {
              showErrorSnack(context, 'الملف محفوظ في التنزيلات، بس تعذر فتحه من هنا');
            }
          }
        },
      ),
    ),
  );
}

Future<void> _shareFile(BuildContext context, File file, String fileName) async {
  try {
    await Share.shareXFiles([XFile(file.path)], text: fileName);
  } catch (e) {
    debugPrint('⚠️ فشلت المشاركة: $e');
    if (context.mounted) {
      showErrorSnack(context, 'تعذر مشاركة الملف، حاول تاني');
    }
  }
}

// ✅ أول حاجة بتسأل المستخدم يعايز يحمّل ولا يشارك، وبعدين تنفذ اختياره.
// التحميل المباشر بيتم عن طريق MediaStore.Downloads (كود نيتف)، مش باكدج
// خارجية، عشان نضمن إن الملف فعلًا هيظهر في مجلد التنزيلات على الجهاز.
Future<void> saveOrShareFile(
    BuildContext context, File file, String fileName) async {
  final choice = await _askExportChoice(context);
  if (choice == null || !context.mounted) return;

  if (choice == _ExportChoice.share) {
    await _shareFile(context, file, fileName);
    return;
  }

  try {
    final bytes = await file.readAsBytes();
    final dotIndex = fileName.lastIndexOf('.');
    final ext = dotIndex != -1 ? fileName.substring(dotIndex + 1) : '';
    final path = await _saveViaMediaStore(bytes, fileName, _mimeStringFor(ext));
    if (path == null) throw Exception('فشل الحفظ عبر MediaStore');

    if (!context.mounted) return;
    HapticFeedback.lightImpact();
    _showDownloadSuccessSnack(context, path);
  } catch (e) {
    debugPrint('⚠️ فشل التحميل المباشر: $e');
    if (context.mounted) {
      showErrorSnack(context, 'تعذر التحميل المباشر، جرب خيار المشاركة بدل منه');
    }
  }
}