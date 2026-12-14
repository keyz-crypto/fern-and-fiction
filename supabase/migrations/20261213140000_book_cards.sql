-- Book cards (13 Dec 2026).
--
-- 1. catalog_books gains what a book card and a book page show: the cover (Open Library cover id), the description,
--    and tag names, so the app can search moods and tropes on the device the way search_books does on the server.
-- 2. The import keeps the search document Open Library's first-publication year came from, beside the work record.

-- ---------------------------------------------------------------------------------------------------------------
-- What the app reads
-- ---------------------------------------------------------------------------------------------------------------

drop function public.search_books(text);
drop view public.catalog_books;

create view public.catalog_books with (security_invoker = true) as
select
  w.slug                 as id,
  w.title,
  (select string_agg(a.name, ', ' order by wa.position)
     from public.work_authors wa
     join public.authors a on a.id = wa.author_id
    where wa.work_id = w.id) as author,
  w.first_published_year as year,
  w.genre_id             as genre,
  coalesce((select array_agg(og.genre_id order by g.position)
              from public.work_other_genres og
              join public.genres g on g.id = og.genre_id
             where og.work_id = w.id and og.genre_id <> w.genre_id), '{}') as also_in,
  w.audience,
  (select e.isbn13
     from public.editions e
    where e.work_id = w.id and e.isbn13 is not null
    order by e.created_at, e.id
    limit 1)             as isbn13,
  w.spice,
  case when w.warnings_reviewed_at is null then null
       else coalesce((select array_agg(cw.name order by cw.name)
                        from public.work_warnings ww
                        join public.content_warnings cw on cw.id = ww.warning_id
                       where ww.work_id = w.id), '{}')
  end                    as warnings,
  -- The cover of the edition whose ISBN is shown, else the first edition that has one. NULL: no cover known.
  (select e.ol_cover_id
     from public.editions e
    where e.work_id = w.id and e.ol_cover_id is not null
    order by e.isbn13 is null, e.created_at, e.id
    limit 1)             as cover_id,
  w.description,
  -- Sub-genres, moods and tropes by name, always a list.
  coalesce((select array_agg(t.name order by t.kind, t.name)
              from public.work_tags wt
              join public.tags t on t.id = wt.tag_id
             where wt.work_id = w.id), '{}') as tags,
  w.search_title
from public.works w;

revoke all on public.catalog_books from anon, authenticated;
grant select on public.catalog_books to anon, authenticated;

-- Unchanged: title, author or tag name, folded, in reader order; a blank query returns everything.
create function public.search_books(q text) returns setof public.catalog_books
language sql stable
set search_path = ''
as $$
  with p as (
    select '%' || replace(replace(replace(public.fold(coalesce(q, '')), '\', '\\'), '%', '\%'), '_', '\_') || '%'
           as pattern
  )
  select b.*
    from public.catalog_books b, p
   where b.search_title like p.pattern
      or exists (select 1
                   from public.works w
                   join public.work_authors wa on wa.work_id = w.id
                   join public.authors a on a.id = wa.author_id
                  where w.slug = b.id and a.search_name like p.pattern)
      or exists (select 1
                   from public.works w
                   join public.work_tags wt on wt.work_id = w.id
                   join public.tags t on t.id = wt.tag_id
                  where w.slug = b.id and public.fold(t.name) like p.pattern)
   order by b.search_title collate "C", b.title collate "C", b.id collate "C"
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- Import: the work's provider record keeps the work, its authors and the search document (where the year came from)
-- ---------------------------------------------------------------------------------------------------------------

create or replace function public.import_open_library_book(p_run_id bigint, p_genre text, p_book jsonb) returns jsonb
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
          (p_book -> 'raw') - 'edition')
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

revoke execute on function public.import_open_library_book(bigint, text, jsonb) from public, anon, authenticated;
grant execute on function public.import_open_library_book(bigint, text, jsonb) to service_role;
