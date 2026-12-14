-- Neue Supabase-Projekte vergeben keine Tabellenrechte an die API-Rollen mehr automatisch.
-- Nur angemeldete Nutzer bekommen Rechte; was sie davon wirklich dürfen, regelt RLS.
-- anon (nicht angemeldet) bekommt bewusst nichts.

grant select on public.partners, public.schools, public.modules, public.module_schools,
                public.sessions, public.partner_members to authenticated;
grant insert, update, delete on public.sessions to authenticated;
-- nur für Admins wirksam (Policies "admins manage ...")
grant insert, update, delete on public.partner_members, public.modules, public.schools,
                                public.module_schools to authenticated;
