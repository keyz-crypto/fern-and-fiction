# Fern & Fiction: build roadmap

Source: the "Fern & Fiction roadmap" whiteboard on claude.ai (https://claude.ai/artifact/KJm9yrDeshNHmw9czi58RL), translated here for a native iPhone app with a public App Store launch.

Nine phases, built and tested in order, with one early reader test in the middle (after Phase 3). Each ends at a gate you approve before the next one starts. Phase 0 matters most: stack, book data provider, taxonomy and catalog plan must be settled before catalog work (Phase 3 on) can begin. Open decisions live in [DECISIONS.md](DECISIONS.md).

Changes for native iOS, compared with the whiteboard, are marked **(iOS)**.

## Phases

### Phase 0 · Discovery and decisions
Stack, data providers, costs, data model, taxonomy.
- [x] Roadmap, decisions and product docs in the repo
- [x] You confirm the Phase 0 decisions in DECISIONS.md (11 Dec 2026; later phases' decisions still Proposed)
- [x] Catalog data model: `supabase/migrations/` (works, editions, authors, genres, tags, warnings, provenance). Reading lists come with Phase 5
- [ ] Monthly cost estimate at launch

**Gate:** you approve stack, sources and costs.

### Phase 1 · Foundation and look
Scaffold, design tokens, logo, nav shell, day and night themes, village prototype.
- [x] XcodeGen project + GitHub Actions → TestFlight pipeline
- [x] Tab shell (Village · Browse · Library · Profile), theme tokens with light and dark
- [x] Book model with a small labelled sample catalog, unit tests
- [x] App icon: the trailhead cottage, door open, trail leading in (`design/icon.py` draws it)
- [ ] Visual direction (DESIGN.md), village prototype screen

**Gate:** you approve the visual direction on your phone via TestFlight.

### Phase 2 · Woodland world
Clickable cottages, door animation, interiors, seasons, audio off by default.
- **(iOS)** ~~SpriteKit scene inside `SpriteView`~~ The village stays SwiftUI (Canvas plus views): SpriteKit nodes are invisible to VoiceOver and ignore Dynamic Type, and this phase's gate is VoiceOver, keyboard and Reduce Motion. One cottage per genre
- [x] Clickable cottages (every cottage is one button with a full VoiceOver label)
- [x] Door animation: the door folds open onto a lit room before the cottage screen slides in; skipped under Reduce Motion
- [x] Interiors: each cottage screen opens inside the house, with the trail's sign, a window onto the valley and one book spine per book
- [x] Seasons: the valley follows the calendar (flipped south of the equator): spring flowers, autumn trees, winter snow and a snowy meadow
- [x] 3D village (Wander): a SceneKit cabin per genre dressed for it (cosy Romance, abandoned Mystery, Sci-Fi observatory…), real CC0 textures, swipe between cabins, walk to the door to go in. The scene is one VoiceOver element; controls stay SwiftUI. The flat map stays as Map
- [ ] 3D village: seasons (snow, autumn leaves) and a check on a real phone for frame rate and battery
- [ ] Audio, off by default: **deferred until after the reader test.** Waits for recorded sounds we have the rights to; no placeholder sounds
- [ ] Gate check on a device: VoiceOver, hardware keyboard (iPad) and Reduce Motion
- **(iOS)** The whiteboard's "mobile list view" becomes the accessible list alternative to the village (VoiceOver, Reduce Motion, Dynamic Type)

**Gate:** works with VoiceOver, keyboard (iPad/hardware keyboard) and Reduce Motion.

### Phase 3 · Catalog and search
Schema, provider adapters, duplicate detection, search, filters, sorting, book cards.
- [x] Supabase Postgres schema with pgTAP tests (`supabase/`, CI: `database.yml`)
- [x] Books can stand in more than one cottage; Young Adult is an audience; search matches tags
- [x] Review tracking: reviewer, launch set, `review_queue`
- [x] Review page (`admin/review.html`): named reviewers sign in with email and password and record spice, warnings and audience through `review_book()`
- [x] Pull to refresh on Browse, with a note when the catalog couldn't update
- [x] Duplicate detection by ISBN-13, Open Library work/edition key and Google Books id (unique in the database), plus a `possible_duplicate_works` view for near-matches
- [x] Hosted Supabase project created and linked (14 Dec); all migrations applied; both import functions deployed
- [x] Open Library import: `import-open-library` Edge Function and `import_open_library_book()` (matches by work key, edition key or ISBN; fills gaps, never overwrites; keeps raw records). Runs once the hosted project exists
- [x] Google Books gap filling: `fill-from-google-books` Edge Function and `fill_from_google_books()` fill descriptions (credited to Google Books), covers (only where Open Library has none) and edition details, never overwriting. Not first-publication years: Google only knows edition dates
- [ ] Google Books API key as a function secret (owner), then swap the made-up test volumes for real ones
- [x] App reads the catalog from Supabase (`catalog_books`), keeps the last good copy for offline, sample shelf when unconfigured. Search stays on the device (same folding as `search_books`)
- [x] Book cards: covers (Open Library) in Browse and on the book page, descriptions, search by mood and trope on the device; first-publication years from Open Library search
- [x] Browse filters and sorting: cottages, spice levels, warnings to leave out, audience; sort by title, year or spice. Unreviewed books are hidden while a filter needs that review, unless the reader asks to see them (marked "not yet reviewed")

**Gate:** no made-up books or links; missing data shown honestly.

### Reader test (between Phase 3 and Phase 4)
The village is built; nobody has used the catalog yet. Before more polish, put the real thing in front of readers.
- [x] Plan: [READER-TEST.md](READER-TEST.md) (who, consent, the Day 0 tasks, the exit interview, decision rules to approve first)
- [x] Feedback from the app: Profile > Send feedback, and "Something wrong with this book?" on every book page, into the insert-only `reader_feedback` table (capped at 100 notes an hour); shares the note instead when there's no server
- [x] Decision rules approved (14 Dec 2026)
- [ ] Readers found and given tester codes; someone to run the sessions (owner)
- [x] Launch set picked: 163 books, ISBNs checked on Open Library (`admin/launch-set.tsv`, 14 Dec)
- [x] Launch set imported to the hosted catalog and marked (15 Dec): 163 books, 31 in a second cottage
- [x] Title fixes: reviewers correct Open Library titles with **Fix title** (`correct_title()`, survives re-imports); 11 launch-set titles corrected (15 Dec)
- [ ] Launch set reviewed (at least the Romance and Romantasy cottages)
- [ ] TestFlight build reading from Supabase: village, search (including moods and tropes), book pages
- [ ] 5–10 readers use it for a week; ask how they actually choose a book (genre, mood, trope, "like X")
- [ ] Decide from what they say: does the quiz move earlier, does the village stay the home screen?

**Gate:** you've read the feedback and decided what changes.

### Phase 4 · Discovery and recommendations
Quiz, 5 picks per cottage, personalization, Trending, Surprise Me.
- [x] Quiz built (15 Dec): seven questions, picks with why, unreviewed books held back, answers on the phone only (Profile can forget them or turn remembering off); `catalog_books.page_count` for length
- [x] Quiz plan approved: [QUIZ.md](QUIZ.md) (15 Dec: questions, scoring, "why this pick", unreviewed books, no moods until the reader test)

**Gate:** quiz works as a guest; personalization can be reset or turned off.

### Phase 5 · Accounts and library
Google, Apple and email sign-in; favorites; reading lists and status; account deletion.
- **(iOS)** Sign in with Apple is required by App Review once Google sign-in is offered
- **(iOS)** Account deletion must be available inside the app

**Gate:** guests can still browse; permissions checked server-side (Postgres row-level security).

### Phase 6 · Book pages and availability
Detail and author pages, spice and warnings, read, borrow and buy links, ratings, issue reports.
- [x] Read, borrow or buy links (WorldCat, Open Library, Bookshop.org) open in an in-app Safari view; no affiliate links yet
- [ ] Author pages, ratings, issue reports

**Gate:** only legitimate links; unknown warnings never shown as none ("not yet reviewed").

### Phase 7 · Admin and automation
Admin dashboard, import jobs, issue queue, in-site notifications, newsletter opt-in, analytics.
- **(iOS)** Admin stays off the phone: Supabase Studio first, a small web admin later

**Gate:** admin locked down; newsletter is explicit opt-in.

### Phase 8 · Hardening and launch
Accessibility, security, backups, legal drafts for review, private beta.
- **(iOS)** Privacy nutrition labels, privacy policy and support URLs, App Review prep
- **(iOS)** TestFlight external beta, then App Store release

**Gate:** no critical bugs, backups tested, you approve launch.
