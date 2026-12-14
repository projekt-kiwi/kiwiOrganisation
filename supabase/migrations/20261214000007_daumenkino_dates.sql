-- Daumenkino-Termine Lernjahr 1 nachgetragen.
-- Quelle Daten: Mail der Workshopleitung (2 Schulen × 2 Termine à 3 EH).
-- Quelle Klassen und Schüler*innen: Zwischenbericht (MS Pregarten 2. Klasse, 25 SuS; BG/BRG Freistadt 3. Klasse, 21 SuS).
-- Die bestehende Pregarten-Zeile (mit Kurzbericht) wird Termin 2, weil Evaluation und Rückmeldung der Lehrerin nach dem letzten Termin kamen.

update public.sessions
set session_no = 2,
    date = '2026-05-15',
    notes = '2. Klasse; Einzelworkshop-Evaluation erprobt; 7:50–10:40',
    updated_by = 'import'
where module_id = 'daumenkino' and school_id = 'ms_pregarten' and date is null;

insert into public.sessions (module_id, school_id, session_no, date, classes, students, status, notes, updated_by)
select v.module_id, v.school_id, v.session_no, v.date::date, 1, v.students, 'durchgefuehrt', v.notes, 'import'
from (values
  ('daumenkino', 'ms_pregarten',    1, '2026-04-24', 25, '2. Klasse; 7:50–10:40'),
  ('daumenkino', 'bgbrg_freistadt', 1, '2026-04-13', 21, '3. Klasse; 11:00–13:35'),
  ('daumenkino', 'bgbrg_freistadt', 2, '2026-05-21', 21, '3. Klasse; 9:50–12:40')
) as v(module_id, school_id, session_no, date, students, notes)
where not exists (
  select 1 from public.sessions s
  where s.module_id = v.module_id and s.school_id = v.school_id and s.date = v.date::date
);
