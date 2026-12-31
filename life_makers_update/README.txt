تحديث تطبيق صناع حياة المحمودية
================================

1) فك الزيب داخل فولدر المشروع (life_makers) بحيث فولدر lib يتدمج مع فولدر lib الحالي
   واختار "Replace" / "استبدال" لما يسألك عن الملفات المتكررة.
   (الملفات اللي مش موجودة في الزيب ما بتتأثر: colors.dart, ui_helpers.dart, main.dart ... إلخ)

2) امسح الملف ده من المشروع (كود ميت مش مستخدم):
      lib/mock_db.dart

3) شغّل سكريبتات SQL في Supabase > SQL Editor — بس اللي لسه ما شغلتوش:
      sql/add_activity_log.sql              -> جدول سجل النشاط (للأدمن بس)
      sql/add_children_education_column.sql -> عمود "عدد الأطفال الملتحقين بالتعليم"
      sql/fix_spelling_data.sql             -> تصحيح الإملاء في البيانات القديمة
      sql/fix_evaluation_target_role.sql    -> الليدر يقيّم بس أعضاء (member) في لجنته
      sql/cleanup_duplicate_policies.sql    -> تنظيف policy مكررة (اختياري)

4) بعد كده:
      flutter clean
      flutter pub get
      flutter run
