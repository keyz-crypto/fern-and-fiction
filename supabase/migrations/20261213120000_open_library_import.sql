-- Open Library import (13 Dec 2026).
--
-- The import-open-library Edge Function fetches an edition, its work and its authors from Open Library, maps them
-- (supabase/functions/import-open-library/map.ts) and hands each book to import_open_library_book below, one call
-- (one transaction) per book. All matching and merging happens here, so the database's rules decide it:
--
--   1. A book is found by its Open Library work key, else through an edition we already hold (same edition key or
--      ISBN-13). Found means merged: nothing is created twice.
--   2. Imports fill gaps and never overwrite: a year, description or publisher already stored stays. Curated fields
--      (home cottage, spice, warnings, audience, launch set) are never touched.
--   3. Asking for a book in a second cottage adds that cottage to work_other_genres; the home cottage stays.
--   4. Every work and edition written gets its raw provider record in source_records, in the same transaction, so
--      works_need_provider_record holds at commit.

-- URL-safe slug from folded text: "Muad'Dib" -> "muad-dib". NULL when nothing Latin is left ("東京").
create function public.slugify(t text) returns text
language sql immutable strict parallel safe
set search_path = ''
as $$ select nullif(btrim(regexp_replace(public.fold(t), '[^a-z0-9]+', '-', 'g'), '-'), '') $$;

-- p_book, as map.ts builds it:
--   { "work":    { "key": "OL893414W", "title": "Dune", "subtitle": null, "first_published_year": null,
--                  "description": "..." },
--     "edition": { "key": "OL22597282M", "isbn13": "9780441172719", "title": "Dune", "publisher": "Ace Books",
--                  "published_date": "1987", "page_count": 535, "language": "eng", "cover_id": 15166231 },
--     "authors": [ { "key": "OL79034A", "name": "Frank Herbert" } ],
--     "raw":     { "edition": {...}, "work": {...}, "authors": [...] } }
-- Missing values are JSON null. Returns { slug, work_created, edition_created }.
create function public.import_open_library_book(p_run_id bigint, p_genre text, p_book jsonb) returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  w                 jsonb := p_book -> 'work';
  e                 jsonb := p_book -> 'edition';
  v_work_key        text  := w ->> 'key';
  v_edition_key     text  := e ->> 'key';
  v_isbn            text  := e ->> 'isbn13';
  v_first_author    text  := p_book -> 'authors' -> 0 ->> 'name';
  v_work_id         uuid;
  v_edition_id      uuid;
  v_edition_work    uuid;
  v_editions_found  integer;
  v_home_genre      text;
  v_author_id       uuid;
  v_base            text;
  v_slug            text;
  v_n               integer := 1;
  v_work_created    boolean := false;
  v_edition_created boolean := false;
  a                 record;
