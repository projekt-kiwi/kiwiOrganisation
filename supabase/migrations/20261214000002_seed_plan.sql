-- Stammdaten und Stand bis zum FFG-Zwischenbericht (eingereicht 16.10.2026).
-- Plan: dokumente/Sonstiges/KIWi_Workshop_Uebersicht_Filled.xlsx (Juni 2025).
-- Termine: Zwischenbericht 2.3 und Partner-Mails vom 14./15.10.2026. Siehe wiki/Module.md.

insert into public.partners (id, name) values
  ('fhooe',        'FH OÖ'),
  ('risc',         'RISC Software'),
  ('scch',         'SCCH'),
  ('bluesource',   'bluesource'),
  ('porsche',      'Porsche Informatik'),
  ('rise2reality', 'Rise2Reality'),
  ('stiwa',        'STIWA');

insert into public.schools (id, name, level) values
  ('vs_hagenberg',    'VS Hagenberg',            'Volksschule'),
  ('vs_pregarten',    'VS Pregarten',            'Volksschule'),
  ('vs_wartberg',     'VS Wartberg ob der Aist', 'Volksschule'),
  ('ms_pregarten',    'MS Pregarten',            'Sek I'),
  ('bgbrg_freistadt', 'BG/BRG Freistadt',        'Sek I und II'),
  ('petrinum',        'Petrinum',                'Sek I und II'),
  ('abz_hagenberg',   'ABZ Hagenberg',           'Sek II'),
  ('borg_hagenberg',  'BORG Hagenberg',          'Sek II');

insert into public.modules (id, name, partner_id, level, sessions_planned, hours_per_session) values
  ('maerchenwerkstatt',   'KI-Geschichten- und Märchenwerkstatt',             'risc',         'VS',     3, 2),
  ('detektive',           'Detektiv*innen der Künstlichen Intelligenz',       'fhooe',        'VS',     2, 2),
  ('ki_oder_ich',         'Die KI oder ich – Wer hat Recht?',                 'porsche',      'VS',     2, 2),
  ('entdecke_potential',  'Entdecke das Potential von KI',                    'scch',         'Sek I',  3, 3),
  ('baumblaetter',        'KI-Baumblätterkenner',                             'risc',         'Sek I',  2, 2),
  ('wie_ki_dich_sieht',   'Wie KI dich sieht: Personalisierung im Internet',  'fhooe',        'Sek I',  2, 2),
  ('daumenkino',          'KI-unterstützte Daumenkinos',                      'fhooe',        'Sek I',  3, 2),
  ('echt_oder_nicht',     'Was kann KI – echt oder nicht?',                   'rise2reality', 'Sek I',  1, 3),
  ('datadive',            'DataDive – KI durchblicken',                       'bluesource',   'Sek II', 1, 4),
  ('forschung_steckt_an', 'Forschung steckt an',                              'fhooe',        'Sek II', 1, 3),
  ('think_twice',         'Think Twice: Ethik, Deepfake und Bias in der KI',  'fhooe',        'Sek II', 3, 3),
  ('makerspace',          'KI im Makerspace',                                 'stiwa',        'Sek II', 1, 3);

-- Plan: Volksschulen (Klassen: Hagenberg 2, Pregarten 3, Wartberg 3)
insert into public.module_schools (module_id, school_id, classes_planned)
select m, s, c from (values ('maerchenwerkstatt'), ('detektive'), ('ki_oder_ich')) as mm(m)
cross join (values ('vs_hagenberg', 2), ('vs_pregarten', 3), ('vs_wartberg', 3)) as ss(s, c);

-- Plan: Sek I, je 1 Klasse
insert into public.module_schools (module_id, school_id, classes_planned)
select m, s, 1 from (values ('entdecke_potential'), ('baumblaetter'), ('wie_ki_dich_sieht'), ('daumenkino'), ('echt_oder_nicht')) as mm(m)
cross join (values ('ms_pregarten'), ('bgbrg_freistadt'), ('petrinum')) as ss(s);

