-- Migration 004: Credentials and Verification
-- EarlyEd Technologies

-- ============================================================
-- credential_types (seeded lookup table)
-- ============================================================

CREATE TABLE public.credential_types (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name            TEXT NOT NULL UNIQUE,
  category        TEXT NOT NULL,  -- 'identity', 'work_right', 'qualification', 'safety', 'check'
  description     TEXT,
  is_required     BOOLEAN NOT NULL DEFAULT FALSE,
  requires_expiry BOOLEAN NOT NULL DEFAULT FALSE,
  requires_issuer BOOLEAN NOT NULL DEFAULT FALSE,
  sort_order      SMALLINT NOT NULL DEFAULT 0,
  is_active       BOOLEAN NOT NULL DEFAULT TRUE,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Seed standard Australian childcare credential types
INSERT INTO public.credential_types (name, category, is_required, requires_expiry, requires_issuer) VALUES
  ('Working With Children Check', 'check', TRUE, TRUE, TRUE),
  ('National Police Check', 'check', TRUE, TRUE, FALSE),
  ('First Aid Certificate (HLTAID011)', 'safety', TRUE, TRUE, TRUE),
  ('CPR Certificate (HLTAID009)', 'safety', FALSE, TRUE, TRUE),
  ('Anaphylaxis Management', 'safety', FALSE, TRUE, TRUE),
  ('Asthma Management', 'safety', FALSE, TRUE, TRUE),
  ('Child Protection Training', 'qualification', FALSE, TRUE, FALSE),
  ('Certificate III in Early Childhood Education and Care', 'qualification', FALSE, FALSE, TRUE),
  ('Certificate IV in School Age Education and Care', 'qualification', FALSE, FALSE, TRUE),
  ('Diploma of Early Childhood Education and Care', 'qualification', FALSE, FALSE, TRUE),
  ('Bachelor of Early Childhood Education', 'qualification', FALSE, FALSE, TRUE),
  ('Teacher Registration', 'qualification', FALSE, TRUE, TRUE),
  ('Passport / Identity Document', 'identity', FALSE, TRUE, FALSE),
  ('Driver''s Licence', 'identity', FALSE, TRUE, FALSE),
  ('Work Right (Visa / Citizenship)', 'work_right', FALSE, TRUE, FALSE),
  ('Australian Business Number (ABN)', 'work_right', FALSE, FALSE, FALSE);

-- ============================================================
-- credentials
-- ============================================================

CREATE TABLE public.credentials (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  professional_id     UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  credential_type_id  UUID NOT NULL REFERENCES public.credential_types(id),
  status              credential_status NOT NULL DEFAULT 'draft',
  reference_number    TEXT,         -- e.g. WWCC number, certificate ID
  issued_by           TEXT,         -- issuing authority / institution
  issued_at           DATE,
  expiry_date         DATE,
  renewal_reminder_sent_at TIMESTAMPTZ,
  notes               TEXT,         -- private notes, visible only to professional and reviewers
  created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT credentials_unique_type_per_professional
    UNIQUE (professional_id, credential_type_id),

  CONSTRAINT credentials_expiry_valid
    CHECK (expiry_date IS NULL OR issued_at IS NULL OR expiry_date > issued_at)
);

CREATE TRIGGER set_credentials_updated_at
  BEFORE UPDATE ON public.credentials
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_credentials_professional ON public.credentials (professional_id);
CREATE INDEX idx_credentials_status ON public.credentials (status);
CREATE INDEX idx_credentials_expiry ON public.credentials (expiry_date)
  WHERE expiry_date IS NOT NULL AND status = 'approved';

-- Function: automatically check for expired credentials (called by cron)
CREATE OR REPLACE FUNCTION public.mark_expired_credentials()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  updated_count INTEGER;
BEGIN
  WITH updated AS (
    UPDATE public.credentials
    SET status = 'expired', updated_at = NOW()
    WHERE status = 'approved'
      AND expiry_date IS NOT NULL
      AND expiry_date < CURRENT_DATE
    RETURNING id
  )
  SELECT COUNT(*) INTO updated_count FROM updated;

  RETURN updated_count;
END;
$$;

-- ============================================================
-- credential_documents
-- ============================================================

CREATE TABLE public.credential_documents (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  credential_id   UUID NOT NULL REFERENCES public.credentials(id) ON DELETE CASCADE,
  storage_path    TEXT,             -- null if pending upload or after deletion
  storage_bucket  TEXT NOT NULL DEFAULT 'credential-documents',
  file_name       TEXT NOT NULL,
  file_size       INTEGER,          -- bytes
  mime_type       TEXT,
  version         SMALLINT NOT NULL DEFAULT 1,
  scan_status     scan_status NOT NULL DEFAULT 'pending',
  upload_status   TEXT NOT NULL DEFAULT 'pending'
                    CHECK (upload_status IN ('pending', 'uploaded', 'failed')),
  uploaded_at     TIMESTAMPTZ,
  deleted_at      TIMESTAMPTZ,
  deleted_by      UUID REFERENCES public.profiles(id),
  deletion_reason TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT credential_docs_file_name_not_empty CHECK (file_name <> ''),
  CONSTRAINT credential_docs_mime_type_valid
    CHECK (
      mime_type IS NULL OR
      mime_type IN ('application/pdf', 'image/jpeg', 'image/png', 'image/webp')
    ),
  CONSTRAINT credential_docs_file_size_limit
    CHECK (file_size IS NULL OR file_size <= 10485760)  -- 10MB
);

CREATE INDEX idx_credential_docs_credential ON public.credential_documents (credential_id);
CREATE INDEX idx_credential_docs_active ON public.credential_documents (credential_id)
  WHERE deleted_at IS NULL;

-- ============================================================
-- verification_reviews
-- ============================================================

CREATE TABLE public.verification_reviews (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  credential_id   UUID NOT NULL REFERENCES public.credentials(id) ON DELETE CASCADE,
  reviewer_id     UUID NOT NULL REFERENCES public.profiles(id),
  decision        TEXT NOT NULL CHECK (decision IN ('approved', 'rejected', 'requested_info')),
  reason          TEXT,
  reviewed_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  metadata        JSONB NOT NULL DEFAULT '{}'
);

CREATE INDEX idx_verification_reviews_credential ON public.verification_reviews (credential_id);
CREATE INDEX idx_verification_reviews_reviewer ON public.verification_reviews (reviewer_id);

-- Function: approve or reject a credential (called from Edge Function)
CREATE OR REPLACE FUNCTION public.review_credential(
  p_credential_id UUID,
  p_reviewer_id   UUID,
  p_decision      TEXT,
  p_reason        TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_old_status credential_status;
  v_new_status credential_status;
BEGIN
  -- Check reviewer has the right role
  IF NOT EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE user_id = p_reviewer_id
      AND role IN ('compliance_reviewer', 'platform_admin')
      AND revoked_at IS NULL
  ) THEN
    RETURN jsonb_build_object('success', false, 'error', 'UNAUTHORIZED');
  END IF;

  SELECT status INTO v_old_status FROM public.credentials WHERE id = p_credential_id;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'error', 'CREDENTIAL_NOT_FOUND');
  END IF;

  v_new_status := CASE p_decision
    WHEN 'approved'        THEN 'approved'::credential_status
    WHEN 'rejected'        THEN 'rejected'::credential_status
    WHEN 'requested_info'  THEN 'submitted'::credential_status
    ELSE NULL
  END;

  IF v_new_status IS NULL THEN
    RETURN jsonb_build_object('success', false, 'error', 'INVALID_DECISION');
  END IF;

  UPDATE public.credentials
  SET status = v_new_status, updated_at = NOW()
  WHERE id = p_credential_id;

  INSERT INTO public.verification_reviews (credential_id, reviewer_id, decision, reason)
  VALUES (p_credential_id, p_reviewer_id, p_decision, p_reason);

  INSERT INTO public.audit_logs (actor_id, action, resource_type, resource_id, metadata)
  VALUES (
    p_reviewer_id,
    'credential_reviewed',
    'credential',
    p_credential_id,
    jsonb_build_object(
      'decision', p_decision,
      'reason', p_reason,
      'old_status', v_old_status,
      'new_status', v_new_status
    )
  );

  RETURN jsonb_build_object(
    'success', true,
    'credential_id', p_credential_id,
    'decision', p_decision,
    'new_status', v_new_status
  );
END;
$$;
