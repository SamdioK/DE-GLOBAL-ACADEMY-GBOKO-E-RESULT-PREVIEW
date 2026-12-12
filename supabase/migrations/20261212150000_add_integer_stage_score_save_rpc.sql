-- PostgREST sends JavaScript numeric RPC arguments as PostgreSQL integer.
-- Keep the existing smallint implementation and expose an integer overload
-- so the Subject Teacher score-entry RPC resolves unambiguously.
create or replace function public.save_result_assessment_stage_scores(
  p_class_id uuid,
  p_subject_id uuid,
  p_academic_session_id uuid,
  p_term_id uuid,
  p_assessment_stage integer,
  p_entries jsonb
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

  return public.save_result_assessment_stage_scores(
    p_class_id,
    p_subject_id,
    p_academic_session_id,
    p_term_id,
    p_assessment_stage::smallint,
    p_entries
  );
end
$function$;

revoke all on function public.save_result_assessment_stage_scores(uuid, uuid, uuid, uuid, integer, jsonb) from public;
grant execute on function public.save_result_assessment_stage_scores(uuid, uuid, uuid, uuid, integer, jsonb) to authenticated, service_role;

comment on function public.save_result_assessment_stage_scores(uuid, uuid, uuid, uuid, integer, jsonb)
is 'Integer-argument PostgREST wrapper for the secured smallint assessment score-save function.';
