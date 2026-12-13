# Supabase

This directory holds the local configuration for your Supabase project, along with the migrations, functions, and seed data you add over time. Commit it to version control, but leave out local CLI state such as `.temp/` and any file with secrets, like `functions/.env`.

Run `supabase --help` to see what the CLI can do, or read the [local development guide](https://supabase.com/docs/guides/local-development).

[Supabase](https://supabase.com) is an open source Postgres development platform.

## Importing books (Open Library)

The `import-open-library` Edge Function takes up to 25 books per call, each an ISBN-13 and its home cottage, and
imports the edition, work and authors from Open Library. Only the service role can call it; the app never does.

```sh
supabase functions deploy import-open-library
curl -X POST "$SUPABASE_URL/functions/v1/import-open-library" \
  -H "Authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY" -H "Content-Type: application/json" \
  -d '{"books":[{"isbn13":"9780441172719","genre":"sciFi"}]}'
```

Re-running is safe: a book already held is merged, gaps are filled, nothing stored is overwritten, and curated fields
(cottage, spice, warnings, audience) are never touched. Each call is one row in `import_runs`; the response lists
what happened to every book.
