-- Open Library import tests (pgTAP). The books are the map.ts output for the real records in
-- supabase/functions/import-open-library/fixtures/, with descriptions shortened and raw records left out.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(33);

-- ---------------------------------------------------------------------------------------------------------------
-- Slugs
-- ---------------------------------------------------------------------------------------------------------------

select is(slugify('The Hobbit'), 'the-hobbit', 'slugs are folded and hyphenated');
select is(slugify('Muad''Dib: Brontë!'), 'muad-dib-bronte', 'punctuation becomes one hyphen, accents fold');
select is(slugify('東京'), null, 'a title with nothing Latin has no slug of its own');

-- ---------------------------------------------------------------------------------------------------------------
-- A first import creates the book, backed by its provider records
-- ---------------------------------------------------------------------------------------------------------------

insert into import_runs (id, provider) overriding system value values (10, 'open_library'), (11, 'google_books');

create temporary table dune (b jsonb);
insert into dune values ($${
  "work":    { "key": "OL893414W", "title": "Dune", "subtitle": null, "first_published_year": null,
               "description": "Set on the desert planet Arrakis." },
  "edition": { "key": "OL22597282M", "isbn13": "9780441172719", "title": "Dune", "publisher": "Ace Books",
               "published_date": "1987", "page_count": 535, "language": "eng", "cover_id": 15166231 },
  "authors": [ { "key": "OL79034A", "name": "Frank Herbert" } ],
  "raw":     { "edition": { "key": "/books/OL22597282M" }, "work": { "key": "/works/OL893414W" },
               "authors": [ { "key": "/authors/OL79034A" } ] }
}$$);

select is(import_open_library_book(10, 'sciFi', (select b from dune)),
  '{"slug": "dune", "work_created": true, "edition_created": true}'::jsonb,
  'a new book is created with a slug from its title');

select lives_ok('set constraints works_need_provider_record immediate',
  'the imported work is backed by its provider records at commit');
set constraints works_need_provider_record deferred;

select results_eq(
  $$ select id, title, author, year::int, genre, isbn13, spice::int, warnings from catalog_books where id = 'dune' $$,
  $$ values ('dune', 'Dune', 'Frank Herbert', null::int, 'sciFi', '9780441172719', null::int, null::text[]) $$,
  'the app reads it with no year (Open Library gives none) and spice and warnings not yet reviewed');

select results_eq(
  $$ select publisher, published_date, page_count, language, ol_cover_id from editions where ol_edition_key = 'OL22597282M' $$,
  $$ values ('Ace Books', '1987', 535, 'eng', 15166231) $$,
  'edition details are kept as Open Library gives them');

select results_eq(
  $$ select cover_id, description, tags from catalog_books where id = 'dune' $$,
  $$ values (15166231, 'Set on the desert planet Arrakis.', '{}'::text[]) $$,
  'a book card has its cover and description, and an empty tag list');

select results_eq(
  $$ select external_id, payload from source_records order by external_id $$,
  $$ values ('/books/OL22597282M', '{"key": "/books/OL22597282M"}'::jsonb),
            ('/works/OL893414W', '{"work": {"key": "/works/OL893414W"}, "authors": [{"key": "/authors/OL79034A"}]}'::jsonb) $$,
  'the raw edition, work and author records are kept');

-- ---------------------------------------------------------------------------------------------------------------
-- Re-importing merges instead of duplicating
-- ---------------------------------------------------------------------------------------------------------------

select is(import_open_library_book(10, 'sciFi', (select b from dune)),
  '{"slug": "dune", "work_created": false, "edition_created": false}'::jsonb,
  'the same book again creates nothing');
select is((select count(*)::int from works), 1, 'still one work');
select is((select count(*)::int from editions), 1, 'still one edition');
select is((select count(*)::int from source_records), 2, 'still one record per provider id');

-- Open Library can list one printing under a second edition key; the ISBN finds it.
select is(import_open_library_book(10, 'sciFi',
    jsonb_set((select b from dune), '{edition,key}', '"OL99M"')),
  '{"slug": "dune", "work_created": false, "edition_created": false}'::jsonb,
  'a known ISBN under another edition key merges into the edition we hold');
select is((select ol_edition_key from editions where isbn13 = '9780441172719'), 'OL22597282M',
  'the edition keeps the key it was imported with');

-- A new printing of a known work joins it.
select is(import_open_library_book(10, 'sciFi',
    jsonb_set(jsonb_set((select b from dune), '{edition,key}', '"OL100M"'), '{edition,isbn13}', 'null')),
  '{"slug": "dune", "work_created": false, "edition_created": true}'::jsonb,
  'a new edition of a known work is added to it');

select results_eq(
  $$ select records_seen, works_created, editions_created, duplicates_merged from import_runs where id = 10 $$,
  $$ values (4, 1, 2, 3) $$,
  'the run counts what it saw, created and merged');

