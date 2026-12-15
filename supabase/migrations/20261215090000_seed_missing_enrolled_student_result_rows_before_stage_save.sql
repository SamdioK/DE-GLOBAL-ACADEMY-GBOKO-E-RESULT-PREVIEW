-- Seed a draft result row for every active enrolment before stage-score save.
-- This fixes the case where the score sheet correctly displays all enrolled
-- students but one or more students do not yet have a row in public.results.
-- New rows use NULL assessment values so blank scores are never treated as zero.

create or replace function public.save_result_assessment_stage_scores(
 p_class_id uuid,p_subject_id uuid,p_academic_session_id uuid,p_term_id uuid,
 p_assessment_stage integer,p_entries jsonb
) returns jsonb
language plpgsql security definer
set search_path to 'public','pg_temp'
as $function$
declare
 v_actor public.profiles%rowtype;
 v_seeded integer:=0;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if p_assessment_stage is null or p_assessment_stage not between 1 and 4 then
  raise exception 'Assessment stage must be 1 to 4';
 end if;
 if jsonb_typeof(p_entries)<>'array' or jsonb_array_length(p_entries)=0 then
  raise exception 'Provide the complete registered-subject student score list';
 end if;

 select * into v_actor from public.profiles where id=auth.uid() and is_active=true;
 if not found or v_actor.school_id is null
    or (v_actor.role<>'subject_teacher' and not exists(
      select 1 from public.profile_roles pr
      where pr.profile_id=auth.uid() and pr.role='subject_teacher' and pr.is_active=true
    )) then
  raise exception 'An active Subject Teacher account is required';
 end if;

 if not exists(select 1 from public.classes c where c.id=p_class_id and c.school_id=v_actor.school_id) then
  raise exception 'Class arm not found';
 end if;
 if not exists(select 1 from public.teacher_assignments a
   where a.school_id=v_actor.school_id and a.teacher_id=auth.uid()
     and a.class_id=p_class_id and a.subject_id=p_subject_id
     and a.academic_session_id=p_academic_session_id and a.term_id=p_term_id
     and a.is_active=true) then
  raise exception 'You are not assigned to this subject and class arm';
 end if;
 if not exists(select 1 from public.class_subject_registrations r
   join public.class_subject_registration_items i
     on i.registration_id=r.id and i.school_id=r.school_id
   where r.school_id=v_actor.school_id and r.class_id=p_class_id
     and r.academic_session_id=p_academic_session_id and r.term_id=p_term_id
     and i.subject_id=p_subject_id) then
  raise exception 'This subject is not registered for the selected class arm and term';
 end if;

 insert into public.results(
   school_id,student_id,class_id,subject_id,academic_session_id,term_id,
   ca1,ca2,ca3,examination,entered_by,status
 )
 select v_actor.school_id,e.student_id,p_class_id,p_subject_id,
        p_academic_session_id,p_term_id,NULL,NULL,NULL,NULL,auth.uid(),'draft'
 from public.student_enrolments e
 where e.school_id=v_actor.school_id and e.class_id=p_class_id
   and e.academic_session_id=p_academic_session_id and e.archived_at is null
 on conflict do nothing;
 get diagnostics v_seeded = row_count;

 return public.save_result_assessment_stage_scores_smallint_impl(
   p_class_id,p_subject_id,p_academic_session_id,p_term_id,
   p_assessment_stage::smallint,p_entries
 );
end
$function$;

revoke all on function public.save_result_assessment_stage_scores(uuid,uuid,uuid,uuid,integer,jsonb) from public;
grant execute on function public.save_result_assessment_stage_scores(uuid,uuid,uuid,uuid,integer,jsonb) to authenticated,service_role;
notify pgrst, 'reload schema';
