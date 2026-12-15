# Supabase

This directory holds the local configuration for your Supabase project, along with the migrations, functions, and seed data you add over time. Commit it to version control, but leave out local CLI state such as `.temp/` and any file with secrets, like `functions/.env`.

Run `supabase --help` to see what the CLI can do, or read the [local development guide](https://supabase.com/docs/guides/local-development).

[Supabase](https://supabase.com) is an open source Postgres development platform.

## Importing books (Open Library)

The `import-open-library` Edge Function takes up to 25 books per call, each an ISBN-13 and its home cottage, and
imports the edition, work and authors from Open Library. Only a secret key can call it (`sb_secret_...`, or a legacy service_role key); the app never does. The JWT check
is off for both import jobs (`config.jsonc`) because secret keys aren't JWTs; each job checks the key itself.

```sh
supabase functions deploy import-open-library
curl -X POST "$SUPABASE_URL/functions/v1/import-open-library" \
  -H "apikey: $SUPABASE_SECRET_KEY" -H "Content-Type: application/json" \
  -d '{"books":[{"isbn13":"9780441172719","genre":"sciFi"}]}'
```

Re-running is safe: a book already held is merged, gaps are filled, nothing stored is overwritten, and curated fields
(cottage, spice, warnings, audience) are never touched. Each call is one row in `import_runs`; the response lists
what happened to every book.

Authors are the work's authors that the imported edition also credits. Open Library work records sometimes list an
audiobook narrator, translator or illustrator as an author; editions don't. When the edition credits none of the
work's authors, only the work's first author is kept: a missing co-author is better than a wrong one.

## Filling gaps (Google Books)

The `fill-from-google-books` Edge Function asks the database which books we already hold still miss a description,
a cover, or an edition's publisher, date or page count, then looks each one up on Google Books by ISBN-13 and fills
only what is missing. It never creates a book and never overwrites anything. It cannot fill a missing
first-publication year: Google gives the date of the edition it holds, not when the book first came out.

Google allows no requests without an API key (one time, owner): in Google Cloud, enable the Books API, create an
API key restricted to it, then store it as a function secret. The key never goes in the repo or the app.

```sh
supabase secrets set GOOGLE_BOOKS_API_KEY=your-key
supabase functions deploy fill-from-google-books
curl -X POST "$SUPABASE_URL/functions/v1/fill-from-google-books" \
  -H "apikey: $SUPABASE_SECRET_KEY" -H "Content-Type: application/json" -d '{"limit":25}'
```

Up to 40 editions per call, launch set first. An edition Google has nothing for is marked as asked and waits 30 days.
If Google says the day's quota is used up, the run stops there and says so. Google descriptions are credited to
Google Books on the book page; Open Library covers are always preferred to Google's.
