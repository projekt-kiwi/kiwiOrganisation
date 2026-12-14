-- KIWi Partner-Portal: Partner melden ihre Workshop-Termine selbst.
-- Login per Magic Link. Nur E-Mail-Adressen aus partner_members können sich registrieren.
-- Jede*r sieht den Gesamtstand, bearbeiten darf man nur Termine der eigenen Organisation.
-- Admins (Projektleitung) dürfen alles.

-- Stammdaten ---------------------------------------------------------------

create table public.partners (
  id   text primary key,              -- z.B. 'fhooe', 'risc'
  name text not null unique
);

create table public.partner_members (
  email      text primary key check (email = lower(email)),
  partner_id text not null references public.partners(id),
  is_admin   boolean not null default false
);

create table public.schools (
  id    text primary key,             -- z.B. 'ms_pregarten'
  name  text not null unique,
  level text not null                 -- 'Volksschule', 'Sek I', 'Sek I und II', 'Sek II'
);

create table public.modules (
  id                text primary key, -- z.B. 'datadive'
  name              text not null unique,
  partner_id        text not null references public.partners(id),
  level             text not null check (level in ('VS', 'Sek I', 'Sek II')),
  sessions_planned  int  not null check (sessions_planned > 0),  -- Termine pro Klasse laut Planung
  hours_per_session numeric(4,1)
);

-- Plan: welches Modul an welcher Schule, mit wie vielen Klassen
create table public.module_schools (
  module_id      text not null references public.modules(id),
  school_id      text not null references public.schools(id),
  classes_planned int not null default 1,
  primary key (module_id, school_id)
);

-- Termine: ein Eintrag pro Termin an einer Schule
create table public.sessions (
  id           uuid primary key default gen_random_uuid(),
  module_id    text not null references public.modules(id),
  school_id    text references public.schools(id),          -- null, wenn noch unbekannt
  session_no   int check (session_no > 0),                  -- 1., 2., 3. Termin
  date         date,                                         -- null, wenn noch offen
  classes      int check (classes >= 0),
  students     int check (students >= 0),
  status       text not null default 'geplant'
               check (status in ('geplant', 'durchgefuehrt', 'abgesagt')),
  notes        text,
  updated_by   text default lower(auth.jwt() ->> 'email'),
  updated_at   timestamptz not null default now()
);

create index sessions_module_idx on public.sessions (module_id);
create index sessions_school_idx on public.sessions (school_id);

-- Hilfsfunktionen -----------------------------------------------------------

create function public.my_partner_id() returns text
language sql stable security definer set search_path = '' as $$
  select partner_id from public.partner_members
  where email = lower(auth.jwt() ->> 'email')
$$;

create function public.is_kiwi_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce(
    (select is_admin from public.partner_members where email = lower(auth.jwt() ->> 'email')),
    false)
$$;

create function public.can_edit_module(p_module_id text) returns boolean
language sql stable security definer set search_path = '' as $$
  select public.is_kiwi_admin()
      or exists (select 1 from public.modules m
                 where m.id = p_module_id and m.partner_id = public.my_partner_id())
$$;

revoke execute on function public.my_partner_id(), public.is_kiwi_admin(), public.can_edit_module(text) from anon, public;
grant execute on function public.my_partner_id(), public.is_kiwi_admin(), public.can_edit_module(text) to authenticated;

-- updated_at / updated_by pflegen
create function public.touch_session() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  new.updated_by := lower(auth.jwt() ->> 'email');
  return new;
end $$;

create trigger sessions_touch before update on public.sessions
  for each row execute function public.touch_session();

-- Nur freigeschaltete Adressen dürfen ein Konto anlegen
create function public.enforce_partner_signup() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.partner_members where email = lower(new.email)) then
    raise exception 'Diese E-Mail-Adresse ist für das KIWi-Partnerportal nicht freigeschaltet.';
  end if;
  return new;
end $$;

create trigger kiwi_enforce_partner_signup before insert on auth.users
  for each row execute function public.enforce_partner_signup();

-- Row Level Security ----------------------------------------------------------

alter table public.partners        enable row level security;
alter table public.partner_members enable row level security;
alter table public.schools         enable row level security;
alter table public.modules         enable row level security;
alter table public.module_schools  enable row level security;
alter table public.sessions        enable row level security;

-- Lesen: alle freigeschalteten Partner
create policy "members read partners" on public.partners
  for select to authenticated using (public.my_partner_id() is not null);
create policy "members read schools" on public.schools
  for select to authenticated using (public.my_partner_id() is not null);
create policy "members read modules" on public.modules
  for select to authenticated using (public.my_partner_id() is not null);
create policy "members read plan" on public.module_schools
  for select to authenticated using (public.my_partner_id() is not null);
create policy "members read sessions" on public.sessions
  for select to authenticated using (public.my_partner_id() is not null);

-- Mitglieder: eigene Zeile, Admins alles
create policy "read own membership" on public.partner_members
  for select to authenticated
  using (email = lower(auth.jwt() ->> 'email') or public.is_kiwi_admin());
create policy "admins manage members" on public.partner_members
  for all to authenticated
  using (public.is_kiwi_admin()) with check (public.is_kiwi_admin());

-- Termine schreiben: eigene Module oder Admin
create policy "edit own sessions: insert" on public.sessions
  for insert to authenticated with check (public.can_edit_module(module_id));
create policy "edit own sessions: update" on public.sessions
  for update to authenticated
  using (public.can_edit_module(module_id)) with check (public.can_edit_module(module_id));
create policy "edit own sessions: delete" on public.sessions
  for delete to authenticated using (public.can_edit_module(module_id));

-- Plan pflegen: nur Admins
create policy "admins manage plan" on public.module_schools
  for all to authenticated using (public.is_kiwi_admin()) with check (public.is_kiwi_admin());
create policy "admins manage modules" on public.modules
  for all to authenticated using (public.is_kiwi_admin()) with check (public.is_kiwi_admin());
create policy "admins manage schools" on public.schools
  for all to authenticated using (public.is_kiwi_admin()) with check (public.is_kiwi_admin());
