-- ============================================================================
-- تشديد RLS بتاعة evaluations: الليدر يقدر يقيّم بس أعضاء (role='member')
-- في لجنته، مش أي حد تاني (ليدر زميله أو نفسه) حتى لو نفس اللجنة
-- ============================================================================

create or replace function public.can_manage_evaluation(eval_committee text, eval_member_id text)
returns boolean
language sql security definer stable set search_path = public
as $$
  select exists (
    select 1 from profiles p
    where p.id = auth.uid()
      and (
        p.role = 'admin'
        or (
          p.role = 'leader'
          and p.committee = eval_committee
          and exists (
            select 1 from profiles m
            where m.id::text = eval_member_id
              and m.role = 'member'
          )
        )
      )
  );
$$;

drop policy if exists "Admin leader manage evaluations" on evaluations;

create policy "Admin leader manage evaluations"
on evaluations for all to public
using (public.can_manage_evaluation(committee, member_id::text))
with check (public.can_manage_evaluation(committee, member_id::text));
