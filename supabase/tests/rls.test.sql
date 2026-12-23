begin;
select plan(6);

insert into public.companies (id, name)
values ('10000000-0000-0000-0000-000000000001', 'RLS Test Company');

insert into public.teams (id, company_id, name)
values
  ('20000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'Team A'),
  ('20000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000001', 'Team B');

insert into auth.users (id, email, raw_user_meta_data) values
  ('30000000-0000-0000-0000-000000000001', 'owner@example.test', '{"company_id":"10000000-0000-0000-0000-000000000001","team_id":"20000000-0000-0000-0000-000000000001","full_name":"Owner","role":"owner"}'),
  ('30000000-0000-0000-0000-000000000002', 'manager@example.test', '{"company_id":"10000000-0000-0000-0000-000000000001","team_id":"20000000-0000-0000-0000-000000000001","full_name":"Manager","role":"manager"}'),
  ('30000000-0000-0000-0000-000000000003', 'executive@example.test', '{"company_id":"10000000-0000-0000-0000-000000000001","team_id":"20000000-0000-0000-0000-000000000001","full_name":"Executive","role":"executive"}');

insert into public.leads (id, company_id, team_id, assigned_agent_id, name, phone)
values
  ('40000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', '30000000-0000-0000-0000-000000000003', 'Team A Lead', '1111111111'),
  ('40000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000002', null, 'Team B Lead', '2222222222');

select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-000000000001', true);
select results_eq('select count(*) from public.leads', array[2::bigint], 'owner sees all leads');

select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-000000000002', true);
select results_eq('select count(*) from public.leads', array[1::bigint], 'manager sees own team leads');

select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-000000000003', true);
select results_eq('select count(*) from public.leads', array[1::bigint], 'executive sees assigned leads');

select is(
  (select count(*) from pg_policies where schemaname = 'public' and tablename = 'leads' and policyname = 'leads_delete')::integer,
  1,
  'lead delete policy exists'
);

select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-000000000003', true);
select lives_ok(
  $$delete from public.leads where id = '40000000-0000-0000-0000-000000000001'$$,
  'executive delete statement completes'
);
select results_eq(
  $$select count(*) from public.leads where id = '40000000-0000-0000-0000-000000000001'$$,
  array[1::bigint],
  'executive cannot delete lead'
);

select * from finish();
rollback;
