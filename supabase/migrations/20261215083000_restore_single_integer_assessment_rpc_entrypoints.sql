-- Expose exactly one integer-argument RPC signature for PostgREST.
-- Keep the original secured smallint implementations under internal names.
alter function public.save_result_assessment_stage_scores(uuid,uuid,uuid,uuid,smallint,jsonb) rename to save_result_assessment_stage_scores_smallint_impl;
alter function public.submit_result_assessment_stage(uuid,uuid,uuid,uuid,smallint) rename to submit_result_assessment_stage_smallint_impl;

create function public.save_result_assessment_stage_scores(
 p_class_id uuid,p_subject_id uuid,p_academic_session_id uuid,p_term_id uuid,
 p_assessment_stage integer,p_entries jsonb
) returns jsonb
language plpgsql security definer
set search_path to 'public','pg_temp'
as $function$
begin
 if p_assessment_stage is null or p_assessment_stage not between 1 and 4 then
  raise exception 'Assessment stage must be 1 to 4';
 end if;
 return public.save_result_assessment_stage_scores_smallint_impl(
  p_class_id,p_subject_id,p_academic_session_id,p_term_id,p_assessment_stage::smallint,p_entries
 );
end
$function$;

create function public.submit_result_assessment_stage(
 p_class_id uuid,p_subject_id uuid,p_academic_session_id uuid,p_term_id uuid,
 p_assessment_stage integer
) returns jsonb
language plpgsql security definer
set search_path to 'public','pg_temp'
as $function$
begin
 if p_assessment_stage is null or p_assessment_stage not between 1 and 4 then
  raise exception 'Assessment stage must be 1 to 4';
 end if;
 return public.submit_result_assessment_stage_smallint_impl(
  p_class_id,p_subject_id,p_academic_session_id,p_term_id,p_assessment_stage::smallint
 );
end
$function$;

revoke all on function public.save_result_assessment_stage_scores(uuid,uuid,uuid,uuid,integer,jsonb) from public;
revoke all on function public.submit_result_assessment_stage(uuid,uuid,uuid,uuid,integer) from public;
grant execute on function public.save_result_assessment_stage_scores(uuid,uuid,uuid,uuid,integer,jsonb) to authenticated,service_role;
grant execute on function public.submit_result_assessment_stage(uuid,uuid,uuid,uuid,integer) to authenticated,service_role;
notify pgrst, 'reload schema';
