-- Reference data seed. Safe to run repeatedly (idempotent on code).

insert into credential_types (code, name, category, requires_expiry) values
  ('identity',        'Identity Document',                'identity',   false),
  ('work_right',      'Work Rights / Visa',               'eligibility', true),
  ('wwcc',            'Working With Children Check',       'background',  true),
  ('police_check',    'National Police / Background Check','background',  true),
  ('first_aid',       'First Aid Certificate',            'qualification', true),
  ('cpr',             'CPR Certificate',                  'qualification', true),
  ('anaphylaxis',     'Anaphylaxis Training',             'qualification', true),
  ('asthma',          'Asthma Management Training',       'qualification', true),
  ('cert3_ece',       'Certificate III in Early Childhood Education & Care', 'qualification', false),
  ('diploma_ece',     'Diploma of Early Childhood Education & Care',         'qualification', false),
  ('bachelor_ece',    'Bachelor of Early Childhood Education',               'qualification', false),
  ('teacher_reg',     'Teacher Registration / Accreditation','licence',    true),
  ('reference',       'Professional Reference',           'reference',  false)
on conflict (code) do nothing;
