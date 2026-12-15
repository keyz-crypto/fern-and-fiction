# Decisions

The ten "your decision" items from the roadmap whiteboard, plus the ones already made. Status is **Decided** only once you say so.

## Decided (10–15 Dec 2026)

| Decision | Choice |
|---|---|
| Platform | Native iPhone app (SwiftUI), built on Windows, compiled and shipped by a GitHub Actions macOS runner to TestFlight |
| Audience for v1 | Public launch on the App Store |
| Repository | Own folder and repo, separate from Car Hunt |
| Book data provider | Open Library as the base (open data, covers); Google Books API to fill gaps |
| Tech stack and hosting | SwiftUI app, village drawn in SwiftUI; Supabase for Postgres, auth, row-level security, Edge Functions and storage |
| Genre taxonomy | Eight cottages (the app's `Genre` cases). A book has a home cottage and may also stand in others (Fourth Wing: Romantasy, also Fantasy). Young Adult is an audience, not a cottage. Sub-genres, moods and tropes are tags, and search finds them |
| Launch catalog | A launch set of 150–300 books with spice, warnings and audience fully reviewed, Romance and Romantasy first. More books can be imported, but they show "Not yet reviewed" honestly. Replaces the earlier 2,000-book plan: at ~10 minutes a review that was ~330 hours of unplanned work |
| Spice scale and content warnings | [REVIEWING.md](REVIEWING.md) (14 Dec 2026): five spice levels defined by what is on the page (between two, pick the higher); 28 warnings in seven groups, ticked when it happens on the page or is recounted in detail. Warnings are yes/no for now |
| Reader-test decision rules | [READER-TEST.md](READER-TEST.md) section 7 (14 Dec 2026), set before the test: when the village stays the home screen, when the quiz moves earlier, what goes on the fix list. Any reader misreading "Not yet reviewed" means the wording changes |
| Quiz questions, scoring and picks | [QUIZ.md](QUIZ.md) (approved 15 Dec 2026): 7 skippable questions; spice, warnings and audience must match; length, era and "a book you loved" only reorder; points-based scoring with fully reviewed books first; up to 5 picks per cottage, never padded; unreviewed books left out unless the reader asks; no popularity; no mood or trope question until the reader test calls for it. Revised 15 Dec after the evaluation: tied picks are labelled a random draw with "Show 5 others" per cottage; warnings to avoid are remembered only if the reader turns it on |

## Proposed (needs your yes)

| Phase | Decision | Proposal | Why |
|---|---|---|---|
| 3 | Who reviews spice and warnings | **Open: needs your answer.** You, plus 1–3 trusted readers you recruit, working from `review_queue`, with a written rubric for each spice level and a fixed warning list | The launch set is ~25–50 hours of reviewing; it needs an owner and a rubric so reviews agree |
| — | Business model | Free app. Income from Bookshop.org affiliate links on buy buttons; library links always shown next to them and never hidden. Later, maybe an optional supporter tip. No ads, no selling data | Matches "legitimate links only" and "reader in charge"; costs at launch are small (Apple $99/year, Supabase free tier, a domain). Decide before Phase 6, which builds the buy links |
| 4 | Trending time window | Last 7 days of in-app saves and views | Uses only our own data |
| 6 | Affiliate programs (optional, later) | Bookshop.org affiliate; library links via Libby/WorldCat search | Apple allows outside links for physical books |
| 7 | Newsletter provider | Buttondown (or MailerLite) | Simple, explicit opt-in |
| 7 | Analytics provider | TelemetryDeck | Privacy-first, Swift SDK, light App Store privacy label |
| 8 | Domain and registrar | Cloudflare Registrar or Namecheap | Needed for privacy policy, support URL and email sign-in links |

## Notes

- Spice levels and content warnings have no reliable public data source. They are curated by admins and, later, reader reports; unknown is shown as "not yet reviewed", never as "none".
