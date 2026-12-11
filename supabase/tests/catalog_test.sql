-- Catalog schema tests (pgTAP). Run with `supabase test db`; CI runs them on every push that touches supabase/.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(32);

-- ---------------------------------------------------------------------------------------------------------------
-- Taxonomy matches the app
-- ---------------------------------------------------------------------------------------------------------------

select results_eq(
  'select id from genres order by position',
  $$ values ('romance'), ('romantasy'), ('fantasy'), ('mystery'), ('sciFi'), ('literary'), ('horror'),
            ('historical'), ('youngAdult') $$,
  'genres are the app''s nine Genre raw values, in cottage order'
);

-- ---------------------------------------------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------------------------------------------

select is(fold('Brontë'), 'bronte', 'fold drops accents and case');
select is(fold('Straße'), 'strasse', 'fold spells ß as ss, like the app');
select is(fold('ﬁre'), 'fire', 'fold splits ligatures, like the app');

select ok(is_valid_isbn13('9780306406157'), 'a real ISBN-13 is valid');
select ok(not is_valid_isbn13('9780306406158'), 'a wrong check digit is refused');
select ok(not is_valid_isbn13('1234567890123'), 'a non-978/979 prefix is refused');
select ok(not is_valid_isbn13('978030640615'), 'twelve digits are refused');

-- ---------------------------------------------------------------------------------------------------------------
-- Fixtures: two works, each backed by a provider record, as an import job would write them
-- ---------------------------------------------------------------------------------------------------------------

insert into import_runs (id, provider) overriding system value values (1, 'open_library');

insert into authors (id, name, ol_author_key) values
  ('a0000000-0000-0000-0000-000000000001', 'Emily Brontë', 'OL1A'),
  ('a0000000-0000-0000-0000-000000000002', 'Test Author', 'OL2A');

insert into works (id, slug, title, first_published_year, genre_id, ol_work_key) values
  ('b0000000-0000-0000-0000-000000000001', 'wuthering-heights', 'Wuthering Heights', 1847, 'romance', 'OL1W'),
  ('b0000000-0000-0000-0000-000000000002', 'die-strasse', 'Die Straße', null, 'literary', 'OL2W');

