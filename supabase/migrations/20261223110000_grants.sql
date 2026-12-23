grant usage on schema public to authenticated, service_role;

-- Row Level Security still limits which rows each user can reach.
grant select, insert, update, delete on
  public.profiles, public.teams, public.projects, public.leads,
  public.lead_projects, public.follow_ups, public.activities,
  public.message_templates, public.lead_assignments
to authenticated, service_role;

grant select on public.companies to authenticated, service_role;
