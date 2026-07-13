-- Secure Document Access Proof of Concept
-- Migration: 20260713000003

-- Document access audit helper
CREATE OR REPLACE FUNCTION public.log_document_access(
  p_document_id UUID,
  p_action TEXT,
  p_actor_id UUID DEFAULT auth.uid(),
  p_metadata JSONB DEFAULT '{}'::JSONB
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.audit_logs (actor_id, action, resource_type, resource_id, metadata)
  VALUES (
    p_actor_id,
    p_action,
    'credential_documents',
    p_document_id,
    p_metadata
  );
END;
$$;

-- Check if user can access credential document
CREATE OR REPLACE FUNCTION auth_ext.can_access_credential_document(p_document_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth_ext
AS $$
DECLARE
  v_credential_id UUID;
  v_professional_user_id UUID;
  v_credential_status public.credential_status_enum;
BEGIN
  IF auth.uid() IS NULL THEN
    RETURN FALSE;
  END IF;

  IF NOT auth_ext.is_active_user() THEN
    RETURN FALSE;
  END IF;

  SELECT cd.credential_id, pp.user_id, c.status
  INTO v_credential_id, v_professional_user_id, v_credential_status
  FROM public.credential_documents cd
  JOIN public.credentials c ON c.id = cd.credential_id
  JOIN public.professional_profiles pp ON pp.id = c.professional_id
  WHERE cd.id = p_document_id;

  IF NOT FOUND THEN
    RETURN FALSE;
  END IF;

  -- Owner can access own documents
  IF v_professional_user_id = auth.uid() THEN
    RETURN TRUE;
  END IF;

  -- Compliance reviewer can access submitted+ documents
  IF auth_ext.has_platform_role('compliance_reviewer')
     AND v_credential_status IN ('submitted', 'under_review', 'approved', 'rejected', 'expired', 'renewal_required') THEN
    RETURN TRUE;
  END IF;

  -- Platform admin with credential oversight
  IF auth_ext.has_platform_capability('credential_oversight') THEN
    RETURN TRUE;
  END IF;

  RETURN FALSE;
END;
$$;

-- RLS on credential_documents
ALTER TABLE public.credential_documents ENABLE ROW LEVEL SECURITY;

CREATE POLICY credential_documents_select ON public.credential_documents
  FOR SELECT TO authenticated
  USING (auth_ext.can_access_credential_document(id));

CREATE POLICY credential_documents_insert ON public.credential_documents
  FOR INSERT TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.credentials c
      JOIN public.professional_profiles pp ON pp.id = c.professional_id
      WHERE c.id = credential_id
        AND pp.user_id = auth.uid()
        AND auth_ext.is_active_user()
    )
  );

-- No UPDATE/DELETE for clients - via Edge Function with audit
CREATE POLICY credential_documents_no_update ON public.credential_documents
  FOR UPDATE TO authenticated
  USING (FALSE);

CREATE POLICY credential_documents_no_delete ON public.credential_documents
  FOR DELETE TO authenticated
  USING (FALSE);

-- Credentials RLS (foundation)
ALTER TABLE public.credentials ENABLE ROW LEVEL SECURITY;

CREATE POLICY credentials_owner_all ON public.credentials
  FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.professional_profiles pp
      WHERE pp.id = professional_id AND pp.user_id = auth.uid()
    )
    AND auth_ext.is_active_user()
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.professional_profiles pp
      WHERE pp.id = professional_id AND pp.user_id = auth.uid()
    )
    AND auth_ext.is_active_user()
  );

CREATE POLICY credentials_reviewer_read ON public.credentials
  FOR SELECT TO authenticated
  USING (
    auth_ext.has_platform_role('compliance_reviewer')
    AND status IN ('submitted', 'under_review', 'approved', 'rejected', 'expired', 'renewal_required')
    AND auth_ext.is_active_user()
  );

COMMENT ON FUNCTION auth_ext.can_access_credential_document IS
  'PoC: Least-privilege document access - owner and reviewers only';
