-- PostgREST sends JavaScript numeric assessment_stage arguments as integer.
-- Expose an integer overload and delegate to the secured smallint implementation.
create or replace function public.submit_result_assessment_stage(
  p_class_id uuid,
  p_subject_id uuid,
  p_academic_session_id uuid,
  p_term_id uuid,
  p_assessment_stage integer
)
returns jsonb
language plpgsql
security invoker
set search_path to 'public', 'pg_temp'
as $function$
begin
  if p_assessment_stage is null or p_assessment_stage < 1 or p_assessment_stage > 4 then
    raise exception 'Assessment stage must be 1 to 4';
  end if;
  return public.submit_result_assessment_stage(
    p_class_id, p_subject_id, p_academic_session_id, p_term_id,
    p_assessment_stage::smallint
  );
end
$function$;

revoke all on function public.submit_result_assessment_stage(uuid, uuid, uuid, uuid, integer) from public;
grant execute on function public.submit_result_assessment_stage(uuid, uuid, uuid, uuid, integer) to authenticated, service_role;

comment on function public.submit_result_assessment_stage(uuid, uuid, uuid, uuid, integer)
is 'Integer-argument PostgREST wrapper for the secured smallint assessment submission function.';
