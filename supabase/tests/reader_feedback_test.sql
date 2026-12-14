-- Reader feedback tests (pgTAP): anyone can send a note, nobody can read one through the API, notes carry only the
-- fields the app shows, and a flood stops at 100 notes an hour.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(19);

select has_table('public', 'reader_feedback', 'the feedback table exists');
select ok((select relrowsecurity from pg_class where oid = 'public.reader_feedback'::regclass),
  'row-level security is on');

-- ---------------------------------------------------------------------------------------------------------------
-- Sending
-- ---------------------------------------------------------------------------------------------------------------

set local role anon;
select lives_ok($$
  insert into reader_feedback (topic, message, tester_code, screen, book_id, book_title, app_version)
  values ('choosing', 'I wanted something cosy and searched "cosy".', 'R1', 'profile', null, null, '1.0 (12)')
$$, 'a guest can send a note');
select lives_ok($$
  insert into reader_feedback (topic, message, screen, book_id, book_title)
  values ('book', 'The spice looks too low.', 'book', 'fourth-wing', 'Fourth Wing')
$$, 'a note can come from a book page, with no tester code');
select throws_ok($$ select * from reader_feedback $$, '42501', null, 'a guest cannot read notes');
select throws_ok($$ update reader_feedback set message = 'x' $$, '42501', null, 'a guest cannot change notes');
select throws_ok($$ delete from reader_feedback $$, '42501', null, 'a guest cannot delete notes');
select throws_ok($$
  insert into reader_feedback (topic, message, created_at) values ('other', 'Backdated', now() - interval '1 day')
$$, '42501', null, 'a guest cannot set the time');
select throws_ok($$
  insert into reader_feedback (id, topic, message) values (gen_random_uuid(), 'other', 'Chosen id')
$$, '42501', null, 'a guest cannot choose the id');
reset role;

set local role authenticated;
select lives_ok($$ insert into reader_feedback (topic, message) values ('other', 'Signed in.') $$,
  'a signed-in reader can send a note');
select throws_ok($$ select * from reader_feedback $$, '42501', null, 'a signed-in reader cannot read notes');
reset role;

-- ---------------------------------------------------------------------------------------------------------------
-- What a note may hold
-- ---------------------------------------------------------------------------------------------------------------

set local role anon;
select throws_ok($$ insert into reader_feedback (topic, message) values ('praise', 'Hi') $$, '23514', null,
  'only the four topics');
select throws_ok($$ insert into reader_feedback (topic, message) values ('other', '   ') $$, '23514', null,
  'a blank note is refused');
select throws_ok($$ insert into reader_feedback (topic, message) values ('other', repeat('a', 2001)) $$, '23514', null,
  'a note over 2,000 characters is refused');
select throws_ok($$
  insert into reader_feedback (topic, message, tester_code) values ('other', 'Hi', 'jane@example.com')
$$, '23514', null, 'a tester code is a short code, not an email address');
select throws_ok($$
  insert into reader_feedback (topic, message, screen) values ('other', 'Hi', 'Profile Screen!')
$$, '23514', null, 'a screen is a short name');
reset role;

select results_eq($$ select count(*)::int from reader_feedback $$, $$ values (3) $$, 'three notes were kept');

-- ---------------------------------------------------------------------------------------------------------------
-- The hourly cap
-- ---------------------------------------------------------------------------------------------------------------

-- Notes from over an hour ago don't count. (Bulk inserts below stay under the cap, so the trigger stays on.)
insert into reader_feedback (topic, message, created_at)
  select 'other', 'old ' || i, now() - interval '2 hours' from generate_series(1, 120) i;
set local role anon;
select lives_ok($$ insert into reader_feedback (topic, message) values ('other', 'Still room') $$,
  'old notes do not count towards the cap');
reset role;

-- Bring the last hour up to 100 notes; the next one is refused.
insert into reader_feedback (topic, message)
  select 'other', 'recent ' || i
  from generate_series(1, 100 - (select count(*)::int from reader_feedback where created_at > now() - interval '1 hour')) i;
set local role anon;
select throws_ok($$ insert into reader_feedback (topic, message) values ('other', 'One too many') $$, '54000', null,
  'the 101st note in an hour is refused');
reset role;

select * from finish();
rollback;