-- Plan: Sek II, je 1 Klasse
insert into public.module_schools (module_id, school_id, classes_planned)
select m, s, 1 from (values ('datadive'), ('forschung_steckt_an'), ('think_twice'), ('makerspace')) as mm(m)
cross join (values ('abz_hagenberg'), ('borg_hagenberg'), ('bgbrg_freistadt')) as ss(s);

-- Termine Lernjahr 1 (durchgeführt)
insert into public.sessions (module_id, school_id, session_no, date, classes, students, status, notes, updated_by) values
  ('datadive',     'bgbrg_freistadt', 1, '2026-02-12', 1, 22, 'durchgefuehrt', '1. Klasse, plus 2 Lehrkräfte; geplant waren 25', 'import'),
  ('datadive',     'abz_hagenberg',   1, '2026-02-25', 1, 27, 'durchgefuehrt', '1. Klasse Landwirtschaft/Hauswirtschaft, 22–31 je nach Anwesenheit', 'import'),
  ('datadive',     'borg_hagenberg',  1, '2026-04-29', 1, 12, 'durchgefuehrt', '7. Klasse; geplant waren 15', 'import'),
  ('baumblaetter', 'bgbrg_freistadt', 1, '2026-05-07', 1, 21, 'durchgefuehrt', null, 'import'),
  ('baumblaetter', 'bgbrg_freistadt', 2, '2026-05-19', 1, 21, 'durchgefuehrt', null, 'import'),
  ('baumblaetter', 'petrinum',        1, '2026-05-08', 1, null, 'durchgefuehrt', 'Teilnehmerzahl nicht erhoben', 'import'),
  ('baumblaetter', 'petrinum',        2, '2026-05-22', 1, null, 'durchgefuehrt', 'Teilnehmerzahl nicht erhoben', 'import'),
  ('baumblaetter', 'ms_pregarten',    1, '2026-05-22', 1, 25, 'durchgefuehrt', null, 'import'),
  ('baumblaetter', 'ms_pregarten',    2, '2026-06-12', 1, 25, 'durchgefuehrt', null, 'import'),
  ('daumenkino',   'ms_pregarten',    null, null,      1, 25, 'durchgefuehrt', '2. Klasse; Einzelworkshop-Evaluation erprobt; Datum fehlt', 'import'),
  ('daumenkino',   'bgbrg_freistadt', null, null,      1, 21, 'durchgefuehrt', '3. Klasse; Datum fehlt', 'import'),
  ('ki_oder_ich',  'vs_wartberg',     1, '2026-05-12', 3, null, 'durchgefuehrt', 'Teilnehmerzahl nicht erhoben', 'import'),
  ('ki_oder_ich',  'vs_hagenberg',    1, '2026-05-19', 2, null, 'durchgefuehrt', 'Teilnehmerzahl nicht erhoben', 'import'),
  ('ki_oder_ich',  'vs_pregarten',    1, '2026-06-02', 3, null, 'durchgefuehrt', 'Teilnehmerzahl nicht erhoben', 'import'),
  ('entdecke_potential', null,        1, null,         2, 40, 'durchgefuehrt', 'Laut SCCH ein Termin mit zwei Klassen, ca. 40 SuS. Schule und Datum bitte nachtragen.', 'import');

-- Termine Lernjahr 2 (geplant)
insert into public.sessions (module_id, school_id, session_no, date, classes, status, notes, updated_by) values
  ('ki_oder_ich',         'vs_wartberg',   2, '2027-01-19', 3, 'geplant', 'Teachable Machine (Audio)', 'import'),
  ('ki_oder_ich',         'vs_hagenberg',  2, '2027-01-26', 2, 'geplant', 'Teachable Machine (Audio)', 'import'),
  ('ki_oder_ich',         'vs_pregarten',  2, '2027-02-02', 3, 'geplant', 'Teachable Machine (Audio)', 'import'),
  ('maerchenwerkstatt',   'vs_hagenberg',  1, '2026-10-13', 2, 'geplant', 'Start laut Zwischenbericht; Durchführung bitte bestätigen', 'import'),
  ('forschung_steckt_an', 'abz_hagenberg', 1, null,         1, 'geplant', 'Zeitfenster 01.09.–31.10.2026; stattgefunden?', 'import');
