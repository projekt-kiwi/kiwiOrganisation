-- Kurzbericht nach einem gehaltenen Workshop: Feedback der Schüler*innen und Notizen der Workshopleitung.
-- Ein JSON-Objekt pro Termin. Schreiben dürfen dieselben wie beim Termin (RLS auf sessions).
--
-- Felder (alle optional, Text):
--   inhalt         Was wurde gemacht?
--   gut            Was hat gut funktioniert?
--   aendern        Was beim nächsten Mal anders laufen soll
--   kinder         Wie die Kinder reagiert haben
--   lehrkraft      Rückmeldung der Lehrkraft
--   feedback_sent  true, wenn Foto der Feedbackscheibe und Zettel an die Projektleitung geschickt wurden

alter table public.sessions
  add column if not exists report jsonb
  check (report is null or jsonb_typeof(report) = 'object');

update public.sessions s
set report = jsonb_build_object(
      'lehrkraft', 'Durchwegs tolle Rückmeldungen von den Kindern und auch von den Eltern (Mail der Lehrerin, 11.06.2026).',
      'gut', 'Die Einzelworkshop-Evaluation (Feedbackscheibe und Feedbackzettel) wurde hier zum ersten Mal erprobt. Die Daumenkinos bleiben bis zum KIWi-Tag an der Schule.'
    ),
    updated_by = 'import'
from public.modules m
where m.id = s.module_id
  and m.name = 'KI-unterstützte Daumenkinos'
  and s.school_id = 'ms_pregarten'
  and s.report is null;
