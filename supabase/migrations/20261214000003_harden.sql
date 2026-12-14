-- Hilfsfunktionen aus dem API-Schema nehmen (Supabase Security Advisor 0028/0029):
-- In public wären sie über /rest/v1/rpc/ von außen aufrufbar. Policies und Trigger
-- verweisen per OID auf die Funktionen und laufen nach dem Verschieben unverändert weiter.

create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

alter function public.my_partner_id()          set schema private;
alter function public.is_kiwi_admin()          set schema private;
alter function public.can_edit_module(text)    set schema private;
alter function public.enforce_partner_signup() set schema private;
alter function public.touch_session()          set schema private;

-- Funktionsrumpf verweist mit leerem search_path auf die Funktionen, deshalb neu schreiben
create or replace function private.can_edit_module(p_module_id text) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.is_kiwi_admin()
      or exists (select 1 from public.modules m
                 where m.id = p_module_id and m.partner_id = private.my_partner_id())
$$;

revoke execute on all functions in schema private from public, anon, authenticated;
grant execute on function private.my_partner_id(), private.is_kiwi_admin(), private.can_edit_module(text) to authenticated;

-- auth.jwt() nur einmal pro Abfrage auswerten (Advisor 0003)
drop policy "read own membership" on public.partner_members;
create policy "read own membership" on public.partner_members
  for select to authenticated
  using (email = lower((select auth.jwt()) ->> 'email') or (select private.is_kiwi_admin()));

-- Indizes für Fremdschlüssel (Advisor 0001)
create index if not exists module_schools_school_idx on public.module_schools (school_id);
create index if not exists modules_partner_idx       on public.modules (partner_id);
create index if not exists partner_members_partner_idx on public.partner_members (partner_id);
