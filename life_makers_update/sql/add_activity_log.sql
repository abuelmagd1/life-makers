-- ============================================================================
-- سجل نشاط الحالات: مين ضاف/عدّل، إمتى بالظبط (يوم + ساعة)، ظاهر للأدمن بس
-- ============================================================================

create table beneficiary_activity_log (
  id uuid default gen_random_uuid() primary key,
  beneficiary_id uuid references beneficiaries(id) on delete cascade,
  actor_id uuid references profiles(id),
  actor_name text,                      -- بننسخ الاسم وقت الحدث نفسه، عشان
                                         -- لو حد اتغيّر اسمه أو اتحذف بعدين
                                         -- السجل القديم يفضل واضح
  action text not null check (action in ('created', 'updated')),
  detail text,                          -- تفاصيل اختيارية (مثلاً "أضاف ملف: تعليم")
  created_at timestamptz default now()
);

create index on beneficiary_activity_log(beneficiary_id);

alter table beneficiary_activity_log enable row level security;

-- أي حد عنده صلاحية على الحالات (أدمن/عضو/ليدر) يقدر "يكتب" في السجل —
-- لأنه هو نفسه اللي بيعمل الإجراء اللي بنسجّله
create policy "Staff insert activity log"
on beneficiary_activity_log for insert to public
with check (public.is_admin_member_leader());

-- بس الأدمن يقدر "يشوف" السجل، زي ما طلبت بالظبط
create policy "Admin view activity log"
on beneficiary_activity_log for select to public
using (public.is_admin());

-- ملحوظة: مفيش policies لـ UPDATE أو DELETE على الجدول ده عن قصد — سجل
-- النشاط لازم يفضل ثابت من غير أي تعديل بعد كتابته (append-only)
