-- Fern & Fiction catalog schema (Phase 3).
--
-- Principles this schema enforces rather than trusts:
--   1. Honest data: every work must be backed by at least one provider record (Open Library or Google Books)
--      by the end of the transaction that creates it. Nothing is typed in from memory.
--   2. Unknown is not "none": spice and warnings are NULL until a person reviews them. A reviewed work with no
--      warnings has warnings_reviewed_at set and no work_warnings rows; the app shows "None noted" only then.
--   3. Guests first: catalog tables are readable by anon. Nobody but the service role (Edge Functions, Studio)
--      writes. Provider payloads and import runs are not readable by app users at all.
--   4. Duplicates are refused by the database: one row per ISBN-13, per Open Library key, per Google Books id.
--
-- Search folds case and accents the way the app does (Catalog.searchKey): "bronte" finds "Brontë", "strasse"
-- finds "Straße", and "fi" finds the ligature "ﬁ". unaccent's rules cover ß -> ss and the ligatures.

create extension if not exists unaccent with schema extensions;
create extension if not exists pg_trgm with schema extensions;

-- ---------------------------------------------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------------------------------------------

-- Case- and accent-folded text for matching and reader order. Declared immutable so generated columns and
-- indexes can use it; the unaccent dictionary is fixed for the life of the database.
create function public.fold(t text) returns text
language sql immutable strict parallel safe
set search_path = ''
as $$ select lower(extensions.unaccent('extensions.unaccent'::regdictionary, t)) $$;

-- A real ISBN-13: 978/979 prefix, 13 digits, valid check digit.
create function public.is_valid_isbn13(isbn text) returns boolean
language sql immutable strict parallel safe
set search_path = ''
as $$
  -- CASE, not AND: Postgres may evaluate either side of AND first, and the digit sum must never see non-digits.
  select case
           when isbn !~ '^97[89][0-9]{10}$' then false
           else (select sum(substr(isbn, i, 1)::int * case when i % 2 = 1 then 1 else 3 end) % 10 = 0
                   from generate_series(1, 13) as i)
         end
$$;

create function public.touch_updated_at() returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end
$$;

create type public.provider as enum ('open_library', 'google_books');
create type public.tag_kind as enum ('subgenre', 'mood', 'trope');

-- ---------------------------------------------------------------------------------------------------------------
-- Taxonomy: one genre per cottage. Ids match the app's `Genre` raw values.
-- ---------------------------------------------------------------------------------------------------------------

create table public.genres (
  id       text primary key check (id ~ '^[a-z][A-Za-z]*$'),
  name     text not null unique check (btrim(name) <> ''),
  position smallint not null unique check (position > 0)
);

insert into public.genres (id, name, position) values
  ('romance',    'Romance',            1),
  ('romantasy',  'Romantasy',          2),
  ('fantasy',    'Fantasy',            3),
  ('mystery',    'Mystery & Thriller', 4),
  ('sciFi',      'Science Fiction',    5),
  ('literary',   'Literary',           6),
  ('horror',     'Horror',             7),
  ('historical', 'Historical',         8),
  ('youngAdult', 'Young Adult',        9);

