# Review page

`review.html` is where reviewers record spice, content warnings and who a book is written for. It is one file:
open it in a browser (double-click works). The app shows "Not yet reviewed" until a reviewer saves a review.

How to score spice and which warnings to tick: [REVIEWING.md](../REVIEWING.md). Read it before your first review.

## One-time setup (owner, in Supabase)

1. **Email codes.** Authentication › Emails › "Magic link" template: include `{{ .Token }}` so the email carries a
   six-digit code. The page signs in with that code, so it needs no website or redirect URL.
2. **Add each reviewer.** They need an account first: Authentication › Users › "Add user" (email). Then, in the
   SQL editor:
   ```sql
   insert into public.reviewers (user_id) select id from auth.users where email = 'name@example.com';
   ```
3. **Warning terms.** Add the content-warning vocabulary in Table editor › `content_warnings` (an id such as
   `sexual-assault` and the name readers see). The page offers only these terms.

## Reviewing

1. Open `review.html`, enter the project URL and **publishable** key (Project Settings › API). Never the secret
   or service-role key: the page doesn't need it, and it would give full access to whoever opens the browser.
2. Enter your email, then the code you're sent.
3. Books that still need a review are listed, launch-set books first. Pick spice, tick warnings (tick
   "Warnings reviewed" with nothing else ticked to record "None noted"), pick the audience, then **Save review**.

Each part can be saved on its own. Every save records who reviewed and when (`works.spice_reviewed_by`,
`warnings_reviewed_by` and the `_at` times). Only people in `public.reviewers` can save; anyone else is refused
by the database, whatever the page does.
