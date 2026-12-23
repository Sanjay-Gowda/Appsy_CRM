create or replace function public.set_lead_defaults()
returns trigger language plpgsql security definer set search_path = public as $$
declare me public.profiles;
begin
  select * into me from public.profiles where id = auth.uid();
  new.company_id := coalesce(new.company_id, me.company_id);
  if me.role = 'executive' then new.assigned_agent_id := me.id; end if;
  new.team_id := coalesce(new.team_id,
    (select team_id from public.profiles where id = new.assigned_agent_id),
    me.team_id);
  return new;
end $$;

create trigger leads_set_defaults before insert on public.leads
for each row execute function public.set_lead_defaults();
