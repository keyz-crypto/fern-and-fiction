-- Google Books gap filling (14 Dec 2026).
--
-- The fill-from-google-books Edge Function looks up editions we already hold, by ISBN-13, and hands what Google Books
-- says to fill_from_google_books below. It never creates a book: Open Library imports books, Google Books only fills
-- gaps, and nothing already stored is overwritten. Curated fields (cottages, spice, warnings, audience) are never
-- touched.
--
-- What Google Books can fill: an edition's publisher, date and page count, a cover when Open Library has none, and
-- a description when the work has none. It cannot fill a work's first-publication year: Google gives the date of the
-- edition it holds (a 2019 reprint of Dune says 2019), and that is not when the book first came out.
--
-- Descriptions now say where they came from, so the book page credits the right site.

-- ---------------------------------------------------------------------------------------------------------------
-- Where a description came from
-- ---------------------------------------------------------------------------------------------------------------

alter table public.works add column description_source public.provider;
update public.works set description_source = 'open_library' where description is not null;
alter table public.works add constraint description_has_source
  check ((description is null) = (description_source is null));

-- The Open Library import predates this column and sets descriptions without naming a source; anything else that
-- writes a description names its own. So a description arriving with no source is Open Library's, and a cleared
-- description clears its source.
create function public.default_description_source() returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.description is null then
    new.description_source := null;
  elsif new.description_source is null then
    new.description_source := 'open_library';
  end if;
  return new;
end
$$;

create trigger works_description_source before insert or update of description, description_source on public.works
for each row execute function public.default_description_source();

-- ---------------------------------------------------------------------------------------------------------------
-- Google Books on editions
-- ---------------------------------------------------------------------------------------------------------------

alter table public.editions
  -- Google's cover for this edition, kept only as Google gives it (https, books.google.com).
  add column google_cover_url  text check (google_cover_url ~ '^https://books\.google\.com/books/'),
  -- When Google Books was last asked about this edition, found or not, so a missing book isn't asked about daily.
  add column google_checked_at timestamptz;

revoke execute on function public.default_description_source() from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------
-- What still has gaps
-- ---------------------------------------------------------------------------------------------------------------

-- Editions with an ISBN-13 whose book still misses something Google Books could fill, launch set first, skipping
-- those asked about in the last 30 days.
create function public.google_books_gaps(p_limit integer default 25)
returns table (isbn13 text, slug text, needs_description boolean, needs_cover boolean, needs_details boolean)
language sql stable
set search_path = ''
as $$
  select e.isbn13,
         w.slug,
         w.description is null,
         not exists (select 1 from public.editions x
                      where x.work_id = w.id and (x.ol_cover_id is not null or x.google_cover_url is not null)),
         e.publisher is null or e.published_date is null or e.page_count is null
    from public.editions e
    join public.works w on w.id = e.work_id
   where e.isbn13 is not null
     and (e.google_checked_at is null or e.google_checked_at < now() - interval '30 days')
     and (w.description is null
          or e.publisher is null or e.published_date is null or e.page_count is null
          or not exists (select 1 from public.editions x
                          where x.work_id = w.id and (x.ol_cover_id is not null or x.google_cover_url is not null)))
   order by w.launch_set desc, e.created_at, e.id
   limit least(greatest(coalesce(p_limit, 25), 1), 40)
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- Filling
-- ---------------------------------------------------------------------------------------------------------------

-- p_volume, as map.ts builds it, or NULL when Google Books has no volume with exactly this ISBN-13:
--   { "id": "zyTCAlFPjgYC", "publisher": "Ace", "published_date": "1990", "page_count": 535,
--     "description": "...", "cover_url": "https://books.google.com/books/content?id=...", "raw": {...} }
-- Missing values are JSON null. Returns { slug, filled: [...] } naming what was filled, or { slug, not_found: true }.
create function public.fill_from_google_books(p_run_id bigint, p_isbn13 text, p_volume jsonb) returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  v_edition public.editions;
  v_work    public.works;
  v_id      text := p_volume ->> 'id';
  v_filled  text[] := '{}';
