-- Table access, spelled out.
--
-- Hosted Supabase projects no longer give the anon and authenticated roles access to new tables by default; the
-- local stack (and so CI) still did. The earlier migrations leaned on that default, so on the hosted project guests
-- were refused even the catalog. From here on, access is granted by name only, locally and hosted alike, and
-- `privileges_test.sql` fails if any role can reach more (or less) than listed below.

-- Start from nothing, and stop new tables picking up the local default.
revoke all on all tables in schema public from anon, authenticated;
alter default privileges for role postgres in schema public revoke all on tables from anon, authenticated;

-- Guests and readers read the catalog. Row-level security still decides which rows.
grant select on
  public.genres, public.tags, public.content_warnings, public.authors, public.works, public.work_authors,
  public.editions, public.work_tags, public.work_warnings, public.work_other_genres, public.catalog_books
  to anon, authenticated;

-- A signed-in reviewer sees their own row (the policy limits it to themselves).
grant select on public.reviewers to authenticated;

-- Anyone may send reader feedback; nobody may read it through the API.
grant insert (topic, message, tester_code, screen, book_id, book_title, app_version)
  on public.reader_feedback to anon, authenticated;

-- The server-side jobs and Studio use the service role.
grant all on all tables in schema public to service_role;
grant usage, select on all sequences in schema public to service_role;
alter default privileges for role postgres in schema public grant all on tables to service_role;
alter default privileges for role postgres in schema public grant usage, select on sequences to service_role;
