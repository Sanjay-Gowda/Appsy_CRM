create extension if not exists pgcrypto;

create type public.user_role as enum ('owner', 'manager', 'executive');

create table public.companies (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  created_at timestamptz not null default now()
);

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  company_id uuid not null references public.companies(id),
  team_id uuid,
  full_name text not null,
  role public.user_role not null,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.teams (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  name text not null,
  manager_id uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

alter table public.profiles
  add constraint profiles_team_fk foreign key (team_id) references public.teams(id);

create table public.projects (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  name text not null,
  location text,
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.leads (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  assigned_agent_id uuid references public.profiles(id),
  name text not null,
  phone text not null,
  email text,
  source text,
  status text not null default 'new',
  lost_reason text,
  team_id uuid references public.teams(id),
  booking_project_id uuid references public.projects(id),
  booking_unit text,
  booking_amount numeric,
  booking_date date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, phone)
);

create table public.lead_projects (
  lead_id uuid not null references public.leads(id) on delete cascade,
  project_id uuid not null references public.projects(id) on delete cascade,
  primary key (lead_id, project_id)
);

create table public.follow_ups (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  lead_id uuid not null references public.leads(id) on delete cascade,
  assigned_agent_id uuid references public.profiles(id),
  due_at timestamptz not null,
  kind text not null default 'follow_up',
  notes text,
  status text not null default 'pending',
  completed_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.activities (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  lead_id uuid references public.leads(id) on delete cascade,
  actor_id uuid references public.profiles(id),
  activity_type text not null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table public.message_templates (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  name text not null,
  body text not null,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

create table public.lead_assignments (
  id uuid primary key default gen_random_uuid(),
  lead_id uuid not null references public.leads(id) on delete cascade,
  from_agent_id uuid references public.profiles(id),
  to_agent_id uuid references public.profiles(id),
  reassigned_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, company_id, team_id, full_name, role)
  values (
    new.id,
    (new.raw_user_meta_data->>'company_id')::uuid,
    nullif(new.raw_user_meta_data->>'team_id', '')::uuid,
    coalesce(new.raw_user_meta_data->>'full_name', new.email, 'User'),
    coalesce((new.raw_user_meta_data->>'role')::public.user_role, 'executive')
  );
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.current_profile()
returns public.profiles language sql stable security definer set search_path = public as $$
  select p.* from public.profiles p where p.id = auth.uid()
$$;

create or replace function public.is_owner()
returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.profiles where id = auth.uid() and role = 'owner' and active)
$$;

create or replace function public.is_manager()
returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.profiles where id = auth.uid() and role = 'manager' and active)
$$;

create or replace function public.same_company(row_company uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.profiles where id = auth.uid() and company_id = row_company and active)
$$;

alter table public.companies enable row level security;
alter table public.profiles enable row level security;
alter table public.teams enable row level security;
alter table public.projects enable row level security;
alter table public.leads enable row level security;
alter table public.lead_projects enable row level security;
alter table public.follow_ups enable row level security;
alter table public.activities enable row level security;
alter table public.message_templates enable row level security;
alter table public.lead_assignments enable row level security;

create policy companies_self on public.companies for select using (
  id = (select company_id from public.current_profile())
);
create policy profiles_company on public.profiles for select using (
  company_id = (select company_id from public.current_profile())
);
create policy profiles_owner_manage on public.profiles for all using (public.is_owner()) with check (public.is_owner());

create policy teams_company on public.teams for select using (public.same_company(company_id));
create policy teams_owner_manager_write on public.teams for all using (
  public.same_company(company_id) and (public.is_owner() or public.is_manager())
) with check (public.same_company(company_id) and (public.is_owner() or public.is_manager()));

create policy projects_company on public.projects for select using (public.same_company(company_id));
create policy projects_owner_manager_write on public.projects for all using (
  public.same_company(company_id) and (public.is_owner() or public.is_manager())
) with check (public.same_company(company_id) and (public.is_owner() or public.is_manager()));

create policy leads_read on public.leads for select using (
  public.same_company(company_id) and (
    public.is_owner()
    or (public.is_manager() and team_id = (select team_id from public.current_profile()))
    or assigned_agent_id = auth.uid()
  )
);
create policy leads_insert on public.leads for insert with check (
  public.same_company(company_id)
);
create policy leads_update on public.leads for update using (
  public.same_company(company_id) and (public.is_owner() or public.is_manager() or assigned_agent_id = auth.uid())
) with check (public.same_company(company_id));
create policy leads_delete on public.leads for delete using (
  public.same_company(company_id) and (public.is_owner() or public.is_manager())
);

create policy lead_projects_read on public.lead_projects for select using (
  exists(select 1 from public.leads l where l.id = lead_id)
);
create policy lead_projects_write on public.lead_projects for all using (
  exists(select 1 from public.leads l where l.id = lead_id and (public.is_owner() or public.is_manager() or l.assigned_agent_id = auth.uid()))
) with check (
  exists(select 1 from public.leads l where l.id = lead_id)
);

create policy follow_ups_read on public.follow_ups for select using (
  public.same_company(company_id) and (public.is_owner() or public.is_manager() or assigned_agent_id = auth.uid())
);
create policy follow_ups_write on public.follow_ups for all using (
  public.same_company(company_id) and (public.is_owner() or public.is_manager() or assigned_agent_id = auth.uid())
) with check (public.same_company(company_id));

create policy activities_company on public.activities for all using (
  public.same_company(company_id) and (public.is_owner() or public.is_manager() or actor_id = auth.uid())
) with check (public.same_company(company_id));

create policy templates_company on public.message_templates for all using (public.same_company(company_id))
  with check (public.same_company(company_id));

create policy assignments_read on public.lead_assignments for select using (
  exists(select 1 from public.leads l where l.id = lead_id)
);
create policy assignments_write on public.lead_assignments for all using (
  public.is_owner() or public.is_manager()
) with check (public.is_owner() or public.is_manager());