-- ---------------------------------------------------------------------------------------------------------------
-- Imports fill gaps and never overwrite
-- ---------------------------------------------------------------------------------------------------------------

do $$ begin
  perform import_open_library_book(10, 'sciFi',
    jsonb_set(jsonb_set((select b from dune), '{work,first_published_year}', '1965'),
              '{work,description}', '"A different description."'));
end $$;
select is((select year::int from catalog_books where id = 'dune'), 1965, 'a missing year is filled in');
select is((select description from works where slug = 'dune'), 'Set on the desert planet Arrakis.',
  'a stored description is not overwritten');
do $$ begin
  perform import_open_library_book(10, 'sciFi', jsonb_set((select b from dune), '{work,first_published_year}', '1970'));
end $$;
select is((select year::int from catalog_books where id = 'dune'), 1965, 'a stored year is not overwritten');

update works set spice = 1, spice_reviewed_at = now(), audience = 'adult', launch_set = true where slug = 'dune';
do $$ begin perform import_open_library_book(10, 'fantasy', (select b from dune)); end $$;
select results_eq(
  $$ select genre, also_in, spice::int, audience::text from catalog_books where id = 'dune' $$,
  $$ values ('sciFi', array['fantasy'], 1, 'adult') $$,
  'asking for a second cottage adds it; the home cottage and reviewed fields stay');

insert into tags (id, kind, name) values
  ('space-opera', 'subgenre', 'Space Opera'), ('chosen-one', 'trope', 'Chosen One'), ('bleak', 'mood', 'Bleak');
insert into work_tags select w.id, t.id from works w, tags t where w.slug = 'dune';
select is((select tags from catalog_books where id = 'dune'), array['Space Opera', 'Bleak', 'Chosen One'],
  'tags are listed by kind (sub-genre, mood, trope), then name, so the app can search them');

-- ---------------------------------------------------------------------------------------------------------------
-- Slugs never collide
-- ---------------------------------------------------------------------------------------------------------------

create temporary table other_dune (b jsonb);
insert into other_dune values ($${
  "work":    { "key": "OL1W", "title": "Dune", "subtitle": null, "first_published_year": null, "description": null },
  "edition": { "key": "OL1M", "isbn13": null, "title": null, "publisher": null, "published_date": null,
               "page_count": null, "language": null, "cover_id": null },
  "authors": [ { "key": "OL1A", "name": "Another Writer" } ],
  "raw":     { "edition": {}, "work": {}, "authors": [] }
}$$);
select is(import_open_library_book(10, 'literary', (select b from other_dune)) ->> 'slug', 'dune-another-writer',
  'a second book with the same title takes its author into the slug');
select is(import_open_library_book(10, 'literary',
    jsonb_set(jsonb_set((select b from other_dune), '{work,key}', '"OL2W"'), '{edition,key}', '"OL2M"')) ->> 'slug',
  'dune-3', 'a third one is numbered');
select is(import_open_library_book(10, 'literary',
    jsonb_set(jsonb_set(jsonb_set((select b from other_dune), '{work,key}', '"OL3W"'), '{edition,key}', '"OL3M"'),
              '{work,title}', '"東京"')) ->> 'slug',
  'ol3w', 'a title with nothing Latin takes its work key');
select is((select author from catalog_books where id = 'dune-3'), 'Another Writer',
  'an author already held is reused, not duplicated');
select is((select count(*)::int from authors where ol_author_key = 'OL1A'), 1, 'one row per Open Library author');

-- ---------------------------------------------------------------------------------------------------------------
-- What is refused
-- ---------------------------------------------------------------------------------------------------------------

select throws_ok($$ select import_open_library_book(999, 'sciFi', (select b from dune)) $$, '22023', null,
  'a run that does not exist is refused');
select throws_ok($$ select import_open_library_book(11, 'sciFi', (select b from dune)) $$, '22023', null,
  'a Google Books run cannot import Open Library records');
select throws_ok($$ select import_open_library_book(10, 'sciFi', (select b from dune) - 'raw') $$, '22023', null,
  'a book without its raw records is refused');
select throws_ok(
  $$ select import_open_library_book(10, 'sciFi', jsonb_set((select b from other_dune), '{edition,key}', '"OL22597282M"')) $$,
  '23505', null, 'an edition held under another work is refused, not moved');

set local role anon;
select throws_ok($$ select import_open_library_book(10, 'sciFi', '{}') $$, '42501', null,
  'a guest cannot import');
reset role;
set local role authenticated;
select throws_ok($$ select import_open_library_book(10, 'sciFi', '{}') $$, '42501', null,
  'a signed-in reader cannot import');
reset role;

select * from finish();
rollback;
