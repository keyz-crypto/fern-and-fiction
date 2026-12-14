-- Google Books gap-filling tests (pgTAP). The volumes are map.ts output for the test fixtures in
-- supabase/functions/fill-from-google-books/fixtures/ (made up in Google's documented shape; see its README).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(24);

insert into import_runs (id, provider) overriding system value values (20, 'google_books'), (21, 'open_library');

-- Dune has an Open Library description and cover but no page count; Fourth Wing has nothing yet; Jane Eyre is
-- complete; the Hobbit has no ISBN, so Google can't be asked.
insert into works (id, slug, title, genre_id, description, launch_set) values
  ('f0000000-0000-0000-0000-000000000001', 'dune', 'Dune', 'sciFi', 'Set on Arrakis.', false),
  ('f0000000-0000-0000-0000-000000000002', 'fourth-wing', 'Fourth Wing', 'romantasy', null, true),
  ('f0000000-0000-0000-0000-000000000003', 'jane-eyre', 'Jane Eyre', 'literary', 'An orphan.', false),
  ('f0000000-0000-0000-0000-000000000004', 'the-hobbit', 'The Hobbit', 'fantasy', null, false);
insert into editions (id, work_id, isbn13, ol_edition_key, publisher, published_date, page_count, ol_cover_id) values
  ('f1000000-0000-0000-0000-000000000001', 'f0000000-0000-0000-0000-000000000001', '9780441172719', 'OL22597282M',
   'Ace Books', '1987', null, 15166231),
  ('f1000000-0000-0000-0000-000000000002', 'f0000000-0000-0000-0000-000000000002', '9781649374042', null,
   null, null, null, null),
  ('f1000000-0000-0000-0000-000000000003', 'f0000000-0000-0000-0000-000000000003', '9780306406157', null,
   'Smith, Elder', '1847', 400, 8235363),
  ('f1000000-0000-0000-0000-000000000004', 'f0000000-0000-0000-0000-000000000004', null, 'OL1M',
   null, null, null, null);

-- ---------------------------------------------------------------------------------------------------------------
-- Where descriptions came from
-- ---------------------------------------------------------------------------------------------------------------

select is((select description_source from works where slug = 'dune'), 'open_library',
  'a description written without a source is Open Library''s (the import predates the column)');
select is((select description_source from works where slug = 'fourth-wing'), null, 'no description, no source');
update works set description_source = 'google_books' where slug = 'fourth-wing';
select is((select description_source from works where slug = 'fourth-wing'), null,
  'a source with no description is cleared, never left dangling');

-- ---------------------------------------------------------------------------------------------------------------
-- What has gaps
-- ---------------------------------------------------------------------------------------------------------------

select results_eq($$ select isbn13, needs_description, needs_cover, needs_details from google_books_gaps(10) $$,
  $$ values ('9781649374042', true, true, true), ('9780441172719', false, false, true) $$,
  'launch set first; complete books and books without an ISBN are left out');

-- ---------------------------------------------------------------------------------------------------------------
-- Filling
-- ---------------------------------------------------------------------------------------------------------------

select is(fill_from_google_books(20, '9781649374042', $${
  "id": "TEST-volume-fw", "publisher": "Test Publisher", "published_date": "2023-05-02", "page_count": 517,
  "description": "A test description.",
  "cover_url": "https://books.google.com/books/content?id=TEST-volume-fw&printsec=frontcover&img=1&zoom=1",
  "raw": { "id": "TEST-volume-fw" } }$$),
  $${ "slug": "fourth-wing", "filled": ["publisher", "published_date", "page_count", "cover", "description"] }$$::jsonb,
  'an empty book is filled and the response says what was filled');
select is((select description_source from works where slug = 'fourth-wing'), 'google_books',
  'a Google description is credited to Google Books');
select is((select first_published_year from works where slug = 'fourth-wing'), null,
  'an edition date never becomes the first-publication year');
select is((select google_cover_url from catalog_books where id = 'fourth-wing'),
  'https://books.google.com/books/content?id=TEST-volume-fw&printsec=frontcover&img=1&zoom=1',
  'the app gets Google''s cover when no edition has an Open Library one');
select is((select description_source from catalog_books where id = 'fourth-wing'), 'google_books',
  'the app gets the description''s source');
select ok(exists (select 1 from source_records where provider = 'google_books' and external_id = 'TEST-volume-fw'
                    and edition_id = 'f1000000-0000-0000-0000-000000000002'), 'the raw record is kept');

select is(fill_from_google_books(20, '9780441172719', $${
  "id": "TEST-volume-1", "publisher": "Test Publisher", "published_date": "1990-09-01", "page_count": 535,
  "description": "A different description.",
  "cover_url": "https://books.google.com/books/content?id=TEST-volume-1&img=1", "raw": { "id": "TEST-volume-1" } }$$),
  $${ "slug": "dune", "filled": ["page_count"] }$$::jsonb, 'only the gaps are filled');
select results_eq($$ select publisher, published_date, page_count from editions where isbn13 = '9780441172719' $$,
  $$ values ('Ace Books', '1987', 535) $$, 'what Open Library gave stays');
select results_eq($$ select description, description_source::text from works where slug = 'dune' $$,
  $$ values ('Set on Arrakis.', 'open_library') $$, 'an existing description is never replaced');
select is((select google_cover_url from catalog_books where id = 'dune'), null,
  'Open Library''s cover wins: the app gets no Google cover for Dune');
select is((select cover_id from catalog_books where id = 'dune'), 15166231, 'and still gets the Open Library cover');

select is(fill_from_google_books(20, '9780306406157', null), $${ "slug": "jane-eyre", "not_found": true }$$::jsonb,
  'Google having nothing is recorded, not an error');
select isnt((select google_checked_at from editions where isbn13 = '9780306406157'), null,
  'and the edition is marked as asked');
select is((select records_seen from import_runs where id = 20), 3, 'the run counts every edition asked about');
select is_empty($$ select isbn13 from google_books_gaps(10) $$, 'editions asked about in the last 30 days wait');

-- ---------------------------------------------------------------------------------------------------------------
-- Refusals
-- ---------------------------------------------------------------------------------------------------------------

select throws_ok($$ select fill_from_google_books(21, '9781649374042', null) $$, '22023', null,
  'only a running Google Books run fills');
select throws_ok($$ select fill_from_google_books(20, '9781234567897', null) $$, '22023', null,
  'Google Books never creates a book');
select throws_ok($$ select fill_from_google_books(20, '9781649374042', '{"id": "TEST-other", "raw": {}}') $$,
  '23505', null, 'an edition matched to one volume is not matched to another');
select throws_ok($$ select fill_from_google_books(20, '9780306406157', '{"id": "TEST-volume-1", "raw": {}}') $$,
  '23505', null, 'one volume never belongs to two editions');

set local role anon;
select throws_ok($$ select fill_from_google_books(20, '9781649374042', null) $$, '42501', null,
  'a guest cannot fill');
reset role;

select * from finish();
rollback;
