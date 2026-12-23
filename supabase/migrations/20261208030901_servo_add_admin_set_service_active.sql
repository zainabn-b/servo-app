BEGIN;

CREATE OR REPLACE FUNCTION public.admin_set_service_active(p_service_id uuid, p_is_active boolean)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_before jsonb;
BEGIN
  IF NOT private.is_admin() THEN
    RAISE EXCEPTION 'Active admin required' USING ERRCODE = '42501';
  END IF;
  SELECT jsonb_build_object('is_active', is_active) INTO v_before
    FROM public.services WHERE id = p_service_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Service not found' USING ERRCODE = 'P0002'; END IF;
  UPDATE public.services SET is_active = p_is_active WHERE id = p_service_id;
  PERFORM private.write_admin_audit('other_admin_action', 'services', p_service_id,
    v_before, jsonb_build_object('is_active', p_is_active), jsonb_build_object('action', 'service_visibility'));
END;
$$;

REVOKE ALL ON FUNCTION public.admin_set_service_active(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_service_active(uuid, boolean) TO authenticated;

COMMIT;
