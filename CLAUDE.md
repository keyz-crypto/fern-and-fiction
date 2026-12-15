# Fern & Fiction: project handbook for Claude Code

Claude Code loads this file at the start of every session in this folder. Read it first, then the doc for the task.

Before building or changing UI, read DESIGN.md.

## What this is

A native iPhone app (SwiftUI, iOS 17+) for finding books. The home screen is an illustrated trail map: a valley with
eight cottages, one per genre (a book can stand in several; Young Adult is an audience, not a cottage), joined by a dashed trail. Tap a cottage to go inside and see its books; each book has a
page with honest spice and content-warning status ("Not yet reviewed", never "none"). Goal: public App Store launch.

- Repo: `keyz-crypto/fern-and-fiction` (public since 11 Dec, for free CI minutes; never commit secrets), branch `main`. Folder: `C:\Users\swagg\Documents\fern-and-fiction`.
- Origin: the "Fern & Fiction roadmap" whiteboard on claude.ai, turned into ROADMAP.md (9 phases, each with a gate).

## Docs (read the one your task needs)

| File | What it holds |
|---|---|
| PRODUCT.md | Users, purpose, the five product principles (honest data, guests first, play stays play, reader in charge, legitimate links only) |
| ROADMAP.md | The 9 phases, their gates and a checklist of progress |
| DECISIONS.md | Phase 0 decisions (data sources, Supabase, taxonomy...), each Proposed or Decided |
| DESIGN.md | The Trailhead Map design system: six inks, two fonts, components, and taste rules the owner set. Binding for UI work |
| READER-TEST.md | The reader test: who, consent, Day 0 tasks, exit interview, decision rules (approved 14 Dec), how to read the feedback |
| QUIZ.md | The quiz plan: questions, scoring, "why this pick", unreviewed books, where it lives (approved 15 Dec) |
| INVARIANTS.md | Layout and data invariants with proofs, the tests that check them, and every counterexample found |
| `.impeccable/` | Design tokens sidecar (`design.json`), the village surface brief, saved audit reports |
| `design/` | Contact sheets of the latest simulator screenshots (`draft-day.png`, `draft-dusk.png`, `draft-seasons.png`) |

## Code map

