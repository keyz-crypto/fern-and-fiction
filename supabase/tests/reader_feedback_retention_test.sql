-- Reader feedback retention tests (pgTAP): notes older than 90 days are deleted, newer ones stay, readers cannot
-- run the deletion, and the nightly job is scheduled.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(8);

select has_function('public', 'delete_old_reader_feedback', 'the deletion function exists');

-- Three old notes and two recent ones (the owner can backdate; readers cannot).
insert into reader_feedback (topic, message, created_at) values
  ('other', 'Sent 91 days ago', now() - interval '91 days'),
  ('book', 'Sent 200 days ago', now() - interval '200 days'),
  ('problem', 'Sent 90 days and a minute ago', now() - interval '90 days 1 minute'),
  ('choosing', 'Sent 89 days ago', now() - interval '89 days'),
  ('other', 'Sent today', now());

select is(public.delete_old_reader_feedback(), 3, 'it deletes the three notes older than 90 days');
select results_eq(
  $$ select message from reader_feedback where message like 'Sent %' order by created_at $$,
  $$ values ('Sent 89 days ago'), ('Sent today') $$,
  'notes from the last 90 days stay');
select is(public.delete_old_reader_feedback(), 0, 'running it again deletes nothing');

-- Readers cannot run it.
set local role anon;
select throws_ok($$ select public.delete_old_reader_feedback() $$, '42501', null, 'a guest cannot run the deletion');
reset role;
set local role authenticated;
select throws_ok($$ select public.delete_old_reader_feedback() $$, '42501', null,
  'a signed-in reader cannot run the deletion');
reset role;

-- The nightly job.
select results_eq(
  $$ select schedule, command from cron.job where jobname = 'delete-old-reader-feedback' $$,
  $$ values ('17 3 * * *'::text, 'select public.delete_old_reader_feedback()'::text) $$,
  'the deletion runs every night at 03:17 UTC');
select ok((select active from cron.job where jobname = 'delete-old-reader-feedback'), 'the nightly job is on');

select * from finish();
rollback;
