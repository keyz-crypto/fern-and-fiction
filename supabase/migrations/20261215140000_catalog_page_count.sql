-- The quiz asks how long a book should be (QUIZ.md, approved 15 Dec 2026), so the catalog the app reads carries a
-- page count. Added as the view's last column, so older apps' column lists still read, and with `create or replace`
-- so its grants and search_books() stay as they are.
create or replace view public.catalog_books with (security_invoker = true) as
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
  end                    as google_cover_url,
  -- Added 15 Dec 2026 for the quiz's length question: the page count of the edition whose ISBN is shown, else of
  -- the first edition that has one. NULL: no page count known.
  (select e.page_count
     from public.editions e
    where e.work_id = w.id and e.page_count is not null
    order by e.isbn13 is null, e.created_at, e.id
    limit 1)             as page_count
from public.works w;
