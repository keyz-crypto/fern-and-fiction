-- Reviewer tests (pgTAP): only named reviewers review, every review records who and when, and the app reads the
-- result honestly ("None noted" only after a warnings review).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(22);

-- Two signed-in people: a reviewer and a reader.
insert into auth.users (id, email) values
  ('d0000000-0000-0000-0000-000000000001', 'reviewer@example.com'),
  ('d0000000-0000-0000-0000-000000000002', 'reader@example.com');
insert into reviewers (user_id) values ('d0000000-0000-0000-0000-000000000001');

insert into works (id, slug, title, genre_id, launch_set) values
  ('e0000000-0000-0000-0000-000000000001', 'dune', 'Dune', 'sciFi', false),
  ('e0000000-0000-0000-0000-000000000002', 'fourth-wing', 'Fourth Wing', 'romantasy', true);
insert into content_warnings (id, name) values ('death', 'Death'), ('violence', 'Violence');

create function pg_temp.sign_in(id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', id, 'role', 'authenticated')::text, true);
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- Who may review
-- ---------------------------------------------------------------------------------------------------------------

set local role anon;
select throws_ok($$ select review_book('dune', 1::smallint) $$, '42501', null, 'a guest cannot review');
select throws_ok($$ select * from review_list() $$, '42501', null, 'a guest cannot see the review list');
select throws_ok($$ select * from reviewers $$, '42501', null, 'a guest cannot see who reviews');
reset role;

do $$ begin perform pg_temp.sign_in('d0000000-0000-0000-0000-000000000002'); end $$;
set local role authenticated;
select ok(not is_reviewer(), 'a reader is not a reviewer');
select throws_ok($$ select review_book('dune', 1::smallint) $$, '42501', null, 'a reader cannot review');
select throws_ok($$ select * from review_list() $$, '42501', null, 'a reader cannot see the review list');
select is_empty($$ select * from reviewers $$, 'a reader sees no one in the reviewers list');
select throws_ok($$ insert into reviewers values ('d0000000-0000-0000-0000-000000000002') $$, '42501', null,
  'nobody can make themselves a reviewer');
reset role;

-- ---------------------------------------------------------------------------------------------------------------
-- Reviewing
-- ---------------------------------------------------------------------------------------------------------------

do $$ begin perform pg_temp.sign_in('d0000000-0000-0000-0000-000000000001'); end $$;
set local role authenticated;
select ok(is_reviewer(), 'a named reviewer is a reviewer');
select results_eq($$ select slug from review_list() $$, $$ values ('fourth-wing'), ('dune') $$,
  'the review list puts launch-set books first');
select results_eq($$ select count(*)::int from reviewers $$, $$ values (1) $$, 'a reviewer sees their own row');

select lives_ok($$ select review_book('fourth-wing', p_spice => 3::smallint) $$, 'a reviewer records spice');
select results_eq(
  $$ select spice::int, warnings from catalog_books where id = 'fourth-wing' $$,
  $$ values (3, null::text[]) $$,
  'spice shows; warnings, left alone, are still unreviewed');

select lives_ok($$ select review_book('fourth-wing', p_warning_ids => array['violence', 'death']) $$,
  'a reviewer records warnings');
select is((select warnings from catalog_books where id = 'fourth-wing'), array['Death', 'Violence'],
  'the app lists the warnings by name');

select lives_ok($$ select review_book('fourth-wing', p_warning_ids => '{}', p_audience => 'adult') $$,
  'a second review can clear the warnings and set the audience');
select results_eq(
  $$ select warnings, audience::text, spice::int from catalog_books where id = 'fourth-wing' $$,
  $$ values ('{}'::text[], 'adult', 3) $$,
  'cleared warnings read "None noted" (an empty list); spice is untouched');

select is_empty($$ select slug from review_list() where slug = 'fourth-wing' $$,
  'a fully reviewed book leaves the open list');
select results_eq($$ select slug, needs_spice from review_list(false) where slug = 'fourth-wing' $$,
  $$ values ('fourth-wing', false) $$, 'and stays in the full list');

select throws_ok($$ select review_book('no-such-book', 1::smallint) $$, 'P0002', null, 'an unknown book is refused');
select throws_ok($$ select review_book('dune', p_warning_ids => array['made-up']) $$, '23503', null,
  'a warning that is not in the vocabulary is refused');
reset role;

select results_eq(
  $$ select spice_reviewed_by, warnings_reviewed_by from works where slug = 'fourth-wing' $$,
  $$ values ('d0000000-0000-0000-0000-000000000001'::uuid, 'd0000000-0000-0000-0000-000000000001'::uuid) $$,
  'every review records who made it');

select * from finish();
rollback;
