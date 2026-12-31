-- إضافة عمود جديد لعدد الأطفال الملتحقين بالتعليم لكل حالة مستفيد
alter table beneficiaries add column if not exists children_in_education text;