begin
  if not exists (select 1 from public.import_runs r
                  where r.id = p_run_id and r.status = 'running' and r.provider = 'google_books') then
    raise exception 'import run % is not a running Google Books run', p_run_id using errcode = '22023';
  end if;

  select * into v_edition from public.editions ed where ed.isbn13 = p_isbn13;
  if not found then
    raise exception 'no edition has ISBN %: Google Books only fills books we already hold', p_isbn13
      using errcode = '22023';
  end if;
  select * into v_work from public.works wk where wk.id = v_edition.work_id;

  update public.import_runs r set records_seen = r.records_seen + 1 where r.id = p_run_id;

  if p_volume is null then
    update public.editions ed set google_checked_at = now() where ed.id = v_edition.id;
    return jsonb_build_object('slug', v_work.slug, 'not_found', true);
  end if;
  if v_id is null or p_volume -> 'raw' is null then
    raise exception 'a Google Books volume needs its id and raw record' using errcode = '22023';
  end if;
  if v_edition.google_books_id is not null and v_edition.google_books_id <> v_id then
    raise exception 'ISBN % is already matched to Google Books volume %, not %', p_isbn13, v_edition.google_books_id, v_id
      using errcode = '23505';
  end if;
  if exists (select 1 from public.editions ed where ed.google_books_id = v_id and ed.id <> v_edition.id) then
    raise exception 'Google Books volume % already belongs to another edition', v_id using errcode = '23505';
  end if;

  if v_edition.publisher is null and p_volume ->> 'publisher' is not null then v_filled := array_append(v_filled, 'publisher'); end if;
  if v_edition.published_date is null and p_volume ->> 'published_date' is not null then
    v_filled := array_append(v_filled, 'published_date');
  end if;
  if v_edition.page_count is null and p_volume ->> 'page_count' is not null then v_filled := array_append(v_filled, 'page_count'); end if;
  if v_edition.google_cover_url is null and p_volume ->> 'cover_url' is not null
     and not exists (select 1 from public.editions x where x.work_id = v_work.id and x.ol_cover_id is not null) then
    v_filled := array_append(v_filled, 'cover');
  end if;

  update public.editions ed set
    google_books_id   = v_id,
    publisher         = coalesce(ed.publisher, p_volume ->> 'publisher'),
    published_date    = coalesce(ed.published_date, p_volume ->> 'published_date'),
    page_count        = coalesce(ed.page_count, (p_volume ->> 'page_count')::integer),
    google_cover_url  = coalesce(ed.google_cover_url, p_volume ->> 'cover_url'),
    google_checked_at = now()
  where ed.id = v_edition.id;

  if v_work.description is null and p_volume ->> 'description' is not null then
    update public.works wk set description = p_volume ->> 'description', description_source = 'google_books'
     where wk.id = v_work.id;
    v_filled := array_append(v_filled, 'description');
  end if;

  -- Keep the raw record. Re-filling replaces it, so it shows what Google Books says now.
  insert into public.source_records (provider, external_id, edition_id, import_run_id, payload)
  values ('google_books', v_id, v_edition.id, p_run_id, p_volume -> 'raw')
  on conflict (provider, external_id) do update
    set edition_id = excluded.edition_id, import_run_id = excluded.import_run_id, payload = excluded.payload,
        fetched_at = now();

  return jsonb_build_object('slug', v_work.slug, 'filled', to_jsonb(v_filled));
end
$$;

-- Only the service role (the Edge Function) fills.
revoke execute on function public.google_books_gaps(integer), public.fill_from_google_books(bigint, text, jsonb)
  from public, anon, authenticated;
grant execute on function public.google_books_gaps(integer), public.fill_from_google_books(bigint, text, jsonb)
  to service_role;

-- ---------------------------------------------------------------------------------------------------------------
-- What the app reads: the cover falls back to Google's, and the description names its source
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
  w.search_title,
  -- Added 14 Dec 2026, after the columns above so the app's older column list still reads.
  w.description_source,
  -- Google's cover, only when no edition has an Open Library one.
  case when exists (select 1 from public.editions e where e.work_id = w.id and e.ol_cover_id is not null) then null
       else (select e.google_cover_url
               from public.editions e
              where e.work_id = w.id and e.google_cover_url is not null
              order by e.isbn13 is null, e.created_at, e.id
              limit 1)
  end                    as google_cover_url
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
