-- Reader feedback (READER-TEST.md): notes readers send from the app during the reader test.
--
-- Guests and signed-in readers can add a note; nobody can read notes through the API, not even their own. The owner
-- reads them in Supabase Studio. A note carries only what the form shows the reader before sending: topic, message,
-- an optional tester code (R1, R2...: never a name), the screen and book it came from, and the app version.

create table public.reader_feedback (
  id          uuid primary key default gen_random_uuid(),
  created_at  timestamptz not null default now(),
  topic       text not null
              constraint reader_feedback_topic check (topic in ('choosing', 'book', 'problem', 'other')),
  message     text not null
              constraint reader_feedback_message check (length(btrim(message)) between 1 and 2000),
  tester_code text
              constraint reader_feedback_tester_code check (tester_code ~ '^[A-Za-z0-9-]{1,12}$'),
  screen      text
              constraint reader_feedback_screen check (screen ~ '^[a-z-]{1,24}$'),
  book_id     text
              constraint reader_feedback_book_id check (length(book_id) between 1 and 200),
  book_title  text
              constraint reader_feedback_book_title check (length(book_title) between 1 and 300),
  app_version text
              constraint reader_feedback_app_version check (app_version ~ '^[0-9A-Za-z .()-]{1,32}$')
);

comment on table public.reader_feedback is
  'Notes from readers during the reader test (READER-TEST.md). Insert-only through the API; read in Studio. '
  'Delete 90 days after the test ends.';

alter table public.reader_feedback enable row level security;

-- Insert only, and only the reader's own fields: id and created_at are always the server's.
revoke all on public.reader_feedback from anon, authenticated;
grant insert (topic, message, tester_code, screen, book_id, book_title, app_version)
  on public.reader_feedback to anon, authenticated;

create policy "anyone can send feedback" on public.reader_feedback
  for insert to anon, authenticated
  with check (true);

-- The publishable key ships in the app, so anyone could send notes. Cap the total at 100 an hour: plenty for ten
-- readers, and a flood stops at a few hundred kilobytes.
create function public.reader_feedback_rate_limit() returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  if (select count(*) from public.reader_feedback where created_at > now() - interval '1 hour') >= 100 then
    raise exception 'Too much feedback in the last hour. Please try again later.'
      using errcode = '54000';
  end if;
  return new;
end;
$$;

revoke execute on function public.reader_feedback_rate_limit() from public, anon, authenticated;

create trigger reader_feedback_rate_limit
  before insert on public.reader_feedback
  for each row execute function public.reader_feedback_rate_limit();
