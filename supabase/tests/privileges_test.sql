-- Privilege tests (pgTAP): guests and readers reach exactly the tables listed in the explicit-grants migration, no
-- more and no less, and a new table gets nothing until a migration grants it. The local stack used to grant every
-- new table to anon by default while hosted projects don't, so the live catalog was locked while CI passed.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(5);

create function pg_temp.reach(role_name text) returns table (relation text, privilege text) language sql as $$
  select c.relname::text, p
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace and n.nspname = 'public'
  cross join unnest(array['SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER']) p
  where c.relkind in ('r', 'v', 'm', 'p') and has_table_privilege(role_name, c.oid, p)
  order by 1, 2;
$$;

select results_eq($$ select * from pg_temp.reach('anon') $$, $$ values
  ('authors', 'SELECT'), ('catalog_books', 'SELECT'), ('content_warnings', 'SELECT'), ('editions', 'SELECT'),
  ('genres', 'SELECT'), ('tags', 'SELECT'), ('work_authors', 'SELECT'), ('work_other_genres', 'SELECT'),
  ('work_tags', 'SELECT'), ('work_warnings', 'SELECT'), ('works', 'SELECT')
$$, 'a guest can read the catalog tables and nothing else');

select results_eq($$ select * from pg_temp.reach('authenticated') $$, $$ values
  ('authors', 'SELECT'), ('catalog_books', 'SELECT'), ('content_warnings', 'SELECT'), ('editions', 'SELECT'),
  ('genres', 'SELECT'), ('reviewers', 'SELECT'), ('tags', 'SELECT'), ('work_authors', 'SELECT'),
  ('work_other_genres', 'SELECT'), ('work_tags', 'SELECT'), ('work_warnings', 'SELECT'), ('works', 'SELECT')
$$, 'a signed-in reader can read the catalog and their own reviewer row, and nothing else');

select ok(has_column_privilege('anon', 'public.reader_feedback', 'message', 'INSERT')
      and not has_column_privilege('anon', 'public.reader_feedback', 'created_at', 'INSERT'),
  'a guest can send feedback but not set its time');

select ok(has_table_privilege('service_role', 'public.works', 'INSERT'), 'the service role can write the catalog');

create table public.not_yet_granted (id int);
select is_empty($$ select * from pg_temp.reach('anon') where relation = 'not_yet_granted' $$,
  'a new table is closed to guests until a migration grants it');

select * from finish();
rollback;
