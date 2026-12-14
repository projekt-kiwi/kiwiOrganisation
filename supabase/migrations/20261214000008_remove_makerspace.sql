-- „KI im Makerspace“ (STIWA) entfällt ganz (Entscheidung Projektleitung, 14.12.2026).
-- STIWA hatte nur dieses Modul und keinen Zugang, daher fällt auch der Partner weg.

delete from public.sessions where module_id = 'makerspace';
delete from public.module_schools where module_id = 'makerspace';
delete from public.modules where id = 'makerspace';
delete from public.partners p
where p.id = 'stiwa'
  and not exists (select 1 from public.modules m where m.partner_id = p.id)
  and not exists (select 1 from public.partner_members pm where pm.partner_id = p.id);