insert into work_authors (work_id, author_id, position) values
  ('b0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 1),
  ('b0000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000002', 1);

insert into editions (id, work_id, isbn13, ol_edition_key) values
  ('c0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000001', '9780306406157', 'OL1M');

insert into source_records (provider, external_id, work_id, import_run_id, payload) values
  ('open_library', '/works/OL1W', 'b0000000-0000-0000-0000-000000000001', 1, '{}');
-- The second work is backed through its edition's record only.
insert into editions (id, work_id, ol_edition_key) values
  ('c0000000-0000-0000-0000-000000000002', 'b0000000-0000-0000-0000-000000000002', 'OL2M');
insert into source_records (provider, external_id, edition_id, payload) values
  ('open_library', '/books/OL2M', 'c0000000-0000-0000-0000-000000000002', '{}');

select lives_ok('set constraints works_need_provider_record immediate',
  'works backed by a provider record, directly or through an edition, are accepted');
set constraints works_need_provider_record deferred;

-- ---------------------------------------------------------------------------------------------------------------
-- No made-up books
-- ---------------------------------------------------------------------------------------------------------------

insert into works (slug, title, genre_id) values ('invented-book', 'Invented Book', 'fantasy');
select throws_ok('set constraints works_need_provider_record immediate', '23514', null,
  'a work with no provider record is refused at commit');
delete from works where slug = 'invented-book';
set constraints works_need_provider_record deferred;

-- ---------------------------------------------------------------------------------------------------------------
-- Duplicates are refused
-- ---------------------------------------------------------------------------------------------------------------

select throws_ok(
  $$ insert into editions (work_id, isbn13) values ('b0000000-0000-0000-0000-000000000002', '9780306406157') $$,
  '23505', null, 'the same ISBN-13 cannot belong to two editions');
select throws_ok(
  $$ insert into works (slug, title, genre_id, ol_work_key) values ('copy', 'Copy', 'romance', 'OL1W') $$,
  '23505', null, 'the same Open Library work cannot be imported twice');
select throws_ok(
  $$ insert into source_records (provider, external_id, work_id, payload)
     values ('open_library', '/works/OL1W', 'b0000000-0000-0000-0000-000000000002', '{}') $$,
  '23505', null, 'the same provider record cannot be stored twice');
select throws_ok(
  $$ insert into editions (work_id, isbn13) values ('b0000000-0000-0000-0000-000000000002', '9780306406158') $$,
  '23514', null, 'an invalid ISBN-13 is refused');
select throws_ok(
  $$ insert into editions (work_id, title) values ('b0000000-0000-0000-0000-000000000002', 'No ids') $$,
  '23514', null, 'an edition with no provider identifier is refused');

-- ---------------------------------------------------------------------------------------------------------------
-- Unknown is never "none"
-- ---------------------------------------------------------------------------------------------------------------

select is((select spice from catalog_books where id = 'wuthering-heights'), null,
  'unreviewed spice reads as null');
select is((select warnings from catalog_books where id = 'wuthering-heights'), null,
  'unreviewed warnings read as null, not an empty list');

select throws_ok(
  $$ update works set spice = 0 where slug = 'wuthering-heights' $$,
  '23514', null, 'spice cannot be set without a review time');

insert into content_warnings (id, name) values ('death', 'Death');
select throws_ok(
  $$ insert into work_warnings values ('b0000000-0000-0000-0000-000000000001', 'death') $$,
  '23514', null, 'a warning cannot be recorded before the warnings are reviewed');

update works set warnings_reviewed_at = now() where slug = 'die-strasse';
select is((select warnings from catalog_books where id = 'die-strasse'), '{}'::text[],
  'reviewed with nothing to warn about reads as an empty list');

update works set warnings_reviewed_at = now(), spice = 1, spice_reviewed_at = now() where slug = 'wuthering-heights';
insert into work_warnings values ('b0000000-0000-0000-0000-000000000001', 'death');
select is((select warnings from catalog_books where id = 'wuthering-heights'), array['Death'],
  'reviewed warnings are listed by name');
select throws_ok(
  $$ update works set warnings_reviewed_at = null where slug = 'wuthering-heights' $$,
  '23514', null, 'a review cannot be withdrawn while warnings are recorded');

-- ---------------------------------------------------------------------------------------------------------------
-- What the app reads
-- ---------------------------------------------------------------------------------------------------------------

select results_eq(
  $$ select id, title, author, year::int, genre, isbn13 from catalog_books where id = 'wuthering-heights' $$,
  $$ values ('wuthering-heights', 'Wuthering Heights', 'Emily Brontë', 1847, 'romance', '9780306406157') $$,
  'catalog_books has the app''s Book fields'
);
select is((select year from catalog_books where id = 'die-strasse'), null,
  'a missing year stays missing');

select results_eq($$ select id from search_books('strasse') $$, $$ values ('die-strasse') $$,
  'search folds ß like the app');
select results_eq($$ select id from search_books('BRONTE') $$, $$ values ('wuthering-heights') $$,
  'search matches author names, ignoring case and accents');
select results_eq($$ select id from search_books('') $$, $$ values ('die-strasse'), ('wuthering-heights') $$,
  'a blank query returns everything in reader order');
select is_empty($$ select id from search_books('%') $$, '% in a query is matched literally');
select is_empty($$ select id from search_books('_') $$, '_ in a query is matched literally');

-- ---------------------------------------------------------------------------------------------------------------
-- Access: guests read the catalog, write nothing, and never see provenance
-- ---------------------------------------------------------------------------------------------------------------

set local role anon;
select results_eq($$ select count(*)::int from catalog_books $$, $$ values (2) $$,
  'a guest can read the catalog');
select throws_ok($$ insert into genres values ('poetry', 'Poetry', 10) $$, '42501', null,
  'a guest cannot write to the catalog');
select throws_ok($$ select * from source_records $$, '42501', null,
  'a guest cannot read provider records');
reset role;

select * from finish();
rollback;
