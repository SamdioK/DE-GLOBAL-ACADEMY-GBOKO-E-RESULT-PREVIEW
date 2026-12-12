-- Allow the Form Master review batch to forward Examination submissions.
-- CA1-CA3 may be reviewed together; Examination must be reviewed separately.
create or replace function public.review_result_assessment_submissions(
  p_submission_ids uuid[],
  p_decision text,
  p_comment text default null
)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_actor public.profiles%rowtype;
  v_first public.result_assessment_submissions%rowtype;
  v_item record;
  v_result jsonb;
  v_results jsonb := '[]'::jsonb;
  v_count integer := 0;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  select * into v_actor
  from public.profiles
  where id = auth.uid() and is_active = true
  for share;

  if not found or v_actor.school_id is null then
    raise exception 'Active school profile required';
  end if;

  if p_decision not in ('approve', 'return') then
    raise exception 'Decision must be approve or return';
  end if;

  if p_submission_ids is null or cardinality(p_submission_ids) = 0 then
    raise exception 'Select at least one assessment submission';
  end if;

  if exists (
    select 1
    from public.result_assessment_submissions s
    where s.id = any(p_submission_ids)
      and (s.school_id <> v_actor.school_id or s.assessment_stage not between 1 and 4)
  ) then
    raise exception 'Review may include only assessment submissions from your school';
  end if;

  -- Never mix Examination with CA1-CA3 in one review batch.
  if exists (
    select 1 from public.result_assessment_submissions s
    where s.id = any(p_submission_ids) and s.school_id = v_actor.school_id
      and s.assessment_stage = 4
  ) and exists (
    select 1 from public.result_assessment_submissions s
    where s.id = any(p_submission_ids) and s.school_id = v_actor.school_id
      and s.assessment_stage between 1 and 3
  ) then
    raise exception 'Review CA1-CA3 and Examination in separate approval channels';
  end if;

  select * into v_first
  from public.result_assessment_submissions
  where id = any(p_submission_ids) and school_id = v_actor.school_id
  order by assessment_stage
  limit 1;

  if not found then
    raise exception 'No matching submissions were found';
  end if;

  if exists (
    select 1
    from public.result_assessment_submissions s
    where s.id = any(p_submission_ids)
      and (s.class_id <> v_first.class_id
        or s.subject_id <> v_first.subject_id
        or s.academic_session_id <> v_first.academic_session_id
        or s.term_id <> v_first.term_id)
  ) then
    raise exception 'Bulk review must contain one class, subject, session and term';
  end if;

  -- The single-submission function enforces the actor's role, assignment,
  -- current workflow status, approval order and audit trail for every item.
  for v_item in
    select s.id, s.assessment_stage
    from public.result_assessment_submissions s
    where s.id = any(p_submission_ids)
      and s.school_id = v_actor.school_id
    order by s.assessment_stage
  loop
    v_result := public.review_result_assessment_submission(
      v_item.id, p_decision, p_comment
    );
    v_results := v_results || jsonb_build_array(v_result);
    v_count := v_count + 1;
  end loop;

  return jsonb_build_object(
    'success', true,
    'reviewed_count', v_count,
    'results', v_results
  );
end
$function$;

comment on function public.review_result_assessment_submissions(uuid[], text, text)
is 'Reviews one class/subject/session/term batch. CA1-CA3 may be grouped; Examination is a separate batch.';
