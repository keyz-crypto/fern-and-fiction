# Decisions

The ten "your decision" items from the roadmap whiteboard, plus the ones already made. Status is **Decided** only once you say so.

## Decided (10 Dec 2026)

| Decision | Choice |
|---|---|
| Platform | Native iPhone app (SwiftUI), built on Windows, compiled and shipped by a GitHub Actions macOS runner to TestFlight |
| Audience for v1 | Public launch on the App Store |
| Repository | Own folder and repo, separate from Car Hunt |

## Proposed (needs your yes)

| Phase | Decision | Proposal | Why |
|---|---|---|---|
| 0 | Book data provider | Open Library as the base (open data, covers); Google Books API to fill gaps | Both allow app use; Goodreads has no public API; Amazon data is restricted |
| 0 | Tech stack and hosting | SwiftUI app (the village is drawn in SwiftUI, not SpriteKit, so VoiceOver and Dynamic Type reach it); Supabase for Postgres, auth (Apple, Google, email), row-level security, Edge Functions and storage | One service covers database, sign-in and jobs; official `supabase-swift` SDK; free tier until launch |
| 0 | Genre taxonomy | 8–10 cottages, one per top genre (e.g. Romance, Romantasy, Fantasy, Mystery & Thriller, Sci-Fi, Literary, Horror, Historical, YA); sub-genres and moods as tags | Keeps the village readable |
| 0 | Starting catalog size | About 2,000 curated books, grown by import jobs | Spice and warnings are curated by hand, so start small and honest |
| 4 | Quiz questions and scoring | 6–8 questions mapping to genre, mood and spice tolerance; drafted in Phase 4 | Better decided against the real catalog |
| 4 | Recommendation weights | Genre match, mood tags, spice tolerance, popularity; each pick says why | Simple and explainable first, tuned later |
| 4 | Trending time window | Last 7 days of in-app saves and views | Uses only our own data |
| 6 | Affiliate programs (optional, later) | Bookshop.org affiliate; library links via Libby/WorldCat search | Apple allows outside links for physical books |
| 7 | Newsletter provider | Buttondown (or MailerLite) | Simple, explicit opt-in |
| 7 | Analytics provider | TelemetryDeck | Privacy-first, Swift SDK, light App Store privacy label |
| 8 | Domain and registrar | Cloudflare Registrar or Namecheap | Needed for privacy policy, support URL and email sign-in links |

## Notes

- Spice levels and content warnings have no reliable public data source. They are curated by admins and, later, reader reports; unknown is shown as "not yet reviewed", never as "none".
