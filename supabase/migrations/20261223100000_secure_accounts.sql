drop trigger if exists on_auth_user_created on auth.users;

alter policy profiles_owner_manage on public.profiles
  using (public.is_owner() and public.same_company(company_id))
  with check (public.is_owner() and public.same_company(company_id));

alter policy leads_update on public.leads
  using (public.same_company(company_id) and (public.is_owner()
    or (public.is_manager() and team_id = (select team_id from public.current_profile()))
    or assigned_agent_id = auth.uid()))
  with check (public.same_company(company_id) and (public.is_owner()
    or (public.is_manager() and team_id = (select team_id from public.current_profile()))
    or assigned_agent_id = auth.uid()));

alter policy leads_delete on public.leads
  using (public.same_company(company_id) and (public.is_owner()
    or (public.is_manager() and team_id = (select team_id from public.current_profile()))));

alter policy assignments_write on public.lead_assignments
  using ((public.is_owner() or public.is_manager())
    and exists(select 1 from public.leads l where l.id = lead_id))
  with check ((public.is_owner() or public.is_manager())
    and exists(select 1 from public.leads l where l.id = lead_id));
