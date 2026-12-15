-- Title correction tests (pgTAP): only reviewers correct titles, each correction records who and when, the app and
-- search read the corrected title, and a re-import never puts Open Library's title back.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(13);

insert into auth.users (id, email) values
  ('d0000000-0000-0000-0000-000000000001', 'reviewer@example.com'),
  ('d0000000-0000-0000-0000-000000000002', 'reader@example.com');
insert into reviewers (user_id) values ('d0000000-0000-0000-0000-000000000001');

-- Imported the way Open Library has it: lowercase.
insert into import_runs (id, provider) overriding system value values (20, 'open_library');
create temporary table bird_box (b jsonb);
insert into bird_box values ($${
  "work":    { "key": "OL17351434W", "title": "Bird box", "subtitle": null, "first_published_year": 2014,
               "description": null },
  "edition": { "key": "OL26386519M", "isbn13": "9780062259653", "title": "Bird box", "publisher": "Ecco",
               "published_date": "2014", "page_count": 262, "language": "eng", "cover_id": null },
  "authors": [ { "key": "OL7400297A", "name": "Josh Malerman" } ],
  "raw":     { "edition": { "key": "/books/OL26386519M" }, "work": { "key": "/works/OL17351434W" },
               "authors": [ { "key": "/authors/OL7400297A" } ] }
}$$);
select is(import_open_library_book(20, 'horror', (select b from bird_box)) ->> 'slug', 'bird-box',
  'imported with Open Library''s lowercase title');

create function pg_temp.sign_in(id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', id, 'role', 'authenticated')::text, true);
$$;

-- Who may correct
set local role anon;
select throws_ok($$ select correct_title('bird-box', 'Bird Box') $$, '42501', null, 'a guest cannot correct a title');
reset role;

do $$ begin perform pg_temp.sign_in('d0000000-0000-0000-0000-000000000002'); end $$;
set local role authenticated;
select throws_ok($$ select correct_title('bird-box', 'Bird Box') $$, '42501', null, 'a reader cannot correct a title');
select throws_ok($$ update works set title = 'Bird Box' where slug = 'bird-box' $$, '42501', null,
  'nobody can write the title directly');
reset role;

-- Correcting
do $$ begin perform pg_temp.sign_in('d0000000-0000-0000-0000-000000000001'); end $$;
set local role authenticated;
select is(correct_title('bird-box', '  Bird   Box '), 'Bird Box', 'a reviewer corrects a title; spaces are tidied');
select throws_ok($$ select correct_title('bird-box', '   ') $$, '22023', null, 'a blank title is refused');
select throws_ok($$ select correct_title('bird-box', repeat('a', 301)) $$, '22023', null, 'an over-long title is refused');
select throws_ok($$ select correct_title('no-such-book', 'Anything') $$, 'P0002', null, 'an unknown book is refused');
reset role;

select results_eq(
  $$ select title, title_corrected_by, title_corrected_at is not null from works where slug = 'bird-box' $$,
  $$ values ('Bird Box', 'd0000000-0000-0000-0000-000000000001'::uuid, true) $$,
  'the correction records who and when');
select results_eq($$ select title from catalog_books where id = 'bird-box' $$, $$ values ('Bird Box') $$,
  'the app reads the corrected title');
select results_eq($$ select id from search_books('bird box') $$, $$ values ('bird-box') $$,
  'search finds the book by its corrected title');

-- A re-import leaves the correction alone, and keeps the slug.
select is(import_open_library_book(20, 'horror', (select b from bird_box)) ->> 'slug', 'bird-box',
  'a re-import matches the same book');
select results_eq($$ select title from works where slug = 'bird-box' $$, $$ values ('Bird Box') $$,
  'a re-import does not put Open Library''s title back');

select * from finish();
rollback;