-- Sub-genres, moods and tropes. The vocabulary is curated; none is seeded here.
create table public.tags (
  id   text primary key check (id ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  kind public.tag_kind not null,
  name text not null check (btrim(name) <> ''),
  unique (kind, name)
);

-- Content-warning vocabulary. Curated by admins; none is seeded here.
create table public.content_warnings (
  id          text primary key check (id ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  name        text not null unique check (btrim(name) <> ''),
  description text
);

-- ---------------------------------------------------------------------------------------------------------------
-- Catalog
-- ---------------------------------------------------------------------------------------------------------------

create table public.authors (
  id            uuid primary key default gen_random_uuid(),
  name          text not null check (name = btrim(name) and name <> ''),
  search_name   text generated always as (public.fold(name)) stored,
  ol_author_key text unique check (ol_author_key ~ '^OL[0-9]+A$'),
  created_at    timestamptz not null default now()
);

-- A work is the book a reader thinks of ("Dune"); editions are its printings.
create table public.works (
  id                   uuid primary key default gen_random_uuid(),
  slug                 text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  title                text not null check (title = btrim(title) and title <> ''),
  subtitle             text check (subtitle = btrim(subtitle) and subtitle <> ''),
  search_title         text generated always as (public.fold(title)) stored,
  -- NULL when no provider gives a year; never guessed.
  first_published_year smallint check (first_published_year between 1 and 2100),
  genre_id             text not null references public.genres (id),
  description          text,
  ol_work_key          text unique check (ol_work_key ~ '^OL[0-9]+W$'),
  -- 0 none .. 4 explicit, matching the app's SpiceLevel. NULL means not yet reviewed, never "none".
  spice                smallint check (spice between 0 and 4),
  spice_reviewed_at    timestamptz,
  -- NULL means warnings not yet reviewed. Set with no work_warnings rows means "None noted".
  warnings_reviewed_at timestamptz,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  constraint spice_has_review check ((spice is null) = (spice_reviewed_at is null))
);

create trigger works_touch_updated_at before update on public.works
for each row execute function public.touch_updated_at();

create table public.work_authors (
  work_id   uuid not null references public.works (id) on delete cascade,
  author_id uuid not null references public.authors (id) on delete restrict,
  position  smallint not null check (position > 0),
  primary key (work_id, author_id),
  unique (work_id, position)
);

create table public.editions (
  id              uuid primary key default gen_random_uuid(),
  work_id         uuid not null references public.works (id) on delete cascade,
  isbn13          text unique check (public.is_valid_isbn13(isbn13)),
  ol_edition_key  text unique check (ol_edition_key ~ '^OL[0-9]+M$'),
  google_books_id text unique check (btrim(google_books_id) <> ''),
  title           text,
  publisher       text,
  -- Providers give "2015", "May 2015" or "2015-05-05"; kept as given.
  published_date  text,
  page_count      integer check (page_count > 0),
  language        text,
  ol_cover_id     integer check (ol_cover_id > 0),
  created_at      timestamptz not null default now(),
  constraint edition_is_identified
    check (isbn13 is not null or ol_edition_key is not null or google_books_id is not null)
);

create table public.work_tags (
  work_id uuid not null references public.works (id) on delete cascade,
  tag_id  text not null references public.tags (id) on delete cascade,
  primary key (work_id, tag_id)
);

create table public.work_warnings (
  work_id    uuid not null references public.works (id) on delete cascade,
  warning_id text not null references public.content_warnings (id) on delete restrict,
  primary key (work_id, warning_id)
);

-- A warning can only be recorded on a work whose warnings have been reviewed, and a review cannot be withdrawn
-- while warnings are recorded: otherwise "not reviewed" and a list of warnings could show at the same time.
create function public.check_warning_review() returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_table_name = 'work_warnings' then
    if not exists (select 1 from public.works w
                   where w.id = new.work_id and w.warnings_reviewed_at is not null) then
      raise exception 'work % has no warnings review: set warnings_reviewed_at first', new.work_id
        using errcode = '23514';
    end if;
  elsif new.warnings_reviewed_at is null
        and exists (select 1 from public.work_warnings ww where ww.work_id = new.id) then
    raise exception 'work % still has warnings: remove them before clearing the review', new.id
      using errcode = '23514';
  end if;
  return new;
end
$$;

create trigger work_warnings_need_review before insert or update on public.work_warnings
for each row execute function public.check_warning_review();

create trigger works_keep_warning_review before update of warnings_reviewed_at on public.works
for each row execute function public.check_warning_review();

-- ---------------------------------------------------------------------------------------------------------------
-- Provenance: where every row came from
-- ---------------------------------------------------------------------------------------------------------------

create table public.import_runs (
  id                bigint generated always as identity primary key,
  provider          public.provider not null,
  started_at        timestamptz not null default now(),
  finished_at       timestamptz,
  status            text not null default 'running' check (status in ('running', 'succeeded', 'failed')),
  records_seen      integer not null default 0 check (records_seen >= 0),
  works_created     integer not null default 0 check (works_created >= 0),
  editions_created  integer not null default 0 check (editions_created >= 0),
  duplicates_merged integer not null default 0 check (duplicates_merged >= 0),
  error             text,
  constraint finished_when_done check ((status = 'running') = (finished_at is null)),
  constraint error_only_on_failure check ((error is not null) = (status = 'failed'))
);

-- The raw provider record each work or edition was built from. One row per provider id, so re-importing the
-- same record updates it instead of making a second book.
create table public.source_records (
  id            bigint generated always as identity primary key,
  provider      public.provider not null,
  external_id   text not null check (btrim(external_id) <> ''),
  work_id       uuid references public.works (id) on delete cascade,
  edition_id    uuid references public.editions (id) on delete cascade,
  import_run_id bigint references public.import_runs (id) on delete set null,
  payload       jsonb not null,
  fetched_at    timestamptz not null default now(),
  unique (provider, external_id),
  constraint source_names_a_row check (work_id is not null or edition_id is not null)
);

create index source_records_work_id on public.source_records (work_id);
create index source_records_edition_id on public.source_records (edition_id);
create index source_records_import_run_id on public.source_records (import_run_id);

-- No made-up books: by commit, a new work must have a provider record, on itself or on one of its editions.
create function public.require_provider_record() returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if exists (select 1 from public.works w where w.id = new.id)
     and not exists (select 1
                       from public.source_records s
                       left join public.editions e on e.id = s.edition_id
                      where s.work_id = new.id or e.work_id = new.id) then
    raise exception 'work % (%) has no provider record: every book must come from Open Library or Google Books',
      new.slug, new.id
      using errcode = '23514';
  end if;
  return null;
end
$$;

create constraint trigger works_need_provider_record after insert on public.works
deferrable initially deferred
for each row execute function public.require_provider_record();

-- ---------------------------------------------------------------------------------------------------------------
-- Indexes
-- ---------------------------------------------------------------------------------------------------------------

create index works_genre_id on public.works (genre_id);
create index works_search_title_trgm on public.works using gin (search_title extensions.gin_trgm_ops);
create index authors_search_name_trgm on public.authors using gin (search_name extensions.gin_trgm_ops);
create index work_authors_author_id on public.work_authors (author_id);
create index editions_work_id on public.editions (work_id);
create index work_tags_tag_id on public.work_tags (tag_id);
create index work_warnings_warning_id on public.work_warnings (warning_id);

-- ---------------------------------------------------------------------------------------------------------------
-- What the app reads. Columns match the app's `Book` JSON (id is the slug), so rows decode without mapping.
-- ---------------------------------------------------------------------------------------------------------------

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

-- Substring search on folded title or author, in reader order: folded title, then exact title, then id, each
-- compared code point by code point (collation "C"), the same strict total order as the app's ReaderSortKey.
-- A blank query returns the whole catalog. % and _ in the query are matched literally.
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
   order by b.search_title collate "C", b.title collate "C", b.id collate "C"
$$;

-- For admins: works that look like the same book under two rows (same folded title and first author).
create view public.possible_duplicate_works with (security_invoker = true) as
select a.slug as slug, b.slug as other_slug, a.title, au.name as author
  from public.works a
  join public.works b on b.search_title = a.search_title and a.id < b.id
  join public.work_authors wa on wa.work_id = a.id and wa.position = 1
  join public.work_authors wb on wb.work_id = b.id and wb.position = 1 and wb.author_id = wa.author_id
  join public.authors au on au.id = wa.author_id;

-- ---------------------------------------------------------------------------------------------------------------
-- Access: guests read the catalog; only the service role writes. Provenance is service-role only.
-- ---------------------------------------------------------------------------------------------------------------

alter table public.genres           enable row level security;
alter table public.tags             enable row level security;
alter table public.content_warnings enable row level security;
alter table public.authors          enable row level security;
alter table public.works            enable row level security;
alter table public.work_authors     enable row level security;
alter table public.editions         enable row level security;
alter table public.work_tags        enable row level security;
alter table public.work_warnings    enable row level security;
alter table public.import_runs      enable row level security;
alter table public.source_records   enable row level security;

create policy "Anyone can read genres"           on public.genres           for select to anon, authenticated using (true);
create policy "Anyone can read tags"             on public.tags             for select to anon, authenticated using (true);
create policy "Anyone can read content warnings" on public.content_warnings for select to anon, authenticated using (true);
create policy "Anyone can read authors"          on public.authors          for select to anon, authenticated using (true);
create policy "Anyone can read works"            on public.works            for select to anon, authenticated using (true);
create policy "Anyone can read work authors"     on public.work_authors     for select to anon, authenticated using (true);
create policy "Anyone can read editions"         on public.editions         for select to anon, authenticated using (true);
create policy "Anyone can read work tags"        on public.work_tags        for select to anon, authenticated using (true);
create policy "Anyone can read work warnings"    on public.work_warnings    for select to anon, authenticated using (true);

-- Belt and braces: app roles get no write privileges at all, so a policy added by mistake later can't open writes.
revoke insert, update, delete, truncate on
  public.genres, public.tags, public.content_warnings, public.authors, public.works, public.work_authors,
  public.editions, public.work_tags, public.work_warnings
from anon, authenticated;

revoke all on public.import_runs, public.source_records, public.possible_duplicate_works from anon, authenticated;
revoke all on public.catalog_books from anon, authenticated;
grant select on public.catalog_books to anon, authenticated;

revoke execute on function public.touch_updated_at(), public.check_warning_review(), public.require_provider_record()
from public, anon, authenticated;
