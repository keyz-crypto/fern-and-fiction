-- Reader feedback retention: every note is deleted 90 days after it was sent, by a nightly pg_cron job.
--
-- The privacy page (site/privacy.html) and READER-TEST.md promise this, so it runs on its own rather than as a
-- step someone has to remember. 90 days after each note is never later than 90 days after the test ends.

create extension if not exists pg_cron with schema pg_catalog;

comment on table public.reader_feedback is
  'Notes from readers during the reader test (READER-TEST.md). Insert-only through the API; read in Studio. '
  'Each note is deleted 90 days after it was sent (public.delete_old_reader_feedback, nightly).';

-- Deletes the notes sent more than 90 days ago and returns how many went. Only the owner and the cron job run it.
create function public.delete_old_reader_feedback() returns integer
language plpgsql security definer
set search_path = ''
as $$
declare
  gone integer;
begin
  delete from public.reader_feedback where created_at < now() - interval '90 days';
  get diagnostics gone = row_count;
  return gone;
end;
$$;

comment on function public.delete_old_reader_feedback() is
  'Deletes reader feedback sent more than 90 days ago; returns the number deleted. Run nightly by pg_cron.';

revoke execute on function public.delete_old_reader_feedback() from public, anon, authenticated;

-- Every night at 03:17 UTC. Scheduling by name replaces the job if this migration is ever run again.
select cron.schedule(
  'delete-old-reader-feedback',
  '17 3 * * *',
  'select public.delete_old_reader_feedback()'
);
