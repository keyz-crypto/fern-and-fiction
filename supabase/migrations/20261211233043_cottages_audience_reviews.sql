-- Cottages, audience and reviewing (11 Dec 2026).
--
-- 1. A book can stand in more than one cottage. works.genre_id stays its home cottage (trail sign, blaze);
--    work_other_genres lists the others. Fourth Wing: Romantasy, also Fantasy.
-- 2. Young Adult is an age group, not a genre: it leaves the cottages and becomes works.audience.
-- 3. Search also matches tag names, so readers can look for a mood or trope ("enemies to lovers").
-- 4. Reviews record who reviewed, and the launch set (the 150-300 books fully reviewed before launch) is
--    marked, with a review_queue for the reviewers.

-- ---------------------------------------------------------------------------------------------------------------
-- Young Adult becomes an audience
-- ---------------------------------------------------------------------------------------------------------------

create type public.audience as enum ('adult', 'young_adult');

alter table public.works add column audience public.audience; -- NULL: not checked yet

-- Fails if any work still lives in the YA cottage: give those works a genre and an audience first.
delete from public.genres where id = 'youngAdult';

-- ---------------------------------------------------------------------------------------------------------------
-- Other cottages
-- ---------------------------------------------------------------------------------------------------------------

create table public.work_other_genres (
  work_id  uuid not null references public.works (id) on delete cascade,
  genre_id text not null references public.genres (id),
  primary key (work_id, genre_id)
);

create index work_other_genres_genre_id on public.work_other_genres (genre_id);

alter table public.work_other_genres enable row level security;
create policy "Anyone can read other genres" on public.work_other_genres for select to anon, authenticated using (true);
revoke insert, update, delete, truncate on public.work_other_genres from anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------
-- Reviewing
-- ---------------------------------------------------------------------------------------------------------------

alter table public.works
  add column spice_reviewed_by    uuid references auth.users (id) on delete set null,
  add column warnings_reviewed_by uuid references auth.users (id) on delete set null,
  -- In the set of books fully reviewed before launch.
  add column launch_set           boolean not null default false;

create index works_launch_set on public.works (launch_set) where launch_set;

-- What still needs a person: launch-set books first, then by cottage and title. Service role only.
create view public.review_queue with (security_invoker = true) as
select w.slug,
       w.title,
       w.genre_id,
       w.launch_set,
       w.spice_reviewed_at is null    as needs_spice,
       w.warnings_reviewed_at is null as needs_warnings,
       w.audience is null             as needs_audience
  from public.works w
  join public.genres g on g.id = w.genre_id
 where w.spice_reviewed_at is null or w.warnings_reviewed_at is null or w.audience is null
 order by w.launch_set desc, g.position, w.search_title collate "C", w.slug collate "C";

revoke all on public.review_queue from anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------
-- The app's view and search, rebuilt with the new columns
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
  -- Other cottages in village order, never repeating the home one. Always a list, so the app can decode it.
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
  w.search_title
from public.works w;

revoke all on public.catalog_books from anon, authenticated;
grant select on public.catalog_books to anon, authenticated;

-- As before (title or author, folded, reader order, blank returns all), and now tag names too.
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