begin
  if not exists (select 1 from public.import_runs r
                  where r.id = p_run_id and r.status = 'running' and r.provider = 'open_library') then
    raise exception 'import run % is not a running Open Library run', p_run_id using errcode = '22023';
  end if;
  if v_work_key is null or v_edition_key is null or p_book -> 'raw' is null then
    raise exception 'a book needs an Open Library work key, an edition key and its raw records'
      using errcode = '22023';
  end if;

  -- 1. Find the book: by work key, else through an edition we already hold.
  select wk.id into v_work_id from public.works wk where wk.ol_work_key = v_work_key;

  select count(*) into v_editions_found
    from public.editions ed
   where ed.ol_edition_key = v_edition_key or ed.isbn13 = v_isbn;
  if v_editions_found > 1 then
    raise exception 'edition % and ISBN % are held as two different editions', v_edition_key, v_isbn
      using errcode = '23505';
  end if;
  select ed.id, ed.work_id into v_edition_id, v_edition_work
    from public.editions ed
   where ed.ol_edition_key = v_edition_key or ed.isbn13 = v_isbn;

  if v_work_id is not null and v_edition_work is not null and v_edition_work <> v_work_id then
    raise exception 'edition % is held under a different work than %', v_edition_key, v_work_key
      using errcode = '23505';
  end if;
  v_work_id := coalesce(v_work_id, v_edition_work);

  -- 2. Create the work, or fill its gaps.
  if v_work_id is null then
    v_base := coalesce(public.slugify(w ->> 'title'), lower(v_work_key));
    v_slug := v_base;
    while exists (select 1 from public.works wk where wk.slug = v_slug) loop
      v_n := v_n + 1;
      v_slug := case when v_n = 2 and public.slugify(v_first_author) is not null
                     then v_base || '-' || public.slugify(v_first_author)
                     else v_base || '-' || v_n end;
    end loop;

    insert into public.works (slug, title, subtitle, first_published_year, genre_id, description, ol_work_key)
    values (v_slug, w ->> 'title', w ->> 'subtitle', (w ->> 'first_published_year')::smallint, p_genre,
            w ->> 'description', v_work_key)
    returning id into v_work_id;
    v_work_created := true;

    for a in select x.value as author, x.ordinality::smallint as pos
               from jsonb_array_elements(coalesce(p_book -> 'authors', '[]'::jsonb)) with ordinality as x
    loop
      insert into public.authors (name, ol_author_key) values (a.author ->> 'name', a.author ->> 'key')
      on conflict (ol_author_key) do nothing;
      select au.id into v_author_id from public.authors au where au.ol_author_key = a.author ->> 'key';
      insert into public.work_authors (work_id, author_id, position) values (v_work_id, v_author_id, a.pos)
      on conflict do nothing;
    end loop;
  else
    update public.works wk set
      subtitle             = coalesce(wk.subtitle, w ->> 'subtitle'),
      first_published_year = coalesce(wk.first_published_year, (w ->> 'first_published_year')::smallint),
      description          = coalesce(wk.description, w ->> 'description'),
      ol_work_key          = coalesce(wk.ol_work_key, v_work_key)
    where wk.id = v_work_id
    returning wk.slug, wk.genre_id into v_slug, v_home_genre;

    if p_genre <> v_home_genre then
      insert into public.work_other_genres (work_id, genre_id) values (v_work_id, p_genre) on conflict do nothing;
    end if;
  end if;

  -- 3. Create the edition, or fill its gaps.
  if v_edition_id is null then
    insert into public.editions (work_id, isbn13, ol_edition_key, title, publisher, published_date, page_count,
                                 language, ol_cover_id)
    values (v_work_id, v_isbn, v_edition_key, e ->> 'title', e ->> 'publisher', e ->> 'published_date',
            (e ->> 'page_count')::integer, e ->> 'language', (e ->> 'cover_id')::integer)
    returning id into v_edition_id;
    v_edition_created := true;
  else
    update public.editions ed set
      isbn13         = coalesce(ed.isbn13, v_isbn),
      ol_edition_key = coalesce(ed.ol_edition_key, v_edition_key),
      title          = coalesce(ed.title, e ->> 'title'),
      publisher      = coalesce(ed.publisher, e ->> 'publisher'),
      published_date = coalesce(ed.published_date, e ->> 'published_date'),
      page_count     = coalesce(ed.page_count, (e ->> 'page_count')::integer),
      language       = coalesce(ed.language, e ->> 'language'),
      ol_cover_id    = coalesce(ed.ol_cover_id, (e ->> 'cover_id')::integer)
    where ed.id = v_edition_id;
  end if;

  -- 4. Keep the raw records. Re-importing replaces them, so they show what Open Library says now.
  insert into public.source_records (provider, external_id, work_id, import_run_id, payload)
  values ('open_library', '/works/' || v_work_key, v_work_id, p_run_id,
          jsonb_build_object('work', p_book -> 'raw' -> 'work', 'authors', p_book -> 'raw' -> 'authors'))
  on conflict (provider, external_id) do update
    set work_id = excluded.work_id, import_run_id = excluded.import_run_id, payload = excluded.payload,
        fetched_at = now();

  insert into public.source_records (provider, external_id, edition_id, import_run_id, payload)
  values ('open_library', '/books/' || v_edition_key, v_edition_id, p_run_id,
          coalesce(p_book -> 'raw' -> 'edition', '{}'::jsonb))
  on conflict (provider, external_id) do update
    set edition_id = excluded.edition_id, import_run_id = excluded.import_run_id, payload = excluded.payload,
        fetched_at = now();

  update public.import_runs r set
    records_seen      = r.records_seen + 1,
    works_created     = r.works_created + v_work_created::integer,
    editions_created  = r.editions_created + v_edition_created::integer,
    duplicates_merged = r.duplicates_merged + (not v_work_created)::integer
  where r.id = p_run_id;

  return jsonb_build_object('slug', v_slug, 'work_created', v_work_created, 'edition_created', v_edition_created);
end
$$;

-- Only the service role (the Edge Function) imports.
revoke execute on function public.import_open_library_book(bigint, text, jsonb) from public, anon, authenticated;
grant execute on function public.import_open_library_book(bigint, text, jsonb) to service_role;
