-- Vocabulary tests (pgTAP): the approved warning list (REVIEWING.md) is seeded whole, every warning carries the line
-- reviewers decide by, and the list reads in the guide's order.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(8);

select is((select count(*)::int from content_warnings where category is not null), 28, 'all 28 approved warnings are seeded');
select is((select count(distinct category)::int from content_warnings where category is not null), 7, 'in seven groups');
select is_empty($$ select id from content_warnings where category is not null
                    and (description is null or btrim(description) = '') $$, 'every warning says when to tick it');
select is((select count(distinct position)::int from content_warnings where category is not null), 28,
  'every warning has its own place in the list');
select is((select array_agg(id order by position) from content_warnings where position <= 3),
  array['sexual-assault', 'dubious-consent', 'child-sexual-abuse'], 'the list reads in the guide''s order');
select ok(exists (select 1 from content_warnings where id = 'cheating' and name = 'Cheating'), 'romance readers'' warnings are there');

set local role anon;
select is((select count(*)::int from content_warnings where category is not null), 28, 'a guest can read the list');
select throws_ok($$ delete from content_warnings where id = 'war' $$, '42501', null, 'a guest cannot change the list');
reset role;

select * from finish();
rollback;
