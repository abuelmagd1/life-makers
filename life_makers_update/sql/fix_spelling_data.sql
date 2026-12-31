-- ============================================================================
-- تصحيح الأخطاء الإملائية في البيانات الموجودة فعلاً، عشان تطابق التعديلات
-- اللي اتعملت في كود التطبيق (وميحصلش تناقض بين القديم والجديد)
-- ============================================================================

-- 1) "ملف صحه" -> "ملف صحة" في project_file بتاعة المستفيدين
update beneficiaries set project_file = 'ملف صحة' where project_file = 'ملف صحه';

-- 2) "اعزب/ة" -> "أعزب/ة" في status
update beneficiaries set status = 'أعزب/ة' where status = 'اعزب/ة';

-- 3) "ارمل/ة" -> "أرمل/ة" في status
update beneficiaries set status = 'أرمل/ة' where status = 'ارمل/ة';

-- 4) فحص أخير: اتأكد إن مفيش صفوف لسه فيها الإملاء القديم (المفروض تطلع فاضية)
select project_file, count(*) from beneficiaries
where project_file = 'ملف صحه'
group by project_file;

select status, count(*) from beneficiaries
where status in ('اعزب/ة', 'ارمل/ة')
group by status;
