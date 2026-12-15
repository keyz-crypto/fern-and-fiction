-- Page counts in the catalog (pgTAP): the app reads the shown edition's page count, a guest can read it, and a book
-- with no known page count says so with NULL, never a made-up number.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(4);

insert into import_runs (id, provider) overriding system value values (30, 'open_library');
select import_open_library_book(30, 'horror', $${
  "work":    { "key": "OL17351434W", "title": "Bird Box", "subtitle": null, "first_published_year": 2014,
               "description": null },
  "edition": { "key": "OL26386519M", "isbn13": "9780062259653", "title": "Bird Box", "publisher": "Ecco",
               "published_date": "2014", "page_count": 262, "language": "eng", "cover_id": null },
  "authors": [ { "key": "OL7400297A", "name": "Josh Malerman" } ],
  "raw":     { "edition": { "key": "/books/OL26386519M" }, "work": { "key": "/works/OL17351434W" },
               "authors": [ { "key": "/authors/OL7400297A" } ] }
}$$::jsonb);
select import_open_library_book(30, 'horror', $${
  "work":    { "key": "OL45804W", "title": "Carrie", "subtitle": null, "first_published_year": 1974,
               "description": null },
  "edition": { "key": "OL7280719M", "isbn13": "9780307743664", "title": "Carrie", "publisher": "Anchor",
               "published_date": "2011", "page_count": null, "language": "eng", "cover_id": null },
  "authors": [ { "key": "OL2162284A", "name": "Stephen King" } ],
  "raw":     { "edition": { "key": "/books/OL7280719M" }, "work": { "key": "/works/OL45804W" },
               "authors": [ { "key": "/authors/OL2162284A" } ] }
}$$::jsonb);

select has_column('public', 'catalog_books', 'page_count', 'the catalog carries a page count');

set local role anon;
select results_eq($$ select page_count from catalog_books where id = 'bird-box' $$, $$ values (262) $$,
  'a guest reads the edition''s page count');
select results_eq($$ select page_count from catalog_books where id = 'carrie' $$, $$ values (null::integer) $$,
  'no known page count is NULL');
select results_eq($$ select page_count from search_books('bird') $$, $$ values (262) $$,
  'search returns the page count too');
reset role;

select * from finish();
rollback;
