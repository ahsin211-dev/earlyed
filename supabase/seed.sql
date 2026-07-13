-- EarlyEd Platform: Seed Data (Development/Testing)
-- Applied via supabase db reset

-- Credential types (Australian early childhood context)
INSERT INTO credential_types (code, name, description, requires_expiry, is_required, sort_order) VALUES
  ('WWCC', 'Working With Children Check', 'State working with children clearance', true, true, 1),
  ('FIRST_AID', 'First Aid Certificate', 'Current first aid qualification', true, true, 2),
  ('CHILDCARE_QUAL', 'Childcare Qualification', 'Certificate III or Diploma in Early Childhood', false, true, 3),
  ('ID_DOCUMENT', 'Identity Document', 'Government-issued photo ID', false, true, 4),
  ('WORK_RIGHTS', 'Work Rights Document', 'Visa or citizenship evidence', true, true, 5),
  ('POLICE_CHECK', 'National Police Check', 'Criminal history check', true, false, 6),
  ('TEACHER_REG', 'Teacher Registration', 'State teacher registration', true, false, 7);

-- Skills
INSERT INTO skills (name, category) VALUES
  ('Infant Care', 'Age Group'),
  ('Toddler Programs', 'Age Group'),
  ('Preschool Curriculum', 'Age Group'),
  ('Special Needs Support', 'Specialization'),
  ('Behaviour Management', 'Skills'),
  ('STEM Activities', 'Curriculum'),
  ('Music and Movement', 'Curriculum'),
  ('Outdoor Education', 'Curriculum');

-- Subscription plans (Stripe IDs to be updated per environment)
INSERT INTO subscription_plans (stripe_product_id, stripe_price_id_monthly, stripe_price_id_annual, name, description, features, sort_order) VALUES
  ('prod_starter_placeholder', 'price_starter_monthly', 'price_starter_annual', 'Starter', 'Small childcare centres', '{"max_locations": 1, "max_active_jobs": 5, "messaging": false, "advanced_search": false}'::jsonb, 1),
  ('prod_professional_placeholder', 'price_professional_monthly', 'price_professional_annual', 'Professional', 'Growing centres', '{"max_locations": 3, "max_active_jobs": -1, "messaging": true, "advanced_search": true}'::jsonb, 2),
  ('prod_enterprise_placeholder', 'price_enterprise_monthly', 'price_enterprise_annual', 'Enterprise', 'Groups and agencies', '{"max_locations": -1, "max_active_jobs": -1, "messaging": true, "advanced_search": true, "api_access": true}'::jsonb, 3);

-- Platform config defaults
INSERT INTO platform_config (key, value) VALUES
  ('password_min_length', '10'),
  ('booking_require_verification', 'true'),
  ('credential_expiry_warning_days', '[30, 14, 7, 1]'),
  ('deletion_grace_period_days', '30'),
  ('signed_url_ttl_seconds', '300');