| File | Contents |
|---|---|
| `FernFiction/App/FernFictionApp.swift` | App entry; loads the bundled sample catalog |
| `FernFiction/Model/Book.swift` | `Book`, `Genre` (8 cases), `Audience`, `SpiceLevel`; `alsoIn` (other cottages), `cottages`; `year`/`audience`/`spice`/`warnings` are `nil` when unknown |
| `FernFiction/Model/CatalogStore.swift` | Which catalog the app shows: Supabase `catalog_books` (REST, guest key, paged), the copy saved on the device, or the bundled sample. Config from Info.plist `SupabaseURL`/`SupabaseKey` (build settings; blank = sample) |
| `FernFiction/Model/Catalog.swift` | Catalog with indexes built once at load; `search` folds case/accents (ß→ss); `ReaderSortKey` (strict total order) |
| `FernFiction/Views/RootView.swift` | Tab shell (Village, Browse, Library, Profile), cottage screen, Browse, Book page, `FactRow`, `Unmapped` dashed outline |
| `FernFiction/Model/Quiz.swift` | The quiz (QUIZ.md): `QuizAnswers` (must-match answers become a `BrowseFilter`), `Quiz.picks` (score, order, 5 per cottage, held-back counts), `QuizReason` (a pick's score is the sum of its reasons), `QuizMemory` (answers on the phone only) |
| `FernFiction/Views/QuizView.swift` | Quiz sheet: one question per screen, `QuizResultsView` with why lines; opened from the village's "Help me choose" signpost and Profile |
| `FernFiction/Model/Feedback.swift` | `FeedbackTopic`, `FeedbackNote` (validation matches the database; `attachments` lists everything sent), `SupabaseFeedback` (insert-only POST to `reader_feedback`) |
| `FernFiction/Views/FeedbackSheet.swift` | The feedback form (Profile and book page); `feedbackSender` environment value, `nil` = share instead |
| `FernFiction/Views/Village3D.swift` | Wander: the 3D village (swipe between cabins, tap to walk to the door), its SceneKit view and camera moves |
| `FernFiction/Views/Cabin3D.swift` | `CabinTheme` per genre and `CabinScene`, which builds each cabin scene in code from the CC0 textures in `Resources/Textures` |
| `FernFiction/Views/VillageView.swift` | Wander/Map/List switch, `Season`, `Valley` palettes, `TrailLayout` geometry, map drawing, `CottageMarker` (door animation), `Signboard`, `SignPlate`, trail index |
| `FernFiction/Views/CottageInterior.swift` | Inside-the-cottage header: sign, window onto the valley, one spine per book |
| `FernFiction/Views/Theme.swift` | Colour tokens, `Font.poster` (Big Shoulders) and `Font.reading` (Libre Franklin), blazes |
| `FernFiction/Resources/` | `sample-catalog.json` (16 real books, labelled as a sample) and the two OFL fonts |
| `FernFictionTests/` | Property tests (`PropertyTesting.swift` kit), catalog/trail/colour/style/season tests, benchmarks |
| `project.yml` | XcodeGen spec (no `.xcodeproj` in git) |
| `.github/workflows/testflight.yml` | CI: generate, test, screenshots, TestFlight upload (skipped until Apple secrets exist). Skips database-only pushes |
| `supabase/migrations/` | Postgres schema: catalog tables, provenance, `catalog_books` view (decodes as `Book`), `search_books()`, RLS |
| `supabase/tests/` | pgTAP tests for the schema and the import function |
| `admin/review.html` | Reviewers' page: email and password sign-in, then spice, warnings and audience through `review_book()`. Setup in `admin/README.md` |
| `supabase/functions/fill-from-google-books/` | Edge Function: Google Books → `fill_from_google_books()`, fills gaps in books we hold (never creates, never overwrites). Same `map.ts`/`handler.ts`/`index.ts` split; needs the `GOOGLE_BOOKS_API_KEY` secret. Its volume fixtures are made up (no key yet): see `fixtures/README.md` |
| `supabase/functions/import-open-library/` | Edge Function: Open Library → `import_open_library_book()`. `map.ts` (pure mapping), `handler.ts` (job, deps injected), `index.ts` (wiring); Deno tests run offline on real saved records in `fixtures/` |
| `.github/workflows/database.yml` | CI: fresh local Supabase, apply migrations, lint, pgTAP (Linux, a few minutes) |

## How to build and verify (the machine is Windows: no Xcode, no simulator)

Every check runs on GitHub Actions (macOS 15). Commit, push to `main`, then watch the run; the iOS run takes about 5 minutes.
The catalog benchmark is off by default (it alone took 21 minutes): run it with `gh workflow run testflight.yml -f benchmarks=true`.

```sh
git -c credential.helper= -c 'credential.helper=!gh auth git-credential' push -q
ID=$(gh run list --limit 1 --json databaseId -q '.[0].databaseId')
gh run watch $ID --exit-status
gh run view $ID --log | sed 's/^[^\t]*\t[^\t]*\t[^ ]* //' | grep -E "Executed [0-9]+ tests, with|error:"
gh run download $ID -n screenshots -D .impeccable/review/shots
```

- A newer push cancels the older run.
- A property test failure prints `Replay with PROPERTY_SEED=<n>`; the seed reproduces it exactly.
- Screenshot launch arguments: `-screen village|village-door|map|map-mid|map-end|list|cottage|book|browse|browse-filters|browse-filtered|feedback`,
  `-season spring|summer|autumn|winter` (Map), `-lastCottage <genre>` (which cabin Wander opens at). The workflow shoots
  every screen in light and dark, each season on the Map, and the 3D village at all eight cabins.
- Database: change the schema only with a new migration (`npx -y supabase@3.6.0 migration new <name>`), never by editing
  an applied one. No Docker here, so `database.yml` runs it; watch it the same way.
- Hosted project: ref `pbrikgyfpmmxjfevjczb` (us-east-1), linked 14 Dec. On this machine run the CLI as `npx.cmd`
  (PowerShell blocks `npx.ps1`). CLI 3.6 targets the local stack unless told otherwise: `db push --remote`. Push a
  migration to CI first, then to the hosted project once it passes. Hosted projects grant tables to nobody by
  default: every new table needs explicit grants (`privileges_test.sql` enforces the list).
- Python with Pillow (for contact sheets): `C:/Users/swagg/AppData/Local/Programs/Python/Python313/python.exe`.

## Rules that the build enforces

- `StyleRuleTests` fail on SF text styles (`.font(.body)`, `.headline`...), `.system` fonts, Inter/Roboto, emoji, or `Color(hex:)`
  outside `Theme.swift` and `struct Valley`. Use `Font.reading` / `Font.poster` and Theme tokens.
- `ValleyColorTests` check 3:1 contrast for every map graphic in all eight palettes (`Valley.all`: day and dusk x four seasons).
  A new palette colour must pass them.
- `TrailPropertyTests` check the trail geometry at 15 device widths and every Dynamic Type size; keep `TrailLayout` changes inside them.
- A bug you fix gets a test that would have caught it; a new invariant gets a row in INVARIANTS.md.

## Where the project stands (2026-12-11)

- Phase 0 (discovery) and Phase 1 (foundation and look): done.
- Phase 2 (woodland world): cottages, door animation, interiors and seasons done. Left: audio (off by default, needs
  recorded sounds with rights: no placeholders), and the gate check on a real device (VoiceOver, iPad hardware keyboard,
  Reduce Motion).
- Phase 0 decisions confirmed (11 Dec). Phase 3 started: Supabase catalog schema and its pgTAP tests are in `supabase/`.
- 11 Dec, after a critique of the plan: 8 cottages (books can stand in several; YA is an audience), launch set of
  150–300 fully reviewed books instead of 2,000, a reader test after Phase 3, audio deferred, benchmark made opt-in.
- 13 Dec: Open Library import built (SQL function + Edge Function, both tested in CI). It runs once the hosted project exists.
- 13 Dec: the app reads `catalog_books` when built with a Supabase URL and publishable key, saves the last good copy for
  offline, and falls back to the sample. Test and screenshot builds have no config, so they always show the sample.
- 13 Dec: book cards. `catalog_books` has `cover_id`, `description`, `tags`; Browse and the book page show covers
  (`CoverView`, blaze fallback) and descriptions; on-device search matches tags. The importer takes the
  first-publication year from Open Library search when the work record has none. Docs-only pushes skip the iOS build.
- 13 Dec: read/borrow/buy links (WorldCat, Open Library, Bookshop.org; Safari sheet), pull to refresh, a new app
  icon (`design/icon.py`), and reviewers: `public.reviewers`, `review_list()`, `review_book()` (security definer,
  records who and when) and the review page `admin/review.html` (see `admin/README.md`).
- Next in Phase 3: hosted Supabase project (owner creates it), the launch-set ISBN list (picked 14 Dec), Browse filters and sorting.
- 37 tests, all passing on the last run.

## Waiting on the owner

1. Apple keys as GitHub secrets (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`, `APPLE_TEAM_ID`) and the `BUNDLE_ID` variable,
   so builds reach TestFlight. The owner adds these; never ask for or handle the key values.
2. Supabase: project created, linked and migrated; `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` repo variables set
   (14 Dec); both import functions deployed (redeploy with `functions deploy <name> --remote=<ref>`, owner approves).
   Launch set imported (15 Dec): 163 books (`admin/launch-set.tsv`), all marked `launch_set`. The import jobs accept
   `sb_secret_` keys (and the legacy service_role key, still enabled) and run with verify_jwt off, checking the key
   themselves in `functions/_shared/keys.ts`. Read-only checks: `db query --remote --read-only "..."`; writes need
   `--yes` and the owner's OK. The secret/service-role key never goes in GitHub, chat or the repo.
3. Say who reviews spice and warnings (DECISIONS.md, Phase 3 row): the launch set can't ship without it.
   Review page set up (15 Dec): the owner is the first reviewer and has signed in; the 163 launch-set books are listed.
   Other reviewers: owner creates their account (email + password), then add their `reviewers` row.
   Then set up the review page (admin/README.md): reviewers sign in with email and password (the built-in email
   sender can't send codes); add each reviewer's account and their `reviewers` row (the warning terms are seeded).
4. Confirm the business model and the remaining Proposed rows in DECISIONS.md before those phases.

## Known gaps

- `AccentColor` asset is still the old green; the app tints from `Theme.accent` instead.
- The OFL licence texts for Big Shoulders Display and Libre Franklin are not bundled yet (required before launch).
- `Font.poster`/`Font.reading` scale with the phone's text size but ignore SwiftUI's `dynamicTypeSize` environment.
- No iPad or landscape layout yet; dusk doors are 1.8:1 against their walls (not covered by the 3:1 rule).

## Working with the owner

- Challenge the owner's ideas: name the weak assumptions and risks with a recommendation, then build what they decide.
- Keep replies short: result first, a few bullets at most.
- Pushing to `main` to get CI results is the normal workflow here. Ask before anything else outward-facing.
- Never commit secrets. The 3D village (SceneKit) is the picture only: every control stays SwiftUI, and the scene is one VoiceOver element
  (double-tap goes in, swipe up or down walks to the next cottage). Keep it that way; List stays the plain route.
