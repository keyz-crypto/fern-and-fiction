# Review page

`review.html` is where reviewers record spice, content warnings and who a book is written for. It is one file:
open it in a browser (double-click works). The app shows "Not yet reviewed" until a reviewer saves a review.

How to score spice and which warnings to tick: [REVIEWING.md](../REVIEWING.md). Read it before your first review.

## One-time setup (owner, in Supabase)

1. **Add each reviewer's account.** Authentication › Users › "Add user" › "Create new user": their email and a
   password, with "Auto confirm user" ticked. Give them the password yourself, not by email in plain text where you
   can avoid it. Reviewers sign in with email and password, so no email sender is needed. (Supabase's built-in
   sender can't send codes: its templates can only be edited once you set up your own SMTP. If you do that later,
   add `{{ .Token }}` to the "Magic link or OTP" template and the page's "email me a code" option works too.)
2. **Make them a reviewer.** In the SQL editor, checking the project name at the top first:
   ```sql
   insert into public.reviewers (user_id) select id from auth.users where email = 'name@example.com';
   ```
3. **Warning terms** are already in the database: the 28 from REVIEWING.md, seeded by a migration. Change them only
   with a new migration, so the app's list stays the same.

## The launch set

`launch-set.tsv` lists the 163 books to review before launch: Romance 47, Romantasy 41, and 12-14 in each other
cottage. 31 of them also stand in a second cottage (`also_in`). Each ISBN-13 was checked on Open Library on
14 Dec 2026: it is an English edition and points to the right work. Large-print and self-published reprints were
avoided where a standard edition exists. Change the list by editing the file; keep one book per line.

To import it (owner, once): from the repo folder, in PowerShell,
`powershell -ExecutionPolicy Bypass -File .\admin\import-launch-set.ps1`. It asks for the secret key
(Project Settings › API Keys › Secret keys, `default`), imports every book, adds the second cottages, and marks the books as the launch set so they come first on the
review page. Running it again is safe.

## Reviewing

1. Open `review.html`, enter the project URL and **publishable** key (Project Settings › API). Never the secret
   or service-role key: the page doesn't need it, and it would give full access to whoever opens the browser.
2. Sign in with your email and the password the owner gave you.
3. Books that still need a review are listed, launch-set books first. Pick spice, tick warnings (tick
   "Warnings reviewed" with nothing else ticked to record "None noted"), pick the audience, then **Save review**.

4. If a title is wrong (casing, a missing "The", the series in the title), click **Fix title** under it. Fix only
   the title as the book's cover gives it; the book keeps its link, and a re-import never puts the old title back.

Each part can be saved on its own. Every save records who reviewed and when (`works.spice_reviewed_by`,
`warnings_reviewed_by` and the `_at` times). Only people in `public.reviewers` can save; anyone else is refused
by the database, whatever the page does.
