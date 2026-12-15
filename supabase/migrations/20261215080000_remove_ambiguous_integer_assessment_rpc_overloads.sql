-- Remove duplicate integer RPC overloads for assessment-stage score saving
-- and submission. PostgREST cannot resolve a JSON numeric argument when
-- both integer and smallint overloads share the same RPC name.
--
-- Keep the secured smallint implementations as the sole callable signatures.
-- This changes no result data and preserves the existing workflow validation.

drop function if exists public.save_result_assessment_stage_scores(uuid, uuid, uuid, uuid, integer, jsonb);
drop function if exists public.submit_result_assessment_stage(uuid, uuid, uuid, uuid, integer);

comment on function public.save_result_assessment_stage_scores(uuid, uuid, uuid, uuid, smallint, jsonb)
is 'Secured Subject Teacher assessment-stage score writer. Single smallint RPC signature avoids PostgREST overload ambiguity.';

comment on function public.submit_result_assessment_stage(uuid, uuid, uuid, uuid, smallint)
is 'Secured assessment-stage submission workflow. Single smallint RPC signature avoids PostgREST overload ambiguity.';

notify pgrst, 'reload schema';
