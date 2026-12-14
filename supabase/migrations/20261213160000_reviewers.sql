-- Reviewers (13 Dec 2026).
--
-- People the owner names review spice, content warnings and audience from the review page (admin/review.html),
-- signed in with Supabase Auth. They write only through review_book, which records who reviewed what and when;
-- they get no table writes at all. Add a reviewer in Studio's SQL editor:
--   insert into public.reviewers (user_id) select id from auth.users where email = 'name@example.com';

create table public.reviewers (
  user_id  uuid primary key references auth.users (id) on delete cascade,
  added_at timestamptz not null default now()
);

alter table public.reviewers enable row level security;
-- A signed-in person can see whether they are a reviewer, and nothing about anyone else.
create policy "Reviewers see themselves" on public.reviewers
  for select to authenticated using (user_id = (select auth.uid()));
revoke insert, update, delete, truncate on public.reviewers from anon, authenticated;
revoke all on public.reviewers from anon;

-- True when the signed-in person is a reviewer.
create function public.is_reviewer() returns boolean
language sql stable security definer
set search_path = ''
as $$ select exists (select 1 from public.reviewers r where r.user_id = (select auth.uid())) $$;

create function public.require_reviewer() returns void
language plpgsql stable security definer
set search_path = ''
as $$
begin
  if not public.is_reviewer() then
    raise exception 'only reviewers can do this' using errcode = '42501';
  end if;
end
$$;

-- Books with their review state: launch set first, then by cottage and title. p_open_only: only books that still
-- need a person (spice, warnings or audience not yet reviewed).
create function public.review_list(p_open_only boolean default true)
returns table (
  slug           text,
  title          text,
  author         text,
  genre_id       text,
  launch_set     boolean,
  spice          smallint,
  warning_ids    text[],
  audience       public.audience,
  needs_spice    boolean,
  needs_warnings boolean,
  needs_audience boolean
)
language plpgsql stable security definer
set search_path = ''
as $$
begin
  perform public.require_reviewer();
  return query
  select w.slug,
         w.title,
         (select string_agg(a.name, ', ' order by wa.position)
            from public.work_authors wa join public.authors a on a.id = wa.author_id
           where wa.work_id = w.id),
         w.genre_id,
         w.launch_set,
         w.spice,
         case when w.warnings_reviewed_at is null then null
              else coalesce((select array_agg(ww.warning_id order by ww.warning_id)
                               from public.work_warnings ww where ww.work_id = w.id), '{}') end,
         w.audience,
         w.spice_reviewed_at is null,
         w.warnings_reviewed_at is null,
         w.audience is null
    from public.works w
    join public.genres g on g.id = w.genre_id
   where not p_open_only
      or w.spice_reviewed_at is null or w.warnings_reviewed_at is null or w.audience is null
   order by w.launch_set desc, g.position, w.search_title collate "C", w.slug collate "C";
end
$$;

-- Records a review. A NULL argument leaves that part as it is, so a reviewer can do spice now and warnings later.
-- p_warning_ids is the whole list: '{}' records "None noted"; ids not in content_warnings are refused.
create function public.review_book(
  p_slug        text,
  p_spice       smallint default null,
  p_warning_ids text[] default null,
  p_audience    public.audience default null
) returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_work_id uuid;
  v_me      uuid := (select auth.uid());
begin
  perform public.require_reviewer();
  select w.id into v_work_id from public.works w where w.slug = p_slug;
  if v_work_id is null then
    raise exception 'no book %', p_slug using errcode = 'P0002';
  end if;

  if p_spice is not null then
    update public.works
       set spice = p_spice, spice_reviewed_at = now(), spice_reviewed_by = v_me
     where id = v_work_id;
  end if;

  if p_warning_ids is not null then
    -- The review first: a warning can only be recorded on a reviewed work.
    update public.works set warnings_reviewed_at = now(), warnings_reviewed_by = v_me where id = v_work_id;
    delete from public.work_warnings ww where ww.work_id = v_work_id and ww.warning_id <> all (p_warning_ids);
    insert into public.work_warnings (work_id, warning_id)
    select v_work_id, unnest(p_warning_ids)
    on conflict do nothing;
  end if;

  if p_audience is not null then
    update public.works set audience = p_audience where id = v_work_id;
  end if;
end
$$;

revoke execute on function public.is_reviewer(), public.require_reviewer(), public.review_list(boolean),
  public.review_book(text, smallint, text[], public.audience) from public, anon;
grant execute on function public.is_reviewer(), public.review_list(boolean),
  public.review_book(text, smallint, text[], public.audience) to authenticated;
revoke execute on function public.require_reviewer() from authenticated;
