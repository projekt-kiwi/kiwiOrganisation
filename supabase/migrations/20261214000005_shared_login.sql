-- Gemeinsamer Login für alle Partner (Benutzername "kiwi" = kiwi@projekt-kiwi.at, Passwort setzt die Projektleitung
-- im Supabase-Dashboard). Der Account darf alles bearbeiten; welche Module jemand bearbeitet, wählt man im Portal
-- über die eigene Organisation. "Geändert von" ist der Name dieser Organisation.

insert into public.partner_members (email, partner_id, is_admin)
values ('kiwi@projekt-kiwi.at', 'fhooe', true)
on conflict (email) do update set is_admin = true;

-- Einzel-Logins per Mail-Link werden nicht mehr gebraucht
delete from public.partner_members
where email <> 'kiwi@projekt-kiwi.at' and not is_admin;  -- Admin-Zugänge der Projektleitung bleiben

-- updated_by kommt jetzt vom Portal (gewählte Organisation); nur wenn leer, die Login-Adresse
create or replace function private.touch_session() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  new.updated_by := coalesce(nullif(trim(new.updated_by), ''), lower(auth.jwt() ->> 'email'));
  return new;
end $$;
