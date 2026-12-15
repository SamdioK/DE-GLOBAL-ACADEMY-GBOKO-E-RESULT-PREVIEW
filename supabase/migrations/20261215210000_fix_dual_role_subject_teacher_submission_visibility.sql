-- Fix visibility of assessment submissions for profiles whose primary role is
-- Form Master but which also have an active Subject Teacher role.
-- Such users must see their own/assigned subject submissions as well as any
-- submissions routed to them as Form Master. Previously the Form Master-only
-- filter hid approved CA rows from the subject-teacher submission selector.

CREATE OR REPLACE FUNCTION public.list_result_assessment_submissions(
  p_class_id uuid DEFAULT NULL::uuid,
  p_academic_session_id uuid DEFAULT NULL::uuid,
  p_term_id uuid DEFAULT NULL::uuid,
  p_stage smallint DEFAULT NULL::smallint
)
RETURNS SETOF public.result_assessment_submissions
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_actor public.profiles%rowtype;
  v_has_subject_teacher boolean := false;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT * INTO v_actor
  FROM public.profiles
  WHERE id = auth.uid() AND is_active = true;

  IF NOT FOUND OR v_actor.school_id IS NULL THEN
    RAISE EXCEPTION 'Active school profile required';
  END IF;

  IF v_actor.role NOT IN ('subject_teacher','teacher','form_master','formmaster','administrator','sub_administrator','principal') THEN
    RAISE EXCEPTION 'Not authorised';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.profile_roles pr
    WHERE pr.profile_id = auth.uid()
      AND pr.role = 'subject_teacher'
      AND pr.is_active = true
  ) INTO v_has_subject_teacher;

  RETURN QUERY
  SELECT s.*
  FROM public.result_assessment_submissions s
  WHERE s.school_id = v_actor.school_id
    AND (p_class_id IS NULL OR s.class_id = p_class_id)
    AND (p_academic_session_id IS NULL OR s.academic_session_id = p_academic_session_id)
    AND (p_term_id IS NULL OR s.term_id = p_term_id)
    AND (p_stage IS NULL OR s.assessment_stage = p_stage)
    AND (
      (v_actor.role IN ('form_master','formmaster') AND s.form_master_id = auth.uid())
      OR
      (
        (v_actor.role IN ('subject_teacher','teacher') OR v_has_subject_teacher)
        AND (
          s.submitted_by = auth.uid()
          OR EXISTS (
            SELECT 1
            FROM public.teacher_assignments a
            WHERE a.school_id = v_actor.school_id
              AND a.teacher_id = auth.uid()
              AND a.class_id = s.class_id
              AND a.subject_id = s.subject_id
              AND a.academic_session_id = s.academic_session_id
              AND a.term_id = s.term_id
              AND a.is_active = true
          )
        )
      )
      OR
      (
        v_actor.role NOT IN ('form_master','formmaster','subject_teacher','teacher')
        AND NOT v_has_subject_teacher
      )
    )
  ORDER BY s.created_at DESC;
END
$function$;
