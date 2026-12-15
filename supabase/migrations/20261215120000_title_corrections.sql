-- Title corrections (15 Dec 2026).
--
-- Open Library sometimes stores a title with the wrong casing ("Bird box"), without its article ("Witch Collector")
-- or with the series in it. Reviewers correct the title from the review page through correct_title(), which records
-- who and when. The importer never rewrites a stored title, so a correction survives re-imports. The slug (the
-- book's id in the app and in links) stays as it is.

alter table public.works
  add column title_corrected_at timestamptz,
  add column title_corrected_by uuid references auth.users (id) on delete set null;

-- Sets a book's title: trimmed, runs of spaces made one, 1 to 300 characters. Returns the title as stored.
create function public.correct_title(p_slug text, p_title text) returns text
language plpgsql security definer
set search_path = ''
as $$
declare
  v_title  text := regexp_replace(btrim(coalesce(p_title, '')), '\s+', ' ', 'g');
  v_stored text;
begin
  perform public.require_reviewer();
  if v_title = '' or char_length(v_title) > 300 then
    raise exception 'a title is 1 to 300 characters' using errcode = '22023';
  end if;
  update public.works
     set title = v_title, title_corrected_at = now(), title_corrected_by = (select auth.uid())
   where slug = p_slug
  returning title into v_stored;
  if v_stored is null then
    raise exception 'no book %', p_slug using errcode = 'P0002';
  end if;
  return v_stored;
end
$$;

revoke execute on function public.correct_title(text, text) from public, anon;
grant execute on function public.correct_title(text, text) to authenticated;
